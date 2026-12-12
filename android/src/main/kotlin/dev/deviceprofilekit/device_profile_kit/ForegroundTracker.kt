package dev.deviceprofilekit.device_profile_kit

import android.app.Activity
import android.app.ActivityManager
import android.app.Application
import android.content.Context
import android.os.Bundle

// Whether any of the app's activities is started, without the lifecycle-process library: the kit
// takes no dependencies. Activities started before tracking began are unknown, so the process
// importance seeds the count; a resume repairs any undercount that leaves.
internal class ForegroundTracker(
    private val context: Context,
    private val onChange: (isForeground: Boolean) -> Unit,
) {
    private var started = 0
    private var callbacks: Application.ActivityLifecycleCallbacks? = null

    val isForeground: Boolean
        get() = started > 0

    fun start() {
        if (callbacks != null) return
        val app = context.applicationContext as? Application ?: return
        started = if (processVisible()) 1 else 0
        val lifecycle = object : Application.ActivityLifecycleCallbacks {
            override fun onActivityStarted(activity: Activity) = set(started + 1)

            override fun onActivityStopped(activity: Activity) = set(maxOf(0, started - 1))

            override fun onActivityResumed(activity: Activity) {
                if (started == 0) set(1)
            }

            override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {}
            override fun onActivityPaused(activity: Activity) {}
            override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}
            override fun onActivityDestroyed(activity: Activity) {}
        }
        app.registerActivityLifecycleCallbacks(lifecycle)
        callbacks = lifecycle
    }

    fun stop() {
        val lifecycle = callbacks ?: return
        callbacks = null
        (context.applicationContext as? Application)?.let { app ->
            runCatching { app.unregisterActivityLifecycleCallbacks(lifecycle) }
        }
        started = 0
    }

    private fun set(next: Int) {
        val was = started > 0
        started = next
        val now = started > 0
        if (was != now) runCatching { onChange(now) }
    }

    // Visible but not focused (split screen) still counts: the user sees the app.
    private fun processVisible(): Boolean = runCatching {
        val info = ActivityManager.RunningAppProcessInfo()
        ActivityManager.getMyMemoryState(info)
        info.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND ||
            info.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE
    }.getOrDefault(true)
}
