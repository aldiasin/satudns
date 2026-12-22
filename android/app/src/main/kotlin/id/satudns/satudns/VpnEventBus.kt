package id.satudns.satudns

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

object VpnEventBus {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var sink: EventChannel.EventSink? = null

    fun attach(eventSink: EventChannel.EventSink?) {
        sink = eventSink
    }

    fun emit(payload: Map<String, Any?>) {
        mainHandler.post {
            sink?.success(payload)
        }
    }

    fun emitState(state: String) {
        emit(mapOf("type" to "state", "state" to state))
    }

    fun emitQuery(
        domain: String,
        recordType: String,
        status: String,
        serverIp: String,
        latencyMs: Long,
        answer: String,
        blockCategory: String? = null,
    ) {
        emit(
            mapOf(
                "type" to "query",
                "domain" to domain,
                "recordType" to recordType,
                "status" to status,
                "serverIp" to serverIp,
                "latencyMs" to latencyMs,
                "answer" to answer,
                "blockCategory" to blockCategory,
            )
        )
    }
}
