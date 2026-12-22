package id.satudns.satudns

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import java.io.FileInputStream
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class SatuDnsVpnService : VpnService() {
    companion object {
        const val ACTION_START = "id.satudns.satudns.START"
        const val ACTION_STOP = "id.satudns.satudns.STOP"
        const val ACTION_UPDATE = "id.satudns.satudns.UPDATE"
        private const val CHANNEL_ID = "satudns_vpn_channel"
        private const val NOTIFICATION_ID = 1111
        private const val TUN_ADDRESS = "10.0.0.2"
        private const val VIRTUAL_DNS = "10.0.0.1"
    }

    private val running = AtomicBoolean(false)
    private val workerPool = Executors.newFixedThreadPool(8)
    private var vpnInterface: ParcelFileDescriptor? = null
    private var readerThread: Thread? = null

    @Volatile
    private var upstreamConfig = UpstreamConfig(
        serverIp = "1.1.1.1",
        dohUrl = "https://cloudflare-dns.com/dns-query",
        dotHostname = "one.one.one.one",
        protocol = "doh",
    )

    @Volatile
    private var filterRules = FilterRules()

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopTunnel()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE -> {
                applyIntentConfig(intent)
                return START_STICKY
            }
            ACTION_START, null -> {
                intent?.let { applyIntentConfig(it) }
                startTunnel()
                return START_STICKY
            }
        }
        return START_NOT_STICKY
    }

    private fun applyIntentConfig(intent: Intent) {
        upstreamConfig = UpstreamConfig(
            serverIp = intent.getStringExtra("ipv4") ?: "1.1.1.1",
            dohUrl = intent.getStringExtra("dohUrl") ?: "https://cloudflare-dns.com/dns-query",
            dotHostname = intent.getStringExtra("dotHostname") ?: "one.one.one.one",
            protocol = intent.getStringExtra("protocol") ?: "doh",
        )
        val customList = intent.getStringArrayListExtra("customBlockedDomains") ?: arrayListOf()
        filterRules = FilterRules(
            blockMalware = intent.getBooleanExtra("blockMalware", true),
            blockAds = intent.getBooleanExtra("blockAds", true),
            blockAdult = intent.getBooleanExtra("blockAdult", false),
            customDomains = customList.toSet(),
        )
    }

    private fun startTunnel() {
        if (running.get()) return
        ensureNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification())

        val builder = Builder()
            .setSession("SatuDNS")
            .setMtu(1500)
            .addAddress(TUN_ADDRESS, 32)
            .addDnsServer(VIRTUAL_DNS)
            .addRoute(VIRTUAL_DNS, 32)
            // Exclude our own app so DoH/DoT upstream sockets never loop back into the TUN.
            .addDisallowedApplication(packageName)

        vpnInterface = builder.establish()
        if (vpnInterface == null) {
            VpnEventBus.emitState("disconnected")
            stopSelf()
            return
        }

        running.set(true)
        VpnEventBus.emitState("connected")

        val fd = vpnInterface!!.fileDescriptor
        readerThread = Thread({ runPacketLoop(fd) }, "SatuDnsTunReader").apply { start() }
    }

    private fun runPacketLoop(fd: java.io.FileDescriptor) {
        val input = FileInputStream(fd)
        val output = FileOutputStream(fd)
        val buffer = ByteArray(32767)
        val writeLock = Any()

        while (running.get()) {
            val length = try {
                input.read(buffer)
            } catch (_: Exception) {
                break
            }
            if (length <= 0) continue

            val packet = buffer.copyOf(length)
            // Handle IPv4 (version 4) UDP (protocol 17) packets targeting DNS port 53
            val version = (packet[0].toInt() shr 4) and 0xF
            if (version != 4 || packet.size < 28) continue
            val ihl = (packet[0].toInt() and 0xF) * 4
            val protocol = packet[9].toInt() and 0xFF
            if (protocol != 17 || packet.size < ihl + 8) continue

            val dstPort = ((packet[ihl + 2].toInt() and 0xFF) shl 8) or
                (packet[ihl + 3].toInt() and 0xFF)
            if (dstPort != 53) continue

            val dnsPayload = packet.copyOfRange(ihl + 8, packet.size)
            workerPool.execute {
                handleDnsPacket(packet, ihl, dnsPayload, output, writeLock)
            }
        }
    }

    private fun handleDnsPacket(
        requestPacket: ByteArray,
        ihl: Int,
        dnsQuery: ByteArray,
        output: FileOutputStream,
        writeLock: Any,
    ) {
        val config = upstreamConfig
        val rules = filterRules
        val domain = DnsForwarder.extractQueryDomain(dnsQuery)
        val recordType = DnsForwarder.extractQueryType(dnsQuery)
        val startMs = SystemClock.elapsedRealtime()

        val blockedCategory = BlocklistEngine.match(domain, rules)
        val dnsResponse: ByteArray
        val status: String
        val answerText: String

        if (blockedCategory != null) {
            dnsResponse = DnsForwarder.buildBlockedResponse(dnsQuery)
            status = "blocked"
            answerText = "0.0.0.0"
        } else {
            try {
                dnsResponse = DnsForwarder.forward(dnsQuery, config)
                status = "allowed"
                answerText = "${config.protocol.uppercase()} OK"
            } catch (_: Exception) {
                VpnEventBus.emitQuery(
                    domain = domain,
                    recordType = recordType,
                    status = "failed",
                    serverIp = config.serverIp,
                    latencyMs = SystemClock.elapsedRealtime() - startMs,
                    answer = "ERR",
                )
                return
            }
        }

        val replyPacket = buildIpv4UdpReply(requestPacket, ihl, dnsResponse)
        synchronized(writeLock) {
            try {
                output.write(replyPacket)
            } catch (_: Exception) {
                // Interface closed during shutdown.
            }
        }

        VpnEventBus.emitQuery(
            domain = domain,
            recordType = recordType,
            status = status,
            serverIp = config.serverIp,
            latencyMs = (SystemClock.elapsedRealtime() - startMs).coerceAtLeast(1),
            answer = answerText,
            blockCategory = blockedCategory,
        )
    }

    private fun buildIpv4UdpReply(
        requestPacket: ByteArray,
        ihl: Int,
        dnsPayload: ByteArray,
    ): ByteArray {
        val totalLength = 20 + 8 + dnsPayload.size
        val reply = ByteArray(totalLength)
        val buf = ByteBuffer.wrap(reply)

        // IPv4 header
        buf.put(0x45.toByte()) // Version 4, IHL 5 (20 bytes)
        buf.put(0x00) // DSCP/ECN
        buf.putShort(totalLength.toShort())
        buf.putShort(0x0000) // Identification
        buf.putShort(0x4000) // Don't Fragment
        buf.put(64.toByte()) // TTL
        buf.put(17.toByte()) // UDP
        buf.putShort(0x0000) // Header checksum placeholder
        // Swap source and destination IP
        buf.put(requestPacket, 16, 4)
        buf.put(requestPacket, 12, 4)

        // IPv4 header checksum
        val ipChecksum = computeChecksum(reply, 0, 20)
        buf.putShort(10, ipChecksum.toShort())

        // UDP header (swap source & destination ports)
        val udpLen = 8 + dnsPayload.size
        buf.put(requestPacket[ihl + 2])
        buf.put(requestPacket[ihl + 3])
        buf.put(requestPacket[ihl])
        buf.put(requestPacket[ihl + 1])
        buf.putShort(udpLen.toShort())
        buf.putShort(0x0000) // Optional UDP checksum in IPv4

        // DNS payload
        buf.put(dnsPayload)
        return reply
    }

    private fun computeChecksum(data: ByteArray, offset: Int, length: Int): Int {
        var sum = 0
        var i = offset
        while (i < offset + length) {
            val high = (data[i].toInt() and 0xFF) shl 8
            val low = if (i + 1 < offset + length) data[i + 1].toInt() and 0xFF else 0
            sum += high or low
            i += 2
        }
        while ((sum shr 16) != 0) {
            sum = (sum and 0xFFFF) + (sum shr 16)
        }
        return sum.inv() and 0xFFFF
    }

    private fun stopTunnel() {
        running.set(false)
        readerThread?.interrupt()
        readerThread = null
        try {
            vpnInterface?.close()
        } catch (_: Exception) {
        }
        vpnInterface = null
        VpnEventBus.emitState("disconnected")
        stopForeground(STOP_FOREGROUND_REMOVE)
    }

    override fun onDestroy() {
        stopTunnel()
        workerPool.shutdownNow()
        super.onDestroy()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "SatuDNS VPN",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Menjaga enkripsi DNS SatuDNS tetap aktif"
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val stopIntent = PendingIntent.getService(
            this,
            1,
            Intent(this, SatuDnsVpnService::class.java).apply { action = ACTION_STOP },
            PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("SatuDNS Terhubung")
            .setContentText("DNS dienkripsi via ${upstreamConfig.protocol.uppercase()} (${upstreamConfig.serverIp})")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Putuskan",
                    stopIntent,
                ).build()
            )
            .build()
    }
}
