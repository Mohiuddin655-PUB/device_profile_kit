package dev.deviceprofilekit.device_profile_kit

import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.provider.Settings

// Bold text, high-contrast text and font scale.
internal class AccessibilityReader(private val context: Context) {
    fun put(specs: MutableMap<String, Any>) {
        runCatching {
            val config = context.resources.configuration
            specs[DeviceProfileKeys.FONT_SCALE] = config.fontScale.toDouble()
            specs[DeviceProfileKeys.BOLD_TEXT] = boldText(config)
        }
        specs[DeviceProfileKeys.HIGH_CONTRAST] = highContrast()
    }

    // The setting is hidden from the SDK; some builds refuse the read, which counts as off.
    fun highContrast(): Boolean = runCatching {
        Settings.Secure.getInt(context.contentResolver, HIGH_TEXT_CONTRAST, 0) == 1
    }.getOrDefault(false)

    companion object {
        const val HIGH_TEXT_CONTRAST = "high_text_contrast_enabled"

        // Bold text exists as a system setting from Android 12.
        fun boldText(config: Configuration): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return false
            return config.fontWeightAdjustment != Configuration.FONT_WEIGHT_ADJUSTMENT_UNDEFINED &&
                config.fontWeightAdjustment > 0
        }
    }
}
