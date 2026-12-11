package dev.deviceprofilekit.device_profile_kit

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/** Reads device specs and streams live conditions for device_profile_kit. */
class DeviceProfileKitPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var methodChannel: MethodChannel? = null
    private var signalsChannel: EventChannel? = null
    private var signals: SignalsStreamHandler? = null
    private var specsReader: SpecsReader? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    // sysfs and StatFs touch the disk, so specs are read off the main thread.
    private var worker: ExecutorService? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        worker = Executors.newSingleThreadExecutor()
        val state = SystemState(context)
        specsReader = SpecsReader(context, state)
        methodChannel = MethodChannel(binding.binaryMessenger, DeviceProfileKeys.METHOD_CHANNEL).also {
            it.setMethodCallHandler(this)
        }
        val handler = SignalsStreamHandler(context, state)
        signals = handler
        signalsChannel = EventChannel(binding.binaryMessenger, DeviceProfileKeys.SIGNALS_CHANNEL).also {
            it.setStreamHandler(handler)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == DeviceProfileKeys.WATCH_GROUPS_METHOD) {
            val keys = (call.arguments as? List<*>)?.filterIsInstance<String>()?.toSet() ?: emptySet()
            runCatching { signals?.watchGroups(keys) }
            result.success(null)
            return
        }
        val refresh = when (call.method) {
            DeviceProfileKeys.SPECS_METHOD -> false
            DeviceProfileKeys.REFRESH_METHOD -> true
            else -> {
                result.notImplemented()
                return
            }
        }
        val reader = specsReader
        val executor = worker
        if (reader == null || executor == null) {
            result.success(emptyMap<String, Any>())
            return
        }
        val started = runCatching {
            executor.execute {
                val specs = runCatching { if (refresh) reader.refresh() else reader.read() }.getOrDefault(emptyMap())
                mainHandler.post { result.success(specs) }
            }
        }
        if (started.isFailure) result.success(emptyMap<String, Any>())
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        signalsChannel?.setStreamHandler(null)
        signalsChannel = null
        signals?.stop()
        signals = null
        specsReader = null
        worker?.shutdown()
        worker = null
    }
}
