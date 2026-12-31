// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import java.io.IOException
import java.io.InputStream
import java.security.MessageDigest

/** Actual installed ordinary package identity, not a Dart launch flag. */
internal object AndroidRegularLocaleAdmission {
    private const val preview = "org.ocfproject.ocf.preview"
    private const val play = "org.ocfproject.ocf"
    private const val previewSigner =
        "768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c"
    private const val receipt = "flutter_assets/assets/locale-package/receipt.json"
    private const val maxBytes = 16 * 1024

    @JvmStatic
    fun isAdmitted(context: Context): Boolean = read(context) != null

    @Suppress("DEPRECATION")
    fun read(context: Context): Map<String, String>? {
        val channel = BuildConfig.OCF_REGULAR_LOCALE_CHANNEL
        val expectedReceipt = BuildConfig.OCF_REGULAR_LOCALE_RECEIPT_SHA256
        val source = BuildConfig.OCF_REGULAR_LOCALE_APP_REVISION
        val identity = when (channel) {
            "github-preview" -> preview
            "play", "fdroid" -> play
            else -> return null
        }
        if (BuildConfig.DEBUG || BuildConfig.OCF_PRIVATE_LABS ||
            BuildConfig.APPLICATION_ID != identity || context.packageName != identity ||
            (channel == "github-preview") != BuildConfig.OCF_DIRECT_GITHUB_PREVIEW ||
            (channel == "fdroid") != BuildConfig.OCF_FDROID_GUIDED_QUALIFICATION ||
            !expectedReceipt.matches(Regex("[a-f0-9]{64}")) ||
            !source.matches(Regex("[a-f0-9]{40}"))) return null
        return try {
            val info = context.packageManager.getPackageInfo(identity, 0)
            // The private Preview proof already requires the real distribution
            // certificate. Play's signer is verified by the separate delivery
            // gate; never reuse the Preview or upload certificate for Play.
            if (channel == "github-preview" || channel == "fdroid") {
                // F-Droid shares the store app ID, not the Play signer or
                // the Preview identity. The draft pin is only checked on the
                // separate held qualification route; it grants no delivery.
                val expectedSigner = if (channel == "fdroid") BuildConfig.OCF_FDROID_EXPECTED_SIGNER_SHA256 else previewSigner
                if (!expectedSigner.matches(Regex("[a-f0-9]{64}"))) return null
                val signers = if (Build.VERSION.SDK_INT >= 28) {
                    context.packageManager.getPackageInfo(identity, PackageManager.GET_SIGNING_CERTIFICATES)
                        .signingInfo?.apkContentsSigners
                } else {
                    context.packageManager.getPackageInfo(identity, PackageManager.GET_SIGNATURES).signatures
                }
                if (signers?.size != 1 || hexDigest(signers.single().toByteArray()) != expectedSigner) return null
            }
            if (context.assets.open(receipt).use(::boundedDigest) != expectedReceipt) return null
            val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
            mapOf(
                "channel" to channel,
                "package" to identity,
                "appRevision" to source,
                "versionName" to (info.versionName ?: return null),
                "versionCode" to code.toString(),
                "receiptSha256" to expectedReceipt,
            )
        } catch (_: IOException) {
            null
        } catch (_: PackageManager.NameNotFoundException) {
            null
        } catch (_: SecurityException) {
            null
        }
    }

    private fun boundedDigest(input: InputStream): String? {
        val buffer = ByteArray(maxBytes + 1)
        var size = 0
        while (size < buffer.size) {
            val read = input.read(buffer, size, buffer.size - size)
            if (read < 0) break
            if (read == 0) return null
            size += read
        }
        return if (size in 1..maxBytes) hexDigest(buffer.copyOf(size)) else null
    }

    private fun hexDigest(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
}
