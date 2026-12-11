package dev.deviceprofilekit.device_profile_kit

import android.app.ActivityManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build

// How freely the system lets this app run in the background (Android 9+).
internal class StandbyReader(private val context: Context) {
    fun put(specs: MutableMap<String, Any>) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        runCatching {
            val usage = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            if (usage != null) specs[DeviceProfileKeys.STANDBY_BUCKET] = usage.appStandbyBucket
        }
        runCatching {
            val activity = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
            if (activity != null) specs[DeviceProfileKeys.BACKGROUND_RESTRICTED] = activity.isBackgroundRestricted
        }
    }
}
