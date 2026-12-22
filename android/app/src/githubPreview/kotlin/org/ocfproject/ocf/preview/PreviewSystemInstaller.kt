// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File

class PreviewUpdateProvider : FileProvider()

/** This implementation and its provider ship only in opted-in GitHub Preview
 * release targets. The user, policy manager and Android installer retain the
 * final say; no silent sessions, alternate installer or permission writes. */
internal object PreviewSystemInstaller {
    private const val authority = "$directPreviewPackage.preview-update"
    private const val apkMimeType = "application/vnd.android.package-archive"

    internal data class Verified(val file: File?, val status: String)

    fun available(context: Context): Boolean =
        Build.VERSION.SDK_INT >= 26 &&
            context.packageName == directPreviewPackage &&
            installedDirectPreview(context) != null

    fun readiness(context: Context): String {
        if (!available(context)) return "unavailable"
        return try {
            if (context.packageManager.canRequestPackageInstalls()) "ready" else "sourceNotAllowed"
        } catch (_: SecurityException) {
            "sourceNotAllowed"
        }
    }

    // Opens only the system-owned permission screen for this installed Preview.
    // This does not grant the permission or start a download/install.
    fun openSourceSettings(activity: Activity): Boolean {
        if (!activity.hasWindowFocus() || activity.isFinishing || activity.isDestroyed ||
            readiness(activity) != "sourceNotAllowed") return false
        return try {
            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                .setData(Uri.fromParts("package", activity.packageName, null))
            val system = activity.packageManager.resolveActivity(
                intent, PackageManager.MATCH_DEFAULT_ONLY or PackageManager.MATCH_SYSTEM_ONLY,
            ) ?: return false
            intent.component = ComponentName(system.activityInfo.packageName, system.activityInfo.name)
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    fun verify(context: Context, stage: String, receipt: Map<*, *>): Verified {
        val status = readiness(context)
        if (status != "ready") return Verified(null, status)
        val file = PreviewApkArchive.verifiedFile(context, stage, receipt)
            ?: return Verified(null, "invalidPackage")
        return Verified(file, "verified")
    }

    // ACTION_INSTALL_PACKAGE continues to perform the user-confirmed OS
    // handoff with a read-only content URI. Never infer install success here.
    @Suppress("DEPRECATION")
    fun handoff(activity: Activity, verified: Verified): String {
        val file = verified.file ?: return verified.status
        if (!activity.hasWindowFocus() || activity.isFinishing || activity.isDestroyed) {
            return "unavailable"
        }
        if (!available(activity)) return "unavailable"
        return try {
            val pm = activity.packageManager
            if (!pm.canRequestPackageInstalls()) return "sourceNotAllowed"
            if (!file.isFile || file.canonicalFile != file) return "invalidPackage"
            val uri = FileProvider.getUriForFile(activity, authority, file)
            val intent = Intent(Intent.ACTION_INSTALL_PACKAGE)
                .setDataAndType(uri, apkMimeType)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            // Fail closed if only a third-party handler exists, or if Android
            // cannot identify one unambiguous system installer component.
            val system = pm.queryIntentActivities(
                intent, PackageManager.MATCH_DEFAULT_ONLY or PackageManager.MATCH_SYSTEM_ONLY,
            ).map { ComponentName(it.activityInfo.packageName, it.activityInfo.name) }
                .distinct().singleOrNull() ?: return "unavailable"
            intent.component = system
            intent.clipData = ClipData.newRawUri("Verified OCF Preview update", uri)
            activity.startActivity(intent)
            "handedOff"
        } catch (_: ActivityNotFoundException) {
            "unavailable"
        } catch (_: SecurityException) {
            "sourceNotAllowed"
        } catch (_: Exception) {
            "unavailable"
        }
    }
}
