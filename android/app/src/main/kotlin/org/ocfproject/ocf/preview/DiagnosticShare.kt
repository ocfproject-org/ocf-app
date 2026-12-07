// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException
import java.util.UUID

class DiagnosticShareProvider : FileProvider()

/** Stage one explicitly reviewed screenshot for Android Sharesheet, never a
 * report log or the original picker file. The receiver gets read access only. */
internal object DiagnosticShare {
    private const val directory = "diagnostic-share"
    private const val imageLimit = 16 * 1024 * 1024
    private const val reportLimit = 16384
    private const val expiresAfter = 15 * 60 * 1000L
    private const val maxFiles = 8
    private val stagedName = Regex("review-[0-9a-f-]{36}[.]png")
    private val pngSignature = byteArrayOf(0x89.toByte(), 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a)

    internal data class Prepared(val chooser: Intent, val image: File?)

    private fun root(context: Context) = File(context.cacheDir.canonicalFile, directory)

    private fun authority(context: Context) = "${context.packageName}.diagnostic-share"

    private fun safeFile(file: File) =
        stagedName.matches(file.name) && file.isFile && file.canonicalFile == file

    fun clearExpired(context: Context) {
        runCatching {
            val parent = root(context)
            if (!parent.isDirectory || parent.canonicalFile != parent) return
            val now = System.currentTimeMillis()
            for (file in parent.listFiles().orEmpty()) {
                if (!safeFile(file)) continue
                val age = now - file.lastModified()
                if (age >= expiresAfter || age < 0L) remove(context, file)
            }
        }
    }

    fun remove(context: Context, file: File) {
        runCatching {
            if (!safeFile(file) || file.parentFile != root(context)) return
            val uri = FileProvider.getUriForFile(context, authority(context), file)
            runCatching { context.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
            file.delete()
        }
    }

    fun prepare(context: Context, report: String, png: ByteArray?): Prepared {
        require(report.isNotBlank() && report.length <= reportLimit)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = if (png == null) "text/plain" else "image/png"
            putExtra(Intent.EXTRA_SUBJECT, "OCF app issue")
            putExtra(Intent.EXTRA_TEXT, report)
        }
        if (png == null) return Prepared(Intent.createChooser(send, "Share reviewed OCF report"), null)
        require(
            png.size in 33..imageLimit &&
                png.indices.take(pngSignature.size).all { png[it] == pngSignature[it] }
        )
        clearExpired(context)
        val parent = root(context)
        if ((!parent.isDirectory && !parent.mkdir()) || parent.canonicalFile != parent) {
            throw IOException("Could not prepare a screenshot for sharing.")
        }
        if (parent.listFiles().orEmpty().count(::safeFile) >= maxFiles) {
            throw IOException("Too many screenshots are awaiting cleanup.")
        }
        val file = File(parent, "review-${UUID.randomUUID()}.png")
        if (!file.createNewFile()) throw IOException("Could not create the preview image.")
        try {
            file.writeBytes(png)
            val uri = FileProvider.getUriForFile(context, authority(context), file)
            send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            send.clipData = ClipData.newUri(context.contentResolver, "Reviewed screenshot", uri)
            send.putExtra(Intent.EXTRA_STREAM, uri)
            val chooser = Intent.createChooser(send, "Share reviewed OCF report").apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            return Prepared(chooser, file)
        } catch (failure: Exception) {
            remove(context, file)
            throw failure
        }
    }

    fun scheduleCleanup(context: Context, file: File) {
        val app = context.applicationContext
        Handler(Looper.getMainLooper()).postDelayed({ remove(app, file) }, expiresAfter)
    }
}
