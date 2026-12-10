package org.ocfproject.ocf.preview

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.StatFs

/** Conservative, passive snapshot. Never prompts, connects, or changes network state. */
internal object OfficialPackTransferEnvironment {
    fun read(context: Context): Map<String, Any> {
        val free = runCatching { StatFs(context.filesDir.canonicalPath).availableBytes }
            .getOrDefault(0L).coerceAtLeast(0L)
        val network = runCatching {
            val manager = context.getSystemService(ConnectivityManager::class.java)
            val caps = manager.activeNetwork?.let(manager::getNetworkCapabilities)
            val validated = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true &&
                caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
            val unmetered = validated && caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) == true &&
                !manager.isActiveNetworkMetered
            validated to unmetered
        }.getOrDefault(false to false)
        return mapOf("availableBytes" to free, "validated" to network.first, "unmetered" to network.second)
    }
}
