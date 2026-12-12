package dev.deviceprofilekit.device_profile_kit

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities

internal class NetworkWatcher(private val context: Context) : SignalWatcher {
    private val reader = NetworkReader(context)
    private var callback: ConnectivityManager.NetworkCallback? = null
    private var dataSaverReceiver: BroadcastReceiver? = null

    override fun start(send: Send) {
        runCatching { startNetwork(send) }
        runCatching { startDataSaver(send) }
    }

    private fun startNetwork(send: Send) {
        val manager = reader.manager ?: return
        val network = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                send(DeviceProfileKeys.NETWORK_TYPE, NetworkReader.typeOf(caps))
                send(DeviceProfileKeys.METERED, NetworkReader.meteredOf(caps))
                send(DeviceProfileKeys.LINK_DOWN_KBPS, caps.linkDownstreamBandwidthKbps)
                send(DeviceProfileKeys.LINK_UP_KBPS, caps.linkUpstreamBandwidthKbps)
            }

            // Offline costs nothing per byte; without this the last network's metered value stays.
            // Some vendors send onLost for a network that is no longer the default (a switch from
            // Wi-Fi to cellular), so it only counts while no other network has taken over.
            override fun onLost(network: Network) {
                val current = runCatching { manager.activeNetwork }.getOrNull()
                if (current != null && current != network) return
                send(DeviceProfileKeys.NETWORK_TYPE, DeviceProfileKeys.NETWORK_NONE)
                send(DeviceProfileKeys.METERED, false)
                send(DeviceProfileKeys.LINK_DOWN_KBPS, 0)
                send(DeviceProfileKeys.LINK_UP_KBPS, 0)
                send(DeviceProfileKeys.DATA_SAVER, reader.dataSaver())
            }
        }
        manager.registerDefaultNetworkCallback(network)
        callback = network
    }

    private fun startDataSaver(send: Send) {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) = send(DeviceProfileKeys.DATA_SAVER, reader.dataSaver())
        }
        context.registerSystemReceiver(receiver, IntentFilter(ConnectivityManager.ACTION_RESTRICT_BACKGROUND_CHANGED))
        dataSaverReceiver = receiver
        // The network callback reports at once, this broadcast doesn't; the group may start long after init.
        send(DeviceProfileKeys.DATA_SAVER, reader.dataSaver())
    }

    override fun stop() {
        callback?.let { network -> runCatching { reader.manager?.unregisterNetworkCallback(network) } }
        callback = null
        context.unregisterSafely(dataSaverReceiver)
        dataSaverReceiver = null
    }
}
