package dev.deviceprofilekit.device_profile_kit

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities

// Network type, metered, Data Saver and the link speed estimate; needs only ACCESS_NETWORK_STATE.
// The radio generation is left out: reading it needs READ_PHONE_STATE.
internal class NetworkReader(context: Context) {
    val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager

    fun put(specs: MutableMap<String, Any>) {
        val connectivity = manager ?: return
        runCatching {
            val caps = connectivity.activeNetwork?.let { connectivity.getNetworkCapabilities(it) }
            specs[DeviceProfileKeys.NETWORK_TYPE] = typeOf(caps)
            specs[DeviceProfileKeys.METERED] = connectivity.isActiveNetworkMetered
            specs[DeviceProfileKeys.LINK_DOWN_KBPS] = caps?.linkDownstreamBandwidthKbps ?: 0
            specs[DeviceProfileKeys.LINK_UP_KBPS] = caps?.linkUpstreamBandwidthKbps ?: 0
        }
        runCatching { specs[DeviceProfileKeys.DATA_SAVER] = dataSaver() }
    }

    // Only "enabled" restricts this app; "whitelisted" means the user exempted it.
    fun dataSaver(): Boolean = runCatching {
        manager?.restrictBackgroundStatus == ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED
    }.getOrDefault(false)

    companion object {
        fun typeOf(caps: NetworkCapabilities?): String = when {
            caps == null -> DeviceProfileKeys.NETWORK_NONE
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> DeviceProfileKeys.NETWORK_WIFI
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> DeviceProfileKeys.NETWORK_CELLULAR
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> DeviceProfileKeys.NETWORK_ETHERNET
            else -> DeviceProfileKeys.NETWORK_OTHER
        }

        fun meteredOf(caps: NetworkCapabilities): Boolean =
            !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
    }
}
