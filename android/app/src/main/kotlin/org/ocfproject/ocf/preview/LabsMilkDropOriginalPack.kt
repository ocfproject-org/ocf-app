// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import java.io.File
import java.io.InputStream
import java.util.UUID
import java.security.MessageDigest
import java.util.Locale
import java.util.zip.ZipFile

/** Access only explicitly acquired, exact upstream archives. No assets included in the APK. */
internal object LabsMilkDropOriginalPack {
    data class Source(
        val repository: String,
        val revision: String,
        val byteCount: Long,
        val sha256: String,
        val subfolder: String,
        val entries: Int,
        val extensions: Set<String>,
        val largestEntry: Long,
    ) {
        val zipUri get() =
            "https://codeload.github.com/projectM-visualizer/$repository/zip/$revision"
        val zipPrefix get() = "$repository-$revision/$subfolder/"
    }

    val originals = Source(
        "presets-milkdrop-original", "e03b83e3338d8f1ed6cbcf908c719f249ef24288",
        1422296L, "4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d",
        "Milkdrop-Original", 552, setOf("milk"), 128L * 1024,
    )
    val textures = Source(
        "presets-milkdrop-texture-pack", "6368812f27bc747b517218fbf89d21d59afce4d9",
        3490286L, "38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a",
        "textures", 67, setOf("bmp", "dds", "jpg", "jpeg", "png", "tga", "webp"),
        4L * 1024 * 1024,
    )

    data class Pack(val directory: File, val presetNames: List<String>) {
        val textureDirectory get() = File(directory, textures.subfolder)

        /** Callers choose a catalog key, never a user-supplied filesystem path. */
        fun presetFile(name: String): File? =
            if (presetNames.binarySearch(name) >= 0) File(File(directory, originals.subfolder), name)
            else null
    }

    /** Worker thread only. Both provider streams must be user-supplied and are closed by caller. */
    fun stage(
        appPrivateDirectory: File,
        presetZip: InputStream,
        textureZip: InputStream,
    ): Pack {
        check(appPrivateDirectory.isDirectory)
        val temporary = File(appPrivateDirectory, ".milkdrop-${UUID.randomUUID()}")
        check(temporary.mkdir())
        var complete = false
        try {
            val scratchZip = File(temporary, "download.zip")
            verifyArchive(originals, presetZip, scratchZip)
            val presets = unpack(originals, scratchZip, temporary)
            verifyArchive(textures, textureZip, scratchZip)
            unpack(textures, scratchZip, temporary)
            check(scratchZip.delete()) { "Could not remove temporary archive" }
            complete = true
            return Pack(temporary, presets)
        } finally {
            if (!complete) temporary.deleteRecursively()
        }
    }

    private fun verifyArchive(source: Source, input: InputStream, destination: File) {
        val digest = MessageDigest.getInstance("SHA-256")
        val count = destination.outputStream().use { output ->
            copyBounded(input, source.byteCount) { buffer, size ->
                digest.update(buffer, 0, size)
                output.write(buffer, 0, size)
            }
        }
        check(count == source.byteCount) { "Incorrect archive size" }
        check(digest.digest().toHex() == source.sha256) { "Unrecognized upstream archive" }
    }

    private fun unpack(source: Source, archive: File, stageRoot: File): List<String> {
        val files = File(stageRoot, source.subfolder)
        check(files.mkdir())
        val names = mutableSetOf<String>()
        val exactNames = mutableListOf<String>()
        var expandedBytes = 0L
        ZipFile(archive).use { zip ->
            check(zip.size() <= source.entries + 32)
            val entries = zip.entries()
            while (entries.hasMoreElements()) {
                val entry = entries.nextElement()
                if (entry.isDirectory || !entry.name.startsWith(source.zipPrefix)) continue
                val name = entry.name.removePrefix(source.zipPrefix)
                if (name.substringAfterLast('.', "").lowercase(Locale.ROOT) !in source.extensions) continue
                check(name.length in 1..255 &&
                    name.none { it == '/' || it == '\\' || it == ':' || it.isISOControl() })
                check(names.add(name.lowercase(Locale.ROOT))) { "Duplicate pack asset" }
                check(names.size <= source.entries)
                check(entry.size in 1..source.largestEntry)
                check(expandedBytes + entry.size <= 16L * 1024 * 1024)
                val destination = File(files, name)
                check(destination.createNewFile())
                val count = zip.getInputStream(entry).use { input ->
                    destination.outputStream().use { output ->
                        copyBounded(input, entry.size) { buffer, size ->
                            output.write(buffer, 0, size)
                        }
                    }
                }
                check(count == entry.size) { "Incorrect expanded asset size" }
                expandedBytes += count
                exactNames.add(name)
            }
        }
        check(names.size == source.entries) { "Incomplete upstream pack" }
        return exactNames.sorted()
    }

    private inline fun copyBounded(
        input: InputStream,
        ceiling: Long,
        consumer: (ByteArray, Int) -> Unit,
    ): Long {
        val buffer = ByteArray(16 * 1024)
        var count = 0L
        while (true) {
            val size = input.read(buffer)
            if (size < 0) return count
            check(size > 0 && size <= ceiling - count) { "Transfer exceeds expected bytes" }
            consumer(buffer, size)
            count += size
        }
    }

    private fun ByteArray.toHex(): String =
        joinToString("") { "%02x".format(Locale.ROOT, it.toInt() and 255) }
}
