package org.ocfproject.ocf.preview

import android.content.ContentResolver
import android.net.Uri
import android.provider.DocumentsContract
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.security.MessageDigest
import java.util.Locale

/** One-use Android document tree. Never persists access or writes private inputs. */
internal object OfflineOfficialExport {
    private const val MAX_BYTES = 1024L * 1024 * 1024
    private val assetId = Regex("asset-[a-f0-9]{64}")
    private val sha256 = Regex("[a-f0-9]{64}")
    private val forbidden = Regex("[<>:\"/\\\\|?*\\x00-\\x1F\\x7F\\u202A-\\u202E\\u2066-\\u2069]")
    private val reserved = Regex("(?i)^(CON|PRN|AUX|NUL|COM[0-9¹²³]|LPT[0-9¹²³])(?:\\.|$)")
    private val columns = arrayOf(
        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
        DocumentsContract.Document.COLUMN_DISPLAY_NAME,
    )

    enum class Encoding(val extension: String, val mimeType: String) {
        MP3("mp3", "audio/mpeg"),
        FLAC("flac", "audio/flac");

        val suffix get() = ".$extension"
    }

    data class Item(val source: File, val name: String, val bytes: Long, val sha: String, val encoding: Encoding)

    fun prepare(root: File, input: Any?): List<Item> {
        val rows = input as? List<*> ?: throw IOException("Choose offline recordings.")
        if (rows.isEmpty() || rows.size > 512) throw IOException("Choose offline recordings.")
        val ids = hashSetOf<String>()
        val canonical = root.canonicalFile
        return rows.map { entry ->
            val row = entry as? Map<*, *> ?: throw IOException("Invalid offline recording.")
            val id = (row["id"] as? String)?.takeIf(assetId::matches)
                ?: throw IOException("Invalid official recording.")
            val name = row["name"] as? String ?: ""
            val bytes = (row["bytes"] as? Number)?.toLong() ?: 0L
            val sha = row["sha256"] as? String ?: ""
            val encoding = when (if (row.containsKey("format")) row["format"] else "mp3") {
                "mp3" -> Encoding.MP3
                "flac" -> Encoding.FLAC
                else -> throw IOException("Unknown recording format.")
            }
            val relative = row["relative"] as? String ?: "official-offline/$id${encoding.suffix}"
            if (!ids.add(id) || bytes !in 1..MAX_BYTES || !sha256.matches(sha) ||
                !name.endsWith(encoding.suffix) || name.startsWith('.') || name.trim() != name ||
                name.toByteArray(Charsets.UTF_8).size !in 5..200 ||
                forbidden.containsMatchIn(name) || reserved.containsMatchIn(name) ||
                !approvedPath(relative, id, encoding)) throw IOException("Invalid official recording export.")
            val file = File(canonical, relative)
            if (file.canonicalFile != file || !file.isFile || file.length() != bytes) {
                throw IOException("An offline recording is missing or changed.")
            }
            Item(file, name, bytes, sha, encoding)
        }
    }

    private val tag = Regex("audio-[0-9]+\\.[0-9]+\\.[0-9]+")
    internal fun approvedPath(path: String, id: String, encoding: Encoding): Boolean {
        if (path == "official-offline/$id${encoding.suffix}") return true
        val parts = path.split('/')
        return parts.size == 4 && parts[0] == "official-editions" &&
            (tag.matches(parts[1]) || parts[1] == "audio-0.1.0-a6-20261111") &&
            parts[2] == "audio" && parts[3] == "$id${encoding.suffix}"
    }

    fun write(resolver: ContentResolver, tree: Uri, items: List<Item>, cancelled: () -> Boolean): Map<String, Any?> {
        val result = mutableListOf<String>()
        var destination = "Selected folder"
        var issue: String? = null
        try {
            if (tree.scheme != "content" || !DocumentsContract.isTreeUri(tree)) {
                throw IOException("Select a writable folder.")
            }
            val parentId = DocumentsContract.getTreeDocumentId(tree)
            val parent = DocumentsContract.buildDocumentUriUsingTree(tree, parentId)
            destination = resolver.query(parent, columns, null, null, null)?.use { rows ->
                if (rows.moveToFirst()) rows.getString(1) else null
            } ?: destination
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId)
            val names = hashSetOf<String>()
            val documentIds = hashSetOf(parentId)
            resolver.query(children, columns, null, null, null)?.use { rows ->
                while (rows.moveToNext()) {
                    if (cancelled()) throw IOException("The copy was cancelled.")
                    documentIds.add(rows.getString(0))
                    rows.getString(1)?.let { names.add(it.lowercase(Locale.ROOT)) }
                }
            } ?: throw IOException("The selected folder could not be read.")
            for (item in items) {
                if (cancelled()) throw IOException("The copy was cancelled.")
                var owned: Uri? = null
                try {
                    val stem = item.name.removeSuffix(item.encoding.suffix)
                    val name = (1..10_000).firstNotNullOfOrNull { index ->
                        val candidate = if (index == 1) item.name else "$stem ($index)${item.encoding.suffix}"
                        candidate.takeIf { names.add(it.lowercase(Locale.ROOT)) }
                    } ?: throw IOException("No available export name.")
                    val created = DocumentsContract.createDocument(resolver, parent, item.encoding.mimeType, name)
                        ?: throw IOException("Could not create a new recording.")
                    val documentId = DocumentsContract.getDocumentId(created)
                    // Never write or delete a document the provider identified as existing.
                    if (!documentIds.add(documentId)) throw IOException("The folder did not create a new file.")
                    owned = created
                    item.source.inputStream().buffered().use { source ->
                        val sink = resolver.openOutputStream(created, "wt")
                            ?: throw IOException("The selected folder is not writable.")
                        sink.buffered().use { output -> digest(source, item, cancelled) { data, count ->
                            output.write(data, 0, count)
                        } }
                    }
                    val readback = resolver.openInputStream(created)
                        ?: throw IOException("The destination did not allow verification.")
                    readback.buffered().use { digest(it, item, cancelled) }
                    val actualName = resolver.query(created, columns, null, null, null)?.use { rows ->
                        if (rows.moveToFirst()) rows.getString(1) else null
                    } ?: throw IOException("The new file's name could not be read.")
                    if (!actualName.endsWith(item.encoding.suffix, ignoreCase = true)) {
                        throw IOException("The selected provider changed the file format extension.")
                    }
                    names.add(actualName.lowercase(Locale.ROOT))
                    result.add(actualName)
                } catch (failure: Exception) {
                    val cleaned = owned?.let {
                        runCatching { DocumentsContract.deleteDocument(resolver, it) }.getOrDefault(false)
                    } ?: true
                    if (!cleaned) issue = "The copy stopped. An incomplete recording may remain in the selected folder."
                    break
                }
            }
        } catch (_: Exception) {
            // Retain any earlier successful copies and report only a safe message.
        }
        if (result.size < items.size && issue == null) {
            issue = "The copy stopped. Check the offline recording, folder access, and available space."
        }
        return mapOf("destination" to destination, "filenames" to result, "issue" to issue)
    }

    internal fun digest(input: InputStream, item: Item, cancelled: () -> Boolean,
                       written: (ByteArray, Int) -> Unit = { _, _ -> }) {
        val sha = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(128 * 1024)
        var count = 0L
        while (true) {
            if (cancelled()) throw IOException("The copy was cancelled.")
            val read = input.read(buffer)
            if (read < 0) break
            count += read
            if (count > item.bytes) throw IOException("The recording size changed.")
            sha.update(buffer, 0, read)
            written(buffer, read)
        }
        val hash = sha.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
        if (count != item.bytes || hash != item.sha) throw IOException("The recording did not pass verification.")
    }
}
