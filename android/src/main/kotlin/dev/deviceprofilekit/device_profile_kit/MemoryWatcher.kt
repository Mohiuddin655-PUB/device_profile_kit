package dev.deviceprofilekit.device_profile_kit

import android.app.ActivityManager
import android.content.ComponentCallbacks2
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.os.Handler

// Pressure means the running app should shed memory now, so it is only sent while the app is in
// the foreground. Background trim levels (UI_HIDDEN, BACKGROUND, MODERATE, COMPLETE) only say the
// app may be killed later; acting on them would drop the tier for nothing.
internal class MemoryWatcher(private val context: Context, private val handler: Handler) : SignalWatcher {
    private val foreground = ForegroundTracker(context, ::onForegroundChanged)
    private val activity = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
    private var callbacks: ComponentCallbacks2? = null
    private var send: Send? = null

    // Only the change to low is worth a signal; a device that stays low would otherwise repeat it.
    private var wasLow = false
    private val poll = Runnable { checkLow() }

    override fun start(send: Send) {
        stop()
        this.send = send
        runCatching { foreground.start() }
        val memory = object : ComponentCallbacks2 {
            @Suppress("DEPRECATION")
            override fun onTrimMemory(level: Int) {
                if (level == ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW ||
                    level == ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL
                ) {
                    sendPressure()
                }
            }

            @Deprecated("Kept for API levels that still call it")
            override fun onLowMemory() = sendPressure()

            override fun onConfigurationChanged(newConfig: Configuration) {}
        }
        context.registerComponentCallbacks(memory)
        callbacks = memory
        if (foreground.isForeground) schedulePoll(now = true)
    }

    override fun stop() {
        handler.removeCallbacks(poll)
        runCatching { foreground.stop() }
        callbacks?.let { runCatching { context.unregisterComponentCallbacks(it) } }
        callbacks = null
        send = null
        wasLow = false
    }

    private fun sendPressure() {
        if (foreground.isForeground) send?.invoke(DeviceProfileKeys.MEMORY_PRESSURE, true)
    }

    private fun onForegroundChanged(isForeground: Boolean) {
        if (send == null) return
        if (isForeground) {
            schedulePoll(now = true)
        } else {
            handler.removeCallbacks(poll)
            // A fresh foreground session should report low memory again, even if it never recovered.
            wasLow = false
        }
    }

    // Android 14 stopped delivering the RUNNING_* levels, so there the kit asks for itself:
    // one cheap binder call on resume and then every POLL_MS, only while foregrounded and listened.
    private fun schedulePoll(now: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        handler.removeCallbacks(poll)
        if (now) handler.post(poll) else handler.postDelayed(poll, POLL_MS)
    }

    private fun checkLow() {
        if (send == null || !foreground.isForeground) return
        val low = runCatching {
            val info = ActivityManager.MemoryInfo()
            activity?.getMemoryInfo(info)
            info.lowMemory
        }.getOrDefault(false)
        if (low && !wasLow) sendPressure()
        wasLow = low
        schedulePoll(now = false)
    }

    private companion object {
        const val POLL_MS = 30_000L
    }
}
