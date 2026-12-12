package dev.deviceprofilekit.device_profile_kit

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.StatFs
import java.io.File

// Each value is read on its own so one failure still returns everything else.
internal class SpecsReader(private val context: Context, private val state: SystemState) {
    private val battery = BatteryReader(context)
    private val network = NetworkReader(context)
    private val display = DisplayReader(context)
    private val accessibility = AccessibilityReader(context)
    private val standby = StandbyReader(context)

    fun read(): Map<String, Any> {
        val specs = HashMap<String, Any>()
        specs[DeviceProfileKeys.PLATFORM] = DeviceProfileKeys.PLATFORM_ANDROID
        specs[DeviceProfileKeys.SDK_INT] = Build.VERSION.SDK_INT
        specs[DeviceProfileKeys.MODEL] = Build.MODEL ?: ""
        specs[DeviceProfileKeys.CPU_CORES] = Runtime.getRuntime().availableProcessors()
        specs[DeviceProfileKeys.IS_64_BIT] = Build.SUPPORTED_64_BIT_ABIS.isNotEmpty()
        specs[DeviceProfileKeys.CPU_MAX_FREQ_MHZ] = cpuMaxFreqMhz()
        specs[DeviceProfileKeys.MEDIA_PERFORMANCE_CLASS] = mediaPerformanceClass()
        specs[DeviceProfileKeys.IS_EMULATOR] = EmulatorCheck.isEmulator()
        standby.put(specs)
        putDrifting(specs)
        return specs
    }

    // Only what can change while the app runs, so a resume costs a few cheap reads. Display is
    // here because a foldable changes size and rate when it opens.
    fun refresh(): Map<String, Any> {
        val specs = HashMap<String, Any>()
        putDrifting(specs)
        return specs
    }

    private fun putDrifting(specs: HashMap<String, Any>) {
        putMemory(specs)
        putDisk(specs)
        runCatching {
            val scale = state.animationScale()
            specs[DeviceProfileKeys.ANIMATION_SCALE] = scale
            specs[DeviceProfileKeys.REDUCE_MOTION] = scale == 0.0
        }
        runCatching { specs[DeviceProfileKeys.POWER_SAVE] = state.powerSave() }
        runCatching { specs[DeviceProfileKeys.THERMAL] = state.thermal() }
        runCatching { battery.put(specs) }
        runCatching { network.put(specs) }
        runCatching { display.put(specs) }
        runCatching { accessibility.put(specs) }
    }

    private fun putMemory(specs: HashMap<String, Any>) {
        runCatching {
            val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val info = ActivityManager.MemoryInfo()
            manager.getMemoryInfo(info)
            specs[DeviceProfileKeys.TOTAL_RAM_BYTES] = info.totalMem
            specs[DeviceProfileKeys.AVAILABLE_RAM_BYTES] = info.availMem
            specs[DeviceProfileKeys.LOW_RAM_DEVICE] = manager.isLowRamDevice
            specs[DeviceProfileKeys.HEAP_LIMIT_MB] = manager.memoryClass
        }
    }

    private fun putDisk(specs: HashMap<String, Any>) {
        runCatching {
            val stat = StatFs(context.filesDir.path)
            specs[DeviceProfileKeys.TOTAL_DISK_BYTES] = stat.totalBytes
            specs[DeviceProfileKeys.FREE_DISK_BYTES] = stat.availableBytes
        }
    }

    private fun mediaPerformanceClass(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return 0
        return Build.VERSION.MEDIA_PERFORMANCE_CLASS
    }

    // Some vendors hide cpufreq; 0 tells Dart the clock is unknown.
    private fun cpuMaxFreqMhz(): Int = runCatching {
        val cpus = File(CPU_DIR).listFiles { file -> CPU_NAME.matches(file.name) } ?: return 0
        var maxKhz = 0L
        for (cpu in cpus) {
            val khz = runCatching {
                File(cpu, MAX_FREQ_FILE).readText().trim().toLong()
            }.getOrDefault(0L)
            if (khz > maxKhz) maxKhz = khz
        }
        (maxKhz / 1000).toInt()
    }.getOrDefault(0)

    private companion object {
        const val CPU_DIR = "/sys/devices/system/cpu/"
        const val MAX_FREQ_FILE = "cpufreq/cpuinfo_max_freq"
        val CPU_NAME = Regex("cpu[0-9]+")
    }
}
