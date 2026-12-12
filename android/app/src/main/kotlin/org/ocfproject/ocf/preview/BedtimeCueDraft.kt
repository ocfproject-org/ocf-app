/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import android.content.Context
import android.util.AtomicFile
import java.io.File
import java.io.InputStream

/** An explicitly chosen preview sound, not a valid source for a scheduled cue. */
internal class BedtimeCueDraft(context: Context) {
    private val path = File(context.noBackupFilesDir, "custom-bedtime-preview.wav")
    private val draft = AtomicFile(path)

    @Synchronized
    fun stage(input: InputStream, checkActive: () -> Unit) {
        val sound = BedtimeCueAudio.prepare(input, checkActive)
        checkActive()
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

    @Synchronized
    fun open() = draft.openRead()

    @Synchronized
    fun discard() = draft.delete()
}
