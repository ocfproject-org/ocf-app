// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.Activity
import android.app.DownloadManager
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import java.security.MessageDigest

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

    fun manualSaveAvailable(context: Context): Boolean =
        Build.VERSION.SDK_INT >= 29 && available(context)

    // This exports verified data only. It does not request installation,
    // grant unknown-source permission, or launch a different installer.
    fun saveToDownloads(context: Context, stage: String, receipt: Map<*, *>, active: () -> Boolean): String {
        if (!manualSaveAvailable(context)) return "unavailable"
        if (!active()) return "cancelled"
        val file = PreviewApkArchive.verifiedFile(context, stage, receipt) ?: return "invalidPackage"
        val name = receipt["filename"] as? String ?: return "invalidPackage"
        val size = (receipt["bytes"] as? Number)?.toLong() ?: return "invalidPackage"
        val hash = receipt["sha256"] as? String ?: return "invalidPackage"
        val resolver = context.contentResolver
        var destination: Uri? = null
        var published = false
        return try {
            if (!active()) return "cancelled"
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, name)
                put(MediaStore.Downloads.MIME_TYPE, apkMimeType)
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: return "unavailable"
            destination = uri
            val buffer = ByteArray(64 * 1024)
            var written = 0L
            val output = resolver.openOutputStream(uri, "w") ?: return "unavailable"
            output.use { target ->
                file.inputStream().buffered().use { source ->
                    while (true) {
                        if (!active()) return "cancelled"
                        val count = source.read(buffer)
                        if (count < 0) break
                        written += count
                        if (written > size) return "invalidPackage"
                        target.write(buffer, 0, count)
                    }
                }
            }
            if (written != size) return "invalidPackage"
            val digest = MessageDigest.getInstance("SHA-256")
            var read = 0L
            val input = resolver.openInputStream(uri) ?: return "unavailable"
            input.use { source ->
                while (true) {
                    if (!active()) return "cancelled"
                    val count = source.read(buffer)
                    if (count < 0) break
                    read += count
                    if (read > size) return "invalidPackage"
                    digest.update(buffer, 0, count)
                }
            }
            if (read != size || lowercaseSha(digest.digest()) != hash) return "invalidPackage"
            if (!active()) return "cancelled"
            val complete = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
            if (resolver.update(uri, complete, null, null) != 1) return "unavailable"
            published = true
            "saved"
        } catch (_: Exception) {
            "unavailable"
        } finally {
            // Clean only the row created by this operation, never an existing APK.
            if (!published) destination?.let { runCatching { resolver.delete(it, null, null) } }
        }
    }

    // User presses a separate button to view Downloads. Never open the APK
    // itself with an alternate installer; Android still controls installation.
    fun openDownloads(activity: Activity): Boolean {
        if (!manualSaveAvailable(activity) || !activity.hasWindowFocus() ||
            activity.isFinishing || activity.isDestroyed) return false
        return try {
            val intent = Intent(DownloadManager.ACTION_VIEW_DOWNLOADS)
            val system = activity.packageManager.resolveActivity(intent,
                PackageManager.MATCH_DEFAULT_ONLY or PackageManager.MATCH_SYSTEM_ONLY) ?: return false
            intent.component = ComponentName(system.activityInfo.packageName, system.activityInfo.name)
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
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
