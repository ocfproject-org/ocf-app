// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.security.KeyStore
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Private access/index storage primitive. Not activated or exposed by a channel.
 * Callers must also exclude this directory from custom exports/diagnostics and
 * close the provider before removing a bookmark. IDs contain no provider data.
 * All contents (including labels and cached names) are encrypted together.
 */
internal class SourcePrivateStore(context: Context) {
    private val directory = File(context.noBackupFilesDir, "audio-source-private")
    private val alias = "ocf.private.audio-sources.v1"
    private val maximumRecordBytes = 4 * 1024 * 1024

    private fun record(id: String): AtomicFile {
        require(Regex("[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}").matches(id)) {
            "Invalid private record identifier"
        }
        check(directory.isDirectory || directory.mkdirs()) { "Private storage unavailable" }
        return AtomicFile(File(directory, id))
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(alias, null)
        if (existing != null) return existing as SecretKey
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build())
        }.generateKey()
    }

    fun newId(): String = UUID.randomUUID().toString()

    @Synchronized
    fun write(id: String, payload: ByteArray) {
        require(payload.size <= maximumRecordBytes) { "Private record too large" }
        val file = record(id)
        try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, key())
            cipher.updateAAD(id.toByteArray(Charsets.UTF_8))
            val encrypted = cipher.doFinal(payload)
            val iv = cipher.iv
            check(iv.size == 12)
            val encoded = ByteBuffer.allocate(1 + iv.size + encrypted.size)
                .put(1.toByte()).put(iv).put(encrypted).array()
            val stream = file.startWrite()
            try {
                stream.write(encoded)
                file.finishWrite(stream)
            } catch (_: Exception) {
                file.failWrite(stream)
                throw IllegalStateException("Private storage unavailable")
            }
        } catch (_: Exception) {
            // Never attach platform exception causes or record contents.
            throw IllegalStateException("Private storage unavailable")
        }
    }

    @Synchronized
    fun read(id: String): ByteArray? {
        val file = record(id)
        try {
            val encoded = try {
                file.openRead().use { stream ->
                    val output = ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = stream.read(buffer)
                        if (count < 0) break
                        check(output.size() + count <= maximumRecordBytes + 29)
                        output.write(buffer, 0, count)
                    }
                    output.toByteArray()
                }
            } catch (_: java.io.FileNotFoundException) {
                return null
            }
            check(encoded.size >= 29 && encoded[0] == 1.toByte())
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, key(),
                GCMParameterSpec(128, encoded.copyOfRange(1, 13)))
            cipher.updateAAD(id.toByteArray(Charsets.UTF_8))
            return cipher.doFinal(encoded, 13, encoded.size - 13)
        } catch (_: Exception) {
            throw IllegalStateException("Private storage unavailable")
        }
    }

    @Synchronized
    fun remove(id: String) {
        val file = record(id)
        file.delete()
        check(!file.baseFile.exists()) { "Private storage unavailable" }
    }
}
