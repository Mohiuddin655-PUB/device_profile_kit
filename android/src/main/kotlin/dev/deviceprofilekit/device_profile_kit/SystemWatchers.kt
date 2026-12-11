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
import android.os.PowerManager
import android.provider.Settings

internal class PowerSaveWatcher(private val context: Context, private val state: SystemState) : SignalWatcher {
    private var receiver: BroadcastReceiver? = null

    override fun start(send: Send) {
        val power = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) = send(DeviceProfileKeys.POWER_SAVE, state.powerSave())
        }
        context.registerSystemReceiver(power, IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED))
        receiver = power
    }

    override fun stop() {
        context.unregisterSafely(receiver)
        receiver = null
    }
}

internal class AnimationScaleWatcher(
    private val context: Context,
    private val state: SystemState,
    private val handler: Handler,
) : SignalWatcher {
    private var observer: ContentObserver? = null

    override fun start(send: Send) {
        val scaleObserver = object : ContentObserver(handler) {
            override fun onChange(selfChange: Boolean) {
                val scale = state.animationScale()
                send(DeviceProfileKeys.ANIMATION_SCALE, scale)
                send(DeviceProfileKeys.REDUCE_MOTION, scale == 0.0)
            }
        }
        val uri = Settings.Global.getUriFor(Settings.Global.ANIMATOR_DURATION_SCALE)
        context.contentResolver.registerContentObserver(uri, false, scaleObserver)
        observer = scaleObserver
    }

    override fun stop() {
        observer?.let { runCatching { context.contentResolver.unregisterContentObserver(it) } }
        observer = null
    }
}

internal class MemoryWatcher(private val context: Context) : SignalWatcher {
    private var callbacks: ComponentCallbacks2? = null

    override fun start(send: Send) {
        val memory = object : ComponentCallbacks2 {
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
        context.registerComponentCallbacks(memory)
        callbacks = memory
    }

    override fun stop() {
        callbacks?.let { runCatching { context.unregisterComponentCallbacks(it) } }
        callbacks = null
    }
}

internal class ThermalWatcher(private val context: Context) : SignalWatcher {
    private var listener: Any? = null

    override fun start(send: Send) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val manager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        val thermal = PowerManager.OnThermalStatusChangedListener { status ->
            send(DeviceProfileKeys.THERMAL, SystemState.normaliseThermal(status))
        }
        manager.addThermalStatusListener(thermal)
        listener = thermal
    }

    override fun stop() {
        val thermal = listener ?: return
        listener = null
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val manager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        runCatching { manager.removeThermalStatusListener(thermal as PowerManager.OnThermalStatusChangedListener) }
    }
}
