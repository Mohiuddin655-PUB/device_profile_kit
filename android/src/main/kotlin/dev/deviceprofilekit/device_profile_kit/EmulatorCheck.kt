package dev.deviceprofilekit.device_profile_kit

import android.os.Build

// Android has no API for this, so the build fields the stock emulator images are known to carry
// are matched; an emulator's specs would otherwise rank the host machine as a phone.
internal object EmulatorCheck {
    fun isEmulator(): Boolean = runCatching {
        val fingerprint = Build.FINGERPRINT.orEmpty()
        val model = Build.MODEL.orEmpty()
        val hardware = Build.HARDWARE.orEmpty()
        val product = Build.PRODUCT.orEmpty()
        fingerprint.startsWith("generic") ||
            fingerprint.contains("emulator") ||
            model.contains("Emulator") ||
            model.contains("Android SDK built for") ||
            model.startsWith("sdk_gphone") ||
            hardware.contains("goldfish") ||
            hardware.contains("ranchu") ||
            product.contains("sdk_gphone") ||
            product.contains("emulator") ||
            product.contains("simulator") ||
            product == "sdk" ||
            product.startsWith("sdk_") ||
            (Build.BRAND.orEmpty().startsWith("generic") && Build.DEVICE.orEmpty().startsWith("generic"))
    }.getOrDefault(false)
}
