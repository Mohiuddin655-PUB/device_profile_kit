package dev.deviceprofilekit.device_profile_kit

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

// Observers exist only while Dart listens, so an idle app pays nothing. The core ones (the tier
// depends on them) run for the whole listen; each group runs only while Dart wants it.
// Everything here is called on main: stream callbacks and method calls both arrive there.
internal class SignalsStreamHandler(context: Context, state: SystemState) : EventChannel.StreamHandler {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null

    // Only touched on main, inside send's post.
    private val lastSent = HashMap<String, Any>()

    private val core: List<SignalWatcher> = listOf(
        PowerSaveWatcher(context, state),
        AnimationScaleWatcher(context, state, mainHandler),
        MemoryWatcher(context, mainHandler),
        ThermalWatcher(context),
    )

    private val groups: Map<String, SignalWatcher> = mapOf(
        DeviceProfileKeys.GROUP_BATTERY to BatteryWatcher(context),
        DeviceProfileKeys.GROUP_NETWORK to NetworkWatcher(context),
        DeviceProfileKeys.GROUP_ACCESSIBILITY to AccessibilityWatcher(context, mainHandler),
    )

    // Kept across listens, so a call that lands before onListen still applies.
    private var wanted: Set<String> = emptySet()
    private val running = HashSet<String>()

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stop()
        sink = events
        val send: Send = ::send
        // Each watcher on its own, so one refused observer still leaves the rest running.
        core.forEach { watcher -> runCatching { watcher.start(send) } }
        applyGroups()
    }

    override fun onCancel(arguments: Any?) = stop()

    fun watchGroups(keys: Set<String>) {
        val next = keys.filter { it in groups }.toSet()
        if (next == wanted) return
        wanted = next
        if (sink != null) applyGroups()
    }

    fun stop() {
        sink = null
        core.forEach { watcher -> runCatching { watcher.stop() } }
        groups.values.forEach { watcher -> runCatching { watcher.stop() } }
        running.clear()
        mainHandler.post { lastSent.clear() }
    }

    private fun applyGroups() {
        (running - wanted).forEach { key ->
            running.remove(key)
            runCatching { groups[key]?.stop() }
        }
        val starting = wanted - running
        if (starting.isEmpty()) return
        // Dart may have moved on through resume refreshes while a group was off, so its first
        // values must go through; posted first, so it runs before anything the starts send.
        mainHandler.post { lastSent.clear() }
        starting.forEach { key ->
            running.add(key)
            runCatching { groups[key]?.start(::send) }
        }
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
