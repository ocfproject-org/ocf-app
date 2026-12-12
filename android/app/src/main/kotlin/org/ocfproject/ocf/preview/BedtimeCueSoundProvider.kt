/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import java.io.FileNotFoundException

/** Only the active bedtime cue is shared with Android's notification player. */
class BedtimeCueSoundProvider : ContentProvider() {
    override fun onCreate(): Boolean = true
    override fun getType(uri: Uri): String? = if (uri == soundUri(requireNotNull(context))) "audio/wav" else null
    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        val context = requireNotNull(context)
        if (mode != "r" || uri != soundUri(context)) throw FileNotFoundException()
        val id = OcfReminders(context).activeCustomToneId() ?: throw FileNotFoundException()
        return ParcelFileDescriptor.open(BedtimeCueDraft(context).file(id), ParcelFileDescriptor.MODE_READ_ONLY)
    }
    override fun query(uri: Uri, projection: Array<out String>?, selection: String?, selectionArgs: Array<out String>?, sortOrder: String?): Cursor? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri = throw UnsupportedOperationException()
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int = throw UnsupportedOperationException()
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = throw UnsupportedOperationException()

    companion object {
        fun soundUri(context: Context): Uri = Uri.Builder().scheme("content")
            .authority(context.packageName + ".bedtime-cue").appendPath("active.wav").build()
    }
}
