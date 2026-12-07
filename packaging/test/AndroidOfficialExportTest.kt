package org.ocfproject.ocf.preview

import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.security.MessageDigest

fun main() {
    val workspace = Files.createTempDirectory("ocf-native-export").toFile()
    try {
        val root = File(workspace, "app").apply { mkdir() }
        val id = "asset-" + "a".repeat(64)
        val bytes = byteArrayOf(73, 68, 51, 0, 55, 12, 9)
        val sha = MessageDigest.getInstance("SHA-256").digest(bytes)
            .joinToString("") { "%02x".format(it.toInt() and 0xff) }
        val pinned = "official-offline/$id.mp3"
        val edition = "official-editions/audio-0.3.0/audio/$id.mp3"
        for (path in listOf(pinned, edition)) File(root, path).apply {
            parentFile!!.mkdirs()
            writeBytes(bytes)
        }
        val row = mapOf("id" to id, "bytes" to bytes.size, "sha256" to sha,
            "name" to "Étude calm - 0.3.0.mp3", "relative" to pinned)
        val selected = OfflineOfficialExport.prepare(root, listOf(row)).single()
        check(selected.source == File(root, pinned).canonicalFile)
        check(OfflineOfficialExport.prepare(root, listOf(row + ("relative" to edition))).single()
            .source == File(root, edition).canonicalFile)
        fun rejects(block: () -> Unit) {
            check(runCatching(block).exceptionOrNull() is IOException)
        }
        rejects { OfflineOfficialExport.prepare(root, listOf(row, row)) }
        for (bad in listOf(
            "name" to "../x.mp3", "name" to "NUL.mp3", "name" to "a\u202eb.mp3",
            "relative" to "official-editions/../audio/$id.mp3",
            "relative" to "official-editions/audio-invalid/audio/$id.mp3",
            "relative" to "other/$id.mp3", "relative" to "official-offline/asset-x.mp3",
            "sha256" to "not-a-digest", "bytes" to 1025L * 1024 * 1024,
        )) rejects { OfflineOfficialExport.prepare(root, listOf(row + bad)) }
        check(selected.encoding.mimeType == "audio/mpeg")
        val flacId = "asset-" + "b".repeat(64)
        val flac = byteArrayOf(102, 76, 97, 67, 11, 22, 33, 44)
        val flacSha = MessageDigest.getInstance("SHA-256").digest(flac)
            .joinToString("") { "%02x".format(it.toInt() and 0xff) }
        val flacEdition = "official-editions/audio-0.3.0/audio/$flacId.flac"
        val flacPinned = "official-offline/$flacId.flac"
        for (relative in listOf(flacEdition, flacPinned)) File(root, relative).apply {
            parentFile!!.mkdirs()
            writeBytes(flac)
        }
        val flacRow = mapOf("id" to flacId, "bytes" to flac.size, "sha256" to flacSha,
            "name" to "Étude calm - 0.3.0.flac", "format" to "flac", "relative" to flacEdition)
        val flacItem = OfflineOfficialExport.prepare(root, listOf(flacRow)).single()
        check(flacItem.source == File(root, flacEdition).canonicalFile)
        check(flacItem.encoding.mimeType == "audio/flac")
        check(OfflineOfficialExport.prepare(root, listOf(flacRow - "relative")).single()
            .source == File(root, flacPinned).canonicalFile)
        rejects { OfflineOfficialExport.prepare(root, listOf(flacRow - "format")) }
        rejects { OfflineOfficialExport.prepare(root, listOf(flacRow + ("format" to "mp3"))) }
        rejects { OfflineOfficialExport.prepare(root, listOf(flacRow + ("format" to "wav"))) }
        rejects { OfflineOfficialExport.prepare(root, listOf(flacRow + ("name" to "Étude.mp3"))) }
        rejects { OfflineOfficialExport.prepare(root, listOf(flacRow + ("relative" to pinned))) }
        rejects { OfflineOfficialExport.prepare(root, listOf(flacRow + ("relative" to edition))) }
        val flacCopy = ByteArrayOutputStream()
        OfflineOfficialExport.digest(flac.inputStream(), flacItem, { false }) { data, count ->
            flacCopy.write(data, 0, count)
        }
        check(flacCopy.toByteArray().contentEquals(flac))
        rejects { OfflineOfficialExport.digest(bytes.inputStream(), flacItem, { false }) }
        val outside = File(workspace, "outside.mp3").apply { writeBytes(bytes) }
        val linked = File(root, pinned)
        check(linked.delete())
        Files.createSymbolicLink(linked.toPath(), outside.toPath())
        rejects { OfflineOfficialExport.prepare(root, listOf(row)) }
        val copied = ByteArrayOutputStream()
        OfflineOfficialExport.digest(bytes.inputStream(), selected, { false }) { data, count ->
            copied.write(data, 0, count)
        }
        check(copied.toByteArray().contentEquals(bytes))
        rejects { OfflineOfficialExport.digest(bytes.inputStream(), selected, { true }) }
        rejects { OfflineOfficialExport.digest(bytes.reversedArray().inputStream(), selected, { false }) }
        rejects { OfflineOfficialExport.digest((bytes + 1.toByte()).inputStream(), selected, { false }) }
        println("PASS official export permits only managed originals; rejects unsafe paths, names and digests; MP3 and FLAC use exact MIME, extension, path and bytes")
    } finally {
        workspace.deleteRecursively()
    }
}
