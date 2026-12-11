package dev.deviceprofilekit.device_profile_kit

import android.content.Context
import android.hardware.display.DisplayManager
import android.view.Display

// The built-in display's fastest mode and its size in logical pixels.
internal class DisplayReader(private val context: Context) {
    fun put(specs: MutableMap<String, Any>) {
        runCatching {
            val manager = context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager ?: return
            val display = manager.getDisplay(Display.DEFAULT_DISPLAY) ?: return
            val maxRate = display.supportedModes.maxOfOrNull { it.refreshRate } ?: display.refreshRate
            specs[DeviceProfileKeys.REFRESH_RATE] = maxRate.toDouble()
            val density = context.resources.displayMetrics.density
            if (density <= 0f) return
            // The mode's physical size covers the whole panel, bars included, unlike the app's metrics.
            val mode = display.mode
            specs[DeviceProfileKeys.SCREEN_WIDTH] = (mode.physicalWidth / density).toDouble()
            specs[DeviceProfileKeys.SCREEN_HEIGHT] = (mode.physicalHeight / density).toDouble()
            specs[DeviceProfileKeys.PIXEL_RATIO] = density.toDouble()
        }
    }
}
