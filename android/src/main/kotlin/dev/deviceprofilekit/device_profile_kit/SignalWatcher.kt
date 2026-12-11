package dev.deviceprofilekit.device_profile_kit

import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.os.Build

internal typealias Send = (type: String, value: Any) -> Unit

// One live condition: starts its native observer on listen, removes it on cancel.
internal interface SignalWatcher {
    fun start(send: Send)
    fun stop()
}

// Android 13 wants every runtime receiver marked; system broadcasts still reach a not-exported one.
internal fun Context.registerSystemReceiver(receiver: BroadcastReceiver, filter: IntentFilter) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
    } else {
        registerReceiver(receiver, filter)
    }
}

internal fun Context.unregisterSafely(receiver: BroadcastReceiver?) {
    receiver?.let { runCatching { unregisterReceiver(it) } }
}
