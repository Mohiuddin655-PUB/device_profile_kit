package dev.deviceprofilekit.device_profile_kit

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

// Observers exist only while Dart listens, so an idle app pays nothing.
internal class SignalsStreamHandler(context: Context, state: SystemState) : EventChannel.StreamHandler {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null

    // Only touched on main, inside send's post.
    private val lastSent = HashMap<String, Any>()

    private val watchers: List<SignalWatcher> = listOf(
        PowerSaveWatcher(context, state),
        AnimationScaleWatcher(context, state, mainHandler),
        MemoryWatcher(context),
        ThermalWatcher(context),
        BatteryWatcher(context),
        NetworkWatcher(context),
        AccessibilityWatcher(context, mainHandler),
    )

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stop()
        sink = events
        val send: Send = ::send
        // Each watcher on its own, so one refused observer still leaves the rest running.
        watchers.forEach { watcher -> runCatching { watcher.start(send) } }
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        sink = null
        watchers.forEach { watcher -> runCatching { watcher.stop() } }
        mainHandler.post { lastSent.clear() }
    }

    // Native callbacks may arrive on any thread; the sink must be used on main.
    // Repeats are dropped, because several observers fire far more often than their value changes.
    private fun send(type: String, value: Any) {
        mainHandler.post {
            val out = sink ?: return@post
            if (type != DeviceProfileKeys.MEMORY_PRESSURE && lastSent[type] == value) return@post
            lastSent[type] = value
            out.success(mapOf(DeviceProfileKeys.SIGNAL_TYPE to type, DeviceProfileKeys.SIGNAL_VALUE to value))
        }
    }
}
