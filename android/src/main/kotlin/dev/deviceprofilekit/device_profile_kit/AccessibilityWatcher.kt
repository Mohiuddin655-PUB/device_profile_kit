package dev.deviceprofilekit.device_profile_kit

import android.content.ComponentCallbacks
import android.content.Context
import android.content.res.Configuration
import android.database.ContentObserver
import android.os.Handler
import android.provider.Settings

internal class AccessibilityWatcher(private val context: Context, private val handler: Handler) : SignalWatcher {
    private val reader = AccessibilityReader(context)
    private var callbacks: ComponentCallbacks? = null
    private var contrastObserver: ContentObserver? = null

    override fun start(send: Send) {
        runCatching { startConfiguration(send) }
        runCatching { startContrast(send) }
    }

    // Font scale and bold text both arrive as a configuration change.
    private fun startConfiguration(send: Send) {
        val configuration = object : ComponentCallbacks {
            override fun onConfigurationChanged(newConfig: Configuration) {
                send(DeviceProfileKeys.FONT_SCALE, newConfig.fontScale.toDouble())
                send(DeviceProfileKeys.BOLD_TEXT, AccessibilityReader.boldText(newConfig))
            }

            @Deprecated("Kept for API levels that still call it")
            override fun onLowMemory() {}
        }
        context.registerComponentCallbacks(configuration)
        callbacks = configuration
    }

    private fun startContrast(send: Send) {
        val observer = object : ContentObserver(handler) {
            override fun onChange(selfChange: Boolean) = send(DeviceProfileKeys.HIGH_CONTRAST, reader.highContrast())
        }
        val uri = Settings.Secure.getUriFor(AccessibilityReader.HIGH_TEXT_CONTRAST)
        context.contentResolver.registerContentObserver(uri, false, observer)
        contrastObserver = observer
    }

    override fun stop() {
        callbacks?.let { runCatching { context.unregisterComponentCallbacks(it) } }
        callbacks = null
        contrastObserver?.let { runCatching { context.contentResolver.unregisterContentObserver(it) } }
        contrastObserver = null
    }
}
