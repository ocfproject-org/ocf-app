/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import android.content.Context
import android.util.AtomicFile
import java.io.File
import java.io.InputStream
import java.security.MessageDigest

/** A normalized local sound, addressed by content; a draft is not an armed cue. */
internal class BedtimeCueDraft(context: Context) {
    private val cache = context.cacheDir
    private val directory = File(context.noBackupFilesDir, "custom-bedtime-cues")

    fun file(id: String): File {
        require(isCustom(id))
        return File(directory, "$id.wav")
    }

    fun available(id: String) = isCustom(id) && file(id).isFile

    fun stage(input: InputStream, active: String?, keep: String?, checkActive: () -> Unit): String {
        val sound = BedtimeCueDecoder.prepare(input, cache, checkActive)
        checkActive()
        val digest = MessageDigest.getInstance("SHA-256").digest(sound)
        val id = "clip-" + digest.take(12).joinToString("") { "%02x".format(it.toInt() and 255) }
        check(directory.isDirectory || directory.mkdirs())
        val draft = AtomicFile(file(id))
        if (!draft.baseFile.isFile) {
            val output = draft.startWrite()
            try {
                output.write(sound)
                checkActive()
                draft.finishWrite(output)
            } catch (e: Exception) {
                draft.failWrite(output)
                throw e
            }
        }
        pruneExcept(id, active, keep)
        return id
    }

    fun open(id: String) = AtomicFile(file(id)).openRead()

    fun discard(id: String, active: String?) {
        if (id != active) AtomicFile(file(id)).delete()
    }

    private fun pruneExcept(draft: String, active: String?, keep: String?) {
        directory.listFiles()?.forEach { item ->
            val id = item.name.removeSuffix(".wav")
            if (item.name.endsWith(".wav") && isCustom(id) && id != draft && id != active && id != keep) {
                AtomicFile(item).delete()
            }
        }
    }

    companion object {
        fun isCustom(value: String?) = OcfReminderPlan.customTone(value)
    }
}
