/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import java.io.File
import java.security.MessageDigest

/** Resolve only the exact standalone Library content identity, never a Flutter-supplied path. */
internal object BedtimeLibrarySource {
    private val keyPattern = Regex("[a-f0-9]{64}\\.(wav|mp3|flac)")
    private const val MAX_METADATA = 16384

    fun eligible(role: String, seconds: Double, origin: String?): Boolean =
        role in setOf("ambience", "completeRecording") &&
            seconds.isFinite() && seconds in 0.05..8.0 &&
            (origin == null || origin == "excerpt")

    fun read(
        appData: File,
        key: String,
        checkActive: () -> Unit,
        metadataEligible: (ByteArray) -> Boolean,
    ): ByteArray {
        require(keyPattern.matches(key))
        val folder = File(appData.canonicalFile, "media")
        require(folder.isDirectory && folder.canonicalFile == folder)
        fun owned(name: String): File {
            val file = File(folder, name)
            require(file.isFile && file.canonicalFile == file)
            return file
        }
        val metadata = owned("$key.json")
        require(metadata.length() in 1..MAX_METADATA.toLong())
        val description = metadata.inputStream().use { BedtimeCueAudio.readBounded(it, checkActive) }
        require(description.size in 1..MAX_METADATA && metadataEligible(description))
        val source = owned(key)
        val bytes = source.inputStream().use { BedtimeCueAudio.readBounded(it, checkActive) }
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
            .joinToString("") { "%02x".format(it.toInt() and 255) }
        require(digest == key.substringBefore('.'))
        checkActive()
        return bytes
    }
}
