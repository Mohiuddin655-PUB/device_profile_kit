package dev.deviceprofilekit.device_profile_kit

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter

internal class BatteryWatcher(private val context: Context) : SignalWatcher {
    private var receiver: BroadcastReceiver? = null

    // The handler drops repeats, so the frequent battery broadcast only reaches Dart on a 5% step or a plug change.
    override fun start(send: Send) {
        val battery = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val changed = intent ?: return
                send(DeviceProfileKeys.BATTERY_LEVEL, BatteryReader.levelOf(changed))
                send(DeviceProfileKeys.CHARGING, BatteryReader.chargingOf(changed))
            }
        }
        context.registerSystemReceiver(battery, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        receiver = battery
    }

    override fun stop() {
        context.unregisterSafely(receiver)
        receiver = null
    }
}
