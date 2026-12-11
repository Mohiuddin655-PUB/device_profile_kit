package dev.deviceprofilekit.device_profile_kit

import android.content.BroadcastReceiver
import android.content.ComponentCallbacks2
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.database.ContentObserver
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.EventChannel

// Observers exist only while Dart listens, so an idle app pays nothing.
internal class SignalsStreamHandler(
    private val context: Context,
    private val state: SystemState,
) : EventChannel.StreamHandler {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var powerReceiver: BroadcastReceiver? = null
    private var scaleObserver: ContentObserver? = null
    private var memoryCallbacks: ComponentCallbacks2? = null
    private var thermalListener: Any? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stop()
        sink = events
        runCatching { startPowerSave() }
        runCatching { startAnimationScale() }
        runCatching { startMemory() }
        runCatching { startThermal() }
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        sink = null
        powerReceiver?.let { runCatching { context.unregisterReceiver(it) } }
        powerReceiver = null
        scaleObserver?.let { runCatching { context.contentResolver.unregisterContentObserver(it) } }
        scaleObserver = null
        memoryCallbacks?.let { runCatching { context.unregisterComponentCallbacks(it) } }
        memoryCallbacks = null
        stopThermal()
    }

    // Native callbacks may arrive on any thread; the sink must be used on main.
    private fun send(type: String, value: Any) {
        mainHandler.post {
            sink?.success(mapOf(DeviceProfileKeys.SIGNAL_TYPE to type, DeviceProfileKeys.SIGNAL_VALUE to value))
        }
    }

    private fun startPowerSave() {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                send(DeviceProfileKeys.POWER_SAVE, state.powerSave())
            }
        }
        val filter = IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(receiver, filter)
        }
        powerReceiver = receiver
    }

    private fun startAnimationScale() {
        val observer = object : ContentObserver(mainHandler) {
            override fun onChange(selfChange: Boolean) {
                val scale = state.animationScale()
                send(DeviceProfileKeys.ANIMATION_SCALE, scale)
                send(DeviceProfileKeys.REDUCE_MOTION, scale == 0.0)
            }
        }
        val uri = Settings.Global.getUriFor(Settings.Global.ANIMATOR_DURATION_SCALE)
        context.contentResolver.registerContentObserver(uri, false, observer)
        scaleObserver = observer
    }

    private fun startMemory() {
        val callbacks = object : ComponentCallbacks2 {
            @Suppress("DEPRECATION")
            override fun onTrimMemory(level: Int) {
                // UI_HIDDEN only means the app went to the background, not that memory is short.
                if (level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW &&
                    level != ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN
                ) {
                    send(DeviceProfileKeys.MEMORY_PRESSURE, true)
                }
            }

            @Deprecated("Kept for API levels that still call it")
            override fun onLowMemory() = send(DeviceProfileKeys.MEMORY_PRESSURE, true)

            override fun onConfigurationChanged(newConfig: Configuration) {}
        }
        context.registerComponentCallbacks(callbacks)
        memoryCallbacks = callbacks
    }

    private fun startThermal() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val manager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        val listener = PowerManager.OnThermalStatusChangedListener { status ->
            send(DeviceProfileKeys.THERMAL, SystemState.normaliseThermal(status))
        }
        manager.addThermalStatusListener(listener)
        thermalListener = listener
    }

    private fun stopThermal() {
        val listener = thermalListener ?: return
        thermalListener = null
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val manager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        runCatching { manager.removeThermalStatusListener(listener as PowerManager.OnThermalStatusChangedListener) }
    }
}
