// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.Activity
import android.content.Context

/** Store, Labs, default test and developer builds cannot request installs. */
@Suppress("UNUSED_PARAMETER")
internal object PreviewSystemInstaller {
    internal data class Verified(val status: String)
    fun available(context: Context): Boolean = false
    fun readiness(context: Context): String = "unavailable"
    fun manualSaveAvailable(context: Context): Boolean = false
    fun saveToDownloads(context: Context, stage: String, receipt: Map<*, *>, active: () -> Boolean): String = "unavailable"
    fun openDownloads(activity: Activity): Boolean = false
    fun openSourceSettings(activity: Activity): Boolean = false
    fun verify(context: Context, stage: String, receipt: Map<*, *>): Verified = Verified("unavailable")
    fun handoff(activity: Activity, verified: Verified): String = verified.status
}
