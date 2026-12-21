// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import java.io.IOException
import java.io.InputStream
import java.security.MessageDigest

internal object AndroidLocaleCanary {
    private const val preview = "org.ocfproject.ocf.preview"
    // Public distribution certificate of the independently verified Alpha.238 Preview APK.
    private const val previewSigner = "768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c"
    private const val receipt = "flutter_assets/assets/locale-canary/receipt.json"
    private const val maxBytes = 16 * 1024

    @Suppress("DEPRECATION")
    fun read(context: Context): Map<String, String>? {
        val locale = BuildConfig.OCF_PREVIEW_LOCALE_CANARY
        val expectedReceipt = BuildConfig.OCF_PREVIEW_LOCALE_RECEIPT_SHA256
        if (BuildConfig.DEBUG || context.packageName != preview || BuildConfig.APPLICATION_ID != preview ||
            locale !in setOf("es", "pt-BR", "es,pt-BR") || !expectedReceipt.matches(Regex("[a-f0-9]{64}"))) return null
        return try {
            val signers = if (Build.VERSION.SDK_INT >= 28) {
                context.packageManager.getPackageInfo(preview, PackageManager.GET_SIGNING_CERTIFICATES)
                    .signingInfo?.apkContentsSigners
            } else {
                context.packageManager.getPackageInfo(preview, PackageManager.GET_SIGNATURES).signatures
            }
            if (signers?.size != 1 || hexDigest(signers.single().toByteArray()) != previewSigner) return null
            val digest = context.assets.open(receipt).use(::boundedDigest)
            if (digest != expectedReceipt) return null
            mapOf("locale" to locale, "receiptSha256" to expectedReceipt)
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
