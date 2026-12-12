/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.security.MessageDigest

/** Local, bounded transfer. This is not the archive schema validator. */
internal object BackupDocumentTransfer {
    // Matches the payload + index + fixed header limits in Dart.
    const val MaxBytes = 32L * 1024 * 1024 * 1024 + 2L * 1024 * 1024 + 12
    const val MinBytes = 13L

    class InsufficientSpace : IOException(
        "Not enough free space to prepare this backup. Free up space and try again.",
    )

    // A provider length is only a preflight hint. The measured copy size
    // must still be checked against remaining storage before extraction.
    fun checkIntakeSpace(bytes: Long?, available: Long, beforeCopy: Boolean) {
        if (bytes == null || bytes !in MinBytes..MaxBytes) return
        val needed = if (beforeCopy) bytes * 2 else bytes
        if (available < needed) throw InsufficientSpace()
    }

    // Keep headroom for metadata, bookkeeping, and a transactional copy on
    // the same app-private volume. Only selected bytes use staging space.
    private const val SelectiveReserve = 8L * 1024 * 1024

    fun streamStagingBudget(bytes: Long?, available: Long, selective: Boolean): Long? {
        if (!selective) {
            checkIntakeSpace(bytes, available, beforeCopy = false)
            return null
        }
        if (available <= SelectiveReserve) throw InsufficientSpace()
        return minOf(MaxBytes, (available - SelectiveReserve) / 2)
    }

    data class Receipt(val bytes: Long, val sha256: String)

    fun transfer(
        input: InputStream,
        output: OutputStream?,
        limit: Long,
        checkActive: () -> Unit,
    ): Receipt {
        require(limit in MinBytes..MaxBytes)
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(64 * 1024)
        var total = 0L
        while (true) {
            checkActive()
            val count = input.read(buffer)
            if (count == -1) break
            if (count <= 0) throw IOException("The document stream did not advance.")
            checkActive()
            if (count > limit - total) throw IOException("The backup exceeds the permitted size.")
            output?.write(buffer, 0, count)
            digest.update(buffer, 0, count)
            total += count
        }
        if (total < MinBytes) throw IOException("The backup is incomplete.")
        val hash = digest.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
        return Receipt(total, hash)
    }
}
