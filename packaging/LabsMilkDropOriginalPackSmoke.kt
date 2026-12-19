// SPDX-License-Identifier: Apache-2.0
// Standalone JVM acceptance runner. Pass untouched pinned upstream ZIPs.
package org.ocfproject.ocf.preview

import java.io.ByteArrayInputStream
import java.io.File

fun main(args: Array<String>) {
    check(args.size == 3)
    val presets = File(args[0])
    val textures = File(args[1])
    val root = File(args[2])
    check(root.mkdir()) { "Must use a fresh staging parent" }
    fun reject(presetBytes: ByteArray, textureBytes: ByteArray) {
        check(runCatching {
            LabsMilkDropOriginalPack.stage(
                root, ByteArrayInputStream(presetBytes), ByteArrayInputStream(textureBytes)
            )
        }.isFailure)
        check(root.listFiles()!!.isEmpty()) { "Rejected archive left a partial pack" }
    }
    val actual = presets.readBytes()
    val modified = actual.copyOf()
    modified[10] = (modified[10].toInt() xor 1).toByte()
    reject(modified, byteArrayOf())
    reject(actual + byteArrayOf(0), byteArrayOf())
    reject(actual, byteArrayOf(0))
    reject(textures.readBytes(), actual)
    val pack = presets.inputStream().use { p ->
        textures.inputStream().use { t -> LabsMilkDropOriginalPack.stage(root, p, t) }
    }
    check(pack.presetNames.size == 552)
    check(pack.presetNames.all { pack.presetFile(it)?.isFile == true })
    check(pack.presetFile("../escape.milk") == null)
    check(pack.textureDirectory.listFiles()!!.size == 67)
    check(!File(pack.directory, "download.zip").exists())
    println("552 original presets and 67 texture files verified; four failures left no partial files")
    println(pack.directory.absolutePath)
}
