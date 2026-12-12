package dev.deviceprofilekit.device_profile_kit

import android.content.Context
import android.content.Intent
import android.os.BatteryManager

// Battery level and charging, from BatteryManager or a battery broadcast.
internal class BatteryReader(context: Context) {
    private val manager = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager

    fun put(specs: MutableMap<String, Any>) {
        val battery = manager ?: return
        runCatching {
            val percent = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
            specs[DeviceProfileKeys.BATTERY_LEVEL] = coarse(percent, 100)
        }
        runCatching { specs[DeviceProfileKeys.CHARGING] = battery.isCharging }
    }

    companion object {
        // Battery broadcasts arrive for every voltage and temperature tick;
        // 5% steps keep Dart from rebuilding for changes nobody acts on.
        // Floored, not rounded, like Dart's batteryStep: a rounded 15% could be 12.5%,
        // so a "below 15%" check would only fire at 12.5%.
        fun coarse(level: Int, scale: Int): Double {
            if (level < 0 || scale <= 0) return -1.0
            val steps = level * 20 / scale
            return steps.coerceIn(0, 20) / 20.0
        }

        fun levelOf(intent: Intent): Double = coarse(
            intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1),
            intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1),
        )

        // Full while plugged in counts as charging: the battery is not draining.
        fun chargingOf(intent: Intent): Boolean {
            val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
            return status == BatteryManager.BATTERY_STATUS_CHARGING ||
                status == BatteryManager.BATTERY_STATUS_FULL
        }
    }
}
