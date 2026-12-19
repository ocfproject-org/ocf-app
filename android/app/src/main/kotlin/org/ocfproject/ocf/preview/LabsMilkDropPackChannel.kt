// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.net.URL
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import javax.net.ssl.HttpsURLConnection

/** Only a deliberate Labs action fetches the exact upstream Original pack. */
internal class LabsMilkDropPackChannel(context: Context, messenger: BinaryMessenger) {
    private val store = getStore(context.noBackupFilesDir)
    private val history = context.getSharedPreferences("labs-milkdrop-local", Context.MODE_PRIVATE)
    private val rotationIntervals = setOf(0, 30, 60, 120)
    private val channel = MethodChannel(messenger, "org.ocfproject.ocf.labs/milkdrop")
    private val motionChoice = MethodChannel(messenger, "org.ocfproject.ocf.labs/original-motion")
    // Changing the disclosure materially can intentionally require a new choice.
    private val motionChoiceKey = "originalMotionAcknowledgedV1"

    data class Preset(val file: File, val textures: File)

    init {
        motionChoice.setMethodCallHandler { call, result ->
            when (call.method) {
                "accepted" -> result.success(history.all[motionChoiceKey] == true)
                "accept" -> {
                    history.edit().putBoolean(motionChoiceKey, true).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(store.status())
                "lastOriginal" -> result.success(history.getString("lastOriginal", null))
                "originalRotation" -> result.success(
                    (history.all["originalRotationSeconds"] as? Int)
                        ?.takeIf { it in rotationIntervals },
                )
                "rememberOriginalRotation" -> {
                    val seconds = call.argument<Int>("seconds")
                    if (seconds != null && seconds in rotationIntervals) {
                        history.edit().putInt("originalRotationSeconds", seconds).apply()
                    }
                    result.success(null)
                }
                "rememberOriginal" -> {
                    val name = call.argument<String>("name")
                    if (name != null && name.length <= 512 && store.preset(name) != null) {
                        history.edit().putString("lastOriginal", name).apply()
                    }
                    result.success(null)
                }
                "downloadOriginal" -> {
                    result.success(store.download())
                }
                else -> result.notImplemented()
            }
        }
    }

    /** A Flutter selection is a verified catalog name, never a path. */
    fun preset(name: String): Preset? = store.preset(name)

    fun close() {
        motionChoice.setMethodCallHandler(null)
        channel.setMethodCallHandler(null)
    }

    // An activity change or leaving the gallery does not cancel a small,
    // explicitly started download. Everything stays inside app-private storage.
    private class Store(private val root: File) {
        private val worker = Executors.newSingleThreadExecutor()
        private val pack = LabsMilkDropOriginalPack
        private val total = pack.originals.byteCount + pack.textures.byteCount
        private val installed = File(root, ".milkdrop-active-v1")
        @Volatile private var snapshot = Snapshot("working")

        private data class Snapshot(
            val state: String,
            val bytes: Long = 0,
            val pack: LabsMilkDropOriginalPack.Pack? = null,
        )

        init {
            worker.execute {
                try {
                    if (root.isDirectory) {
                        root.listFiles()?.filter { it != installed && it.name.startsWith(".milkdrop-") }
                            ?.forEach { it.deleteRecursively() }
                    }
                    val existing = reopen()
                    snapshot = if (existing == null) Snapshot("missing")
                        else Snapshot("ready", total, existing)
                } catch (_: Exception) {
                    snapshot = Snapshot("error")
                }
            }
        }

        private fun reopen(): LabsMilkDropOriginalPack.Pack? {
            if (!installed.isDirectory) return null
            val names = inspect(installed, pack.originals) ?: return null
            inspect(installed, pack.textures) ?: return null
            return LabsMilkDropOriginalPack.Pack(installed, names)
        }

        private fun inspect(directory: File, source: LabsMilkDropOriginalPack.Source): List<String>? {
            val folder = File(directory, source.subfolder)
            val items = folder.listFiles() ?: return null
            // A real Android data directory can have an OS-managed alias.
            // Resolve the expected parent first, but reject redirected children.
            val expectedFolder = File(directory.canonicalFile, source.subfolder)
            if (folder.canonicalFile != expectedFolder || items.size != source.entries) return null
            if (items.any { file ->
                !file.isFile || file.canonicalFile != File(expectedFolder, file.name) ||
                    file.length() !in 1..source.largestEntry ||
                    file.name.substringAfterLast('.', "").lowercase(Locale.ROOT) !in source.extensions
            }) return null
            val names = items.map { it.name }
            if (names.map { it.lowercase(Locale.ROOT) }.toSet().size != names.size) return null
            return names.sorted()
        }

        fun status(): Map<String, Any> {
            val current = snapshot
            return mapOf(
                "state" to current.state,
                "names" to (current.pack?.presetNames ?: emptyList<String>()),
                "completedBytes" to current.bytes,
                "totalBytes" to total,
            )
        }

        fun preset(name: String): Preset? {
            val current = snapshot.pack ?: return null
            val file = current.presetFile(name) ?: return null
            if (!file.isFile) return null
            return Preset(file, current.textureDirectory)
        }

        @Synchronized fun download(): Boolean {
            if (snapshot.state == "working" || snapshot.state == "ready") return false
            snapshot = Snapshot("working")
            worker.execute {
                var staged: File? = null
                try {
                    check(root.isDirectory || root.mkdirs())
                    val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(90)
                    val verified = ArchiveStream(pack.originals, deadline, 0, ::progress).use { preset ->
                        ArchiveStream(pack.textures, deadline, pack.originals.byteCount, ::progress).use { texture ->
                            pack.stage(root, preset, texture)
                        }
                    }
                    staged = verified.directory
                    // Only this app-private copy can be obsolete. Keep user
                    // recordings, settings, and all other downloads untouched.
                    if (installed.exists()) check(installed.deleteRecursively())
                    check(staged.renameTo(installed))
                    snapshot = Snapshot("ready", total, verified.copy(directory = installed))
                } catch (_: Exception) {
                    snapshot = Snapshot("error")
                } finally {
                    staged?.takeIf { it.exists() }?.deleteRecursively()
                }
            }
            return true
        }

        private fun progress(bytes: Long) {
            snapshot = Snapshot("working", bytes.coerceIn(0, total))
        }
    }

    /** Lazy, bounded-duration HTTPS stream; no redirect or arbitrary host. */
    private class ArchiveStream(
        private val source: LabsMilkDropOriginalPack.Source,
        private val deadline: Long,
        private val previousBytes: Long,
        private val progress: (Long) -> Unit,
    ) : InputStream() {
        private var connection: HttpsURLConnection? = null
        private var stream: InputStream? = null
        private var bytes = 0L

        private fun input(): InputStream {
            stream?.let { return it }
            val request = URL(source.zipUri).openConnection() as HttpsURLConnection
            connection = request
            request.instanceFollowRedirects = false
            request.connectTimeout = 12_000
            request.readTimeout = 8_000
            request.setRequestProperty("Accept-Encoding", "identity")
            check(request.responseCode == 200)
            val contentLength = request.getHeaderField("Content-Length")?.toLongOrNull()
            check(contentLength == null || contentLength == source.byteCount)
            val encoding = request.contentEncoding
            check(encoding == null || encoding.equals("identity", ignoreCase = true))
            return request.inputStream.also { stream = it }
        }

        override fun read(target: ByteArray, offset: Int, length: Int): Int {
            check(System.nanoTime() - deadline < 0)
            return input().read(target, offset, length).also {
                if (it > 0) {
                    bytes += it
                    progress(previousBytes + bytes)
                }
            }
        }

        override fun read(): Int {
            val one = ByteArray(1)
            return if (read(one, 0, 1) < 0) -1 else one[0].toInt() and 255
        }

        override fun close() {
            try { stream?.close() } finally { connection?.disconnect() }
        }
    }

    companion object {
        private var store: Store? = null

        @Synchronized private fun getStore(noBackup: File): Store =
            store ?: Store(File(noBackup, "labs-milkdrop")).also { store = it }
    }
}
