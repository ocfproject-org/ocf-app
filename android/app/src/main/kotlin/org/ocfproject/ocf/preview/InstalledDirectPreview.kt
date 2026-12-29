// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import java.io.File
import java.security.MessageDigest

internal const val directPreviewPackage = "org.ocfproject.ocf.preview"
internal const val directPreviewSigner = "768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c"

/** Read the current process's installed package, not an APK or remote input. */
@Suppress("DEPRECATION")
internal fun installedDirectPreview(context: Context): Map<String, Any>? {
    if (!BuildConfig.OCF_DIRECT_GITHUB_PREVIEW ||
        context.packageName != directPreviewPackage) return null
    return try {
        val flags = if (Build.VERSION.SDK_INT >= 28) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val info = context.packageManager.getPackageInfo(context.packageName, flags)
        if (info.packageName != directPreviewPackage) return null
        val app = info.applicationInfo ?: return null
        val version = info.versionName ?: return null
        val build = androidPackageBuild(info)
        if (build !in 1L..2100000000L || app.minSdkVersion !in 1..Build.VERSION.SDK_INT) return null
        val abi = when (File(app.nativeLibraryDir ?: return null).name) {
            "arm", "armeabi-v7a" -> "armeabi-v7a"
            "arm64", "arm64-v8a" -> "arm64-v8a"
            "x86_64" -> "x86_64"
            else -> return null
        }
        if (abi !in Build.SUPPORTED_ABIS ||
            Process.is64Bit() != (abi != "armeabi-v7a")) return null
        val cert = androidSigner(info) ?: return null
        if (cert != directPreviewSigner) return null
        mapOf(
            "identity" to info.packageName,
            "version" to version,
            "build" to build,
            "abi" to abi,
            "minimumSdk" to app.minSdkVersion,
            "systemSdk" to Build.VERSION.SDK_INT,
            "signerSha256" to cert,
        )
    } catch (_: PackageManager.NameNotFoundException) {
        null
    } catch (_: SecurityException) {
        null
    }
}

@Suppress("DEPRECATION")
internal fun androidPackageBuild(info: PackageInfo): Long =
    if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()

@Suppress("DEPRECATION")
internal fun androidSigner(info: PackageInfo): String? {
    val signatures = if (Build.VERSION.SDK_INT >= 28) {
        info.signingInfo?.apkContentsSigners
    } else {
        info.signatures
    }
    val signature = signatures?.singleOrNull() ?: return null
    return lowercaseSha(MessageDigest.getInstance("SHA-256").digest(signature.toByteArray()))
}

internal fun lowercaseSha(bytes: ByteArray): String =
    bytes.joinToString("") { "%02x".format(it.toInt() and 255) }
