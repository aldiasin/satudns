package id.satudns.satudns

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "id.satudns.satudns/vpn"
        private const val EVENT_CHANNEL = "id.satudns.satudns/vpn_events"
        private const val VPN_PERMISSION_REQUEST = 1001
    }

    private var pendingPrepareResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    VpnEventBus.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    VpnEventBus.attach(null)
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "prepareVpn" -> {
                        val intent = VpnService.prepare(this)
                        if (intent == null) {
                            result.success(true)
                        } else {
                            pendingPrepareResult = result
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, VPN_PERMISSION_REQUEST)
                        }
                    }

                    "startVpn" -> {
                        val serviceIntent = buildServiceIntent(
                            action = SatuDnsVpnService.ACTION_START,
                            args = call.arguments as? Map<*, *>,
                        )
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(serviceIntent)
                        } else {
                            startService(serviceIntent)
                        }
                        result.success(true)
                    }

                    "updateConfig" -> {
                        val serviceIntent = buildServiceIntent(
                            action = SatuDnsVpnService.ACTION_UPDATE,
                            args = call.arguments as? Map<*, *>,
                        )
                        startService(serviceIntent)
                        result.success(true)
                    }

                    "stopVpn" -> {
                        val serviceIntent = Intent(this, SatuDnsVpnService::class.java).apply {
                            action = SatuDnsVpnService.ACTION_STOP
                        }
                        startService(serviceIntent)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun buildServiceIntent(action: String, args: Map<*, *>?): Intent {
        return Intent(this, SatuDnsVpnService::class.java).apply {
            this.action = action
            args?.let {
                putExtra("ipv4", it["ipv4"] as? String ?: "1.1.1.1")
                putExtra("dohUrl", it["dohUrl"] as? String ?: "https://cloudflare-dns.com/dns-query")
                putExtra("dotHostname", it["dotHostname"] as? String ?: "one.one.one.one")
                putExtra("protocol", it["protocol"] as? String ?: "doh")
                putExtra("blockMalware", it["blockMalware"] as? Boolean ?: true)
                putExtra("blockAds", it["blockAds"] as? Boolean ?: true)
                putExtra("blockAdult", it["blockAdult"] as? Boolean ?: false)
                @Suppress("UNCHECKED_CAST")
                val custom = (it["customBlockedDomains"] as? List<String>) ?: emptyList()
                putStringArrayListExtra("customBlockedDomains", ArrayList(custom))
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == VPN_PERMISSION_REQUEST) {
            pendingPrepareResult?.success(resultCode == Activity.RESULT_OK)
            pendingPrepareResult = null
        }
    }
}
