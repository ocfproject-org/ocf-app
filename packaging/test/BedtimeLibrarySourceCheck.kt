/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.file.Files
import java.security.MessageDigest

/** Real file and PCM checks, no Android device or user audio. */
fun main() {
    fun wav(frames: Int, sample: Short): ByteArray {
        val b = ByteBuffer.allocate(44 + frames * 2).order(ByteOrder.LITTLE_ENDIAN)
        b.put("RIFF".toByteArray()).putInt(36 + frames * 2)
        b.put("WAVEfmt ".toByteArray()).putInt(16).putShort(1).putShort(1)
        b.putInt(8000).putInt(16000).putShort(2).putShort(16)
        b.put("data".toByteArray()).putInt(frames * 2)
        while (b.hasRemaining()) b.putShort(sample)
        return b.array()
    }
    fun key(bytes: ByteArray) = MessageDigest.getInstance("SHA-256").digest(bytes)
        .joinToString("") { "%02x".format(it.toInt() and 255) } + ".wav"
    fun rejects(block: () -> Unit) {
        var failed = false
        try { block() } catch (_: Exception) { failed = true }
        check(failed)
    }
    val root = Files.createTempDirectory("ocf-bedtime-library-native-").toFile()
    try {
        val folder = File(root, "media").also { check(it.mkdir()) }
        val sample = wav(800, 16000)
        val id = key(sample)
        val source = File(folder, id).also { it.writeBytes(sample) }
        val sidecar = File(folder, "$id.json").also { it.writeText("synthetic fixture") }
        val selected = BedtimeLibrarySource.read(root, id, {}) { it.toString(Charsets.UTF_8) == "synthetic fixture" }
        check(selected.contentEquals(sample))
        val normalized = BedtimeCueAudio.prepare(selected.inputStream(), {})
        BedtimeCueAudio.verifyPortable(normalized)
        val pcm = ByteBuffer.wrap(normalized).order(ByteOrder.LITTLE_ENDIAN)
        check(pcm.getShort(44).toInt() == 0)
        check(pcm.getShort(44 + 400 * 2).toInt() == 8192)
        check(source.readBytes().contentEquals(sample))
        check(sidecar.readText() == "synthetic fixture")
        check(BedtimeLibrarySource.eligible("ambience", 0.05, null))
        check(BedtimeLibrarySource.eligible("completeRecording", 8.0, "excerpt"))
        for (role in listOf("signalBed", "narration", "affirmation"))
            check(!BedtimeLibrarySource.eligible(role, 1.0, null))
        check(!BedtimeLibrarySource.eligible("ambience", 1.0, "templateTake"))
        check(!BedtimeLibrarySource.eligible("ambience", 1.0, null, true))
        check(BedtimeLibrarySource.eligible("ambience", 1.0, "excerpt", true))
        check(BedtimeLibrarySource.acceptedIndex(root, {}) == null)
        val index = File(root, "personal-accepted-takes.json")
        index.writeText("synthetic accepted keys")
        check(BedtimeLibrarySource.acceptedIndex(root, {})!!.toString(Charsets.UTF_8) == "synthetic accepted keys")
        index.writeBytes(ByteArray(1024 * 1024 + 1))
        rejects { BedtimeLibrarySource.acceptedIndex(root, {}) }
        check(index.delete())

        check(!BedtimeLibrarySource.eligible("ambience", 8.0001, null))
        check(!BedtimeLibrarySource.eligible("ambience", Double.NaN, null))
        rejects { BedtimeLibrarySource.read(root, "../$id", {}) { true } }
        rejects { BedtimeLibrarySource.read(root, id, {}) { false } }
        source.writeBytes(wav(800, 2000))
        rejects { BedtimeLibrarySource.read(root, id, {}) { true } }
        source.writeBytes(sample)
        sidecar.writeBytes(ByteArray(16385))
        rejects { BedtimeLibrarySource.read(root, id, {}) { true } }
        sidecar.writeText("synthetic fixture")
        val elsewhere = File(root, "outside.wav").also { it.writeBytes(sample) }
        check(source.delete())
        Files.createSymbolicLink(source.toPath(), elsewhere.toPath())
        rejects { BedtimeLibrarySource.read(root, id, {}) { true } }
        check(elsewhere.readBytes().contentEquals(sample))
        Files.delete(source.toPath())
        val long = wav(64001, 1000)
        val longKey = key(long)
        File(folder, longKey).writeBytes(long)
        File(folder, "$longKey.json").writeText("synthetic dishonest duration")
        val raw = BedtimeLibrarySource.read(root, longKey, {}) { true }
        rejects { BedtimeCueAudio.prepare(raw.inputStream(), {}) } // native decode is authoritative.
        println("OCF_BEDTIME_LIBRARY_SOURCE_PASS")
    } finally {
        root.deleteRecursively()
    }
}
