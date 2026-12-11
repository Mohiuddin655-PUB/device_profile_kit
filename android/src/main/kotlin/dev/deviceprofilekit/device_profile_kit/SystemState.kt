package dev.deviceprofilekit.device_profile_kit

import android.content.Context
import android.os.Build
import android.os.PowerManager
import android.provider.Settings

// Live conditions read both for the specs map and for each signal, so the
// two never disagree on how a value is normalised.
internal class SystemState(private val context: Context) {
    private val powerManager: PowerManager? =
        context.getSystemService(Context.POWER_SERVICE) as? PowerManager

    fun powerSave(): Boolean = runCatching { powerManager?.isPowerSaveMode ?: false }.getOrDefault(false)

    fun thermal(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return 0
        return runCatching { normaliseThermal(powerManager?.currentThermalStatus ?: 0) }.getOrDefault(0)
    }

    fun animationScale(): Double = runCatching {
        Settings.Global.getFloat(
            context.contentResolver,
            Settings.Global.ANIMATOR_DURATION_SCALE,
            1f,
        ).toDouble()
    }.getOrDefault(1.0)

    companion object {
        // PowerManager reports 0..6; the kit only needs normal, warm, hot, critical.
        fun normaliseThermal(status: Int): Int = when {
            status <= 1 -> 0
            status == 2 -> 1
            status == 3 -> 2
            else -> 3
        }
    }
}
