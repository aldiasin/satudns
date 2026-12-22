package id.satudns.satudns

import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory

data class UpstreamConfig(
    val serverIp: String,
    val dohUrl: String,
    val dotHostname: String,
    val protocol: String, // "doh" or "dot"
)

object DnsForwarder {
    private const val TIMEOUT_MS = 5000

    fun forward(query: ByteArray, config: UpstreamConfig): ByteArray {
        return if (config.protocol == "dot") {
            forwardDoT(query, config.dotHostname)
        } else {
            forwardDoH(query, config.dohUrl)
        }
    }

    private fun forwardDoH(query: ByteArray, dohUrl: String): ByteArray {
        val connection = (URL(dohUrl).openConnection() as HttpsURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = TIMEOUT_MS
            readTimeout = TIMEOUT_MS
            setRequestProperty("Content-Type", "application/dns-message")
            setRequestProperty("Accept", "application/dns-message")
            setFixedLengthStreamingMode(query.size)
        }
        return try {
            connection.outputStream.use { it.write(query) }
            if (connection.responseCode != HttpsURLConnection.HTTP_OK) {
                throw IllegalStateException("DoH HTTP ${connection.responseCode}")
            }
            connection.inputStream.use { it.readBytes() }
        } finally {
            connection.disconnect()
        }
    }

    private fun forwardDoT(query: ByteArray, hostname: String): ByteArray {
        val socket = SSLSocketFactory.getDefault().createSocket(hostname, 853) as SSLSocket
        socket.soTimeout = TIMEOUT_MS
        return socket.use { s ->
            s.startHandshake()
            val out = DataOutputStream(s.outputStream)
            out.writeShort(query.size)
            out.write(query)
            out.flush()

            val input = DataInputStream(s.inputStream)
            val responseLen = input.readUnsignedShort()
            val response = ByteArray(responseLen)
            input.readFully(response)
            response
        }
    }

    /** Builds a synthetic NOERROR DNS response returning 0.0.0.0 for blocked A queries (or empty for others). */
    fun buildBlockedResponse(query: ByteArray): ByteArray {
        if (query.size < 12) return query
        val qEnd = findQuestionEnd(query)
        val header = query.copyOf(qEnd)
        // Flags: QR=1, RD=1, RA=1, RCODE=0 (NOERROR)
        header[2] = 0x81.toByte()
        header[3] = 0x80.toByte()
        // Answer count = 1 for A record
        header[6] = 0x00
        header[7] = 0x01
        // NSCOUNT = 0, ARCOUNT = 0
        header[8] = 0x00; header[9] = 0x00
        header[10] = 0x00; header[11] = 0x00

        // Answer RR pointing to question name (0xC00C), type A (1), class IN (1), TTL 60, RDLEN 4, 0.0.0.0
        val answer = byteArrayOf(
            0xC0.toByte(), 0x0C,
            0x00, 0x01,
            0x00, 0x01,
            0x00, 0x00, 0x00, 0x3C,
            0x00, 0x04,
            0x00, 0x00, 0x00, 0x00
        )
        return header + answer
    }

    fun extractQueryDomain(dnsPayload: ByteArray): String {
        if (dnsPayload.size < 13) return ""
        val labels = mutableListOf<String>()
        var idx = 12
        while (idx < dnsPayload.size) {
            val len = dnsPayload[idx].toInt() and 0xFF
            if (len == 0 || len >= 64) break
            idx++
            if (idx + len > dnsPayload.size) break
            labels.add(String(dnsPayload, idx, len, Charsets.US_ASCII))
            idx += len
        }
        return labels.joinToString(".")
    }

    fun extractQueryType(dnsPayload: ByteArray): String {
        val qEnd = findQuestionEnd(dnsPayload)
        if (qEnd < 4 || qEnd > dnsPayload.size) return "A"
        val qType = ((dnsPayload[qEnd - 4].toInt() and 0xFF) shl 8) or
            (dnsPayload[qEnd - 3].toInt() and 0xFF)
        return when (qType) {
            1 -> "A"
            28 -> "AAAA"
            5 -> "CNAME"
            15 -> "MX"
            16 -> "TXT"
            65 -> "HTTPS"
            else -> "TYPE$qType"
        }
    }

    private fun findQuestionEnd(dnsPayload: ByteArray): Int {
        var idx = 12
        while (idx < dnsPayload.size) {
            val len = dnsPayload[idx].toInt() and 0xFF
            if (len == 0) {
                return (idx + 5).coerceAtMost(dnsPayload.size)
            }
            idx += len + 1
        }
        return dnsPayload.size
    }
}
