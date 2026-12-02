package org.ocfproject.ocf.preview

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    private val executor = Executors.newSingleThreadExecutor()
    private val destroyed = AtomicBoolean(false)
    private var selection: MethodChannel.Result? = null
    private val audioRequest = 1001
    private val microphoneRequest = 1002
    private val sessionRequest = 1003
    private val exportRequest = 1004
    private val artworkRequest = 1005
    private val exportFolderRequest = 1006
    private val exportPreferences by lazy { getSharedPreferences("ocf-export-location", MODE_PRIVATE) }
    private val exportFolderKey = "tree"
    private val exportFolderLabel = "label"
    private var exportSource: File? = null
    private var microphone: MethodChannel.Result? = null
    private val maxBytes = 4L * 1024 * 1024 * 1024
    private val allowed = setOf("wav", "flac", "mp3")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.ocfproject.ocf.preview/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "appData" -> result.success(filesDir.absolutePath)
                    "preparePlayback" -> OcfPlaybackService.prepare(this) { granted -> result.success(granted) }
                    "requestMicrophone" -> {
                        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                            result.success(true)
                        } else if (microphone != null) {
                            result.error("busy", "A microphone request is already open.", null)
                        } else {
                            microphone = result
                            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), microphoneRequest)
                        }
                    }
                    "pickAudio", "pickSession", "pickArtwork" -> {
                        val session = call.method == "pickSession"
                        val artwork = call.method == "pickArtwork"
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = if (session) "*/*" else if (artwork) "image/*" else "audio/*"
                            if (artwork) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/png", "image/jpeg"))
                            if (session) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/zip", "application/json"))
                        }
                        choose(intent, if (session) sessionRequest else if (artwork) artworkRequest else audioRequest, result)
                    }
                    "getExportFolder" -> {
                        val saved = exportPreferences.getString(exportFolderKey, null)
                        result.success(mapOf(
                            "label" to exportPreferences.getString(exportFolderLabel, null),
                            "unavailable" to (saved != null && retainedExportFolder() == null),
                        ))
                    }
                    "resetExportFolder" -> {
                        val previous = exportPreferences.getString(exportFolderKey, null)
                        if (exportPreferences.edit().remove(exportFolderKey).remove(exportFolderLabel).commit()) {
                            releaseExportFolder(previous)
                            result.success(null)
                        } else {
                            result.error("storage", "The export folder could not be reset.", null)
                        }
                    }
                    "chooseExportFolder" -> {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                            if (Build.VERSION.SDK_INT >= 26) {
                                retainedExportFolder()?.let { putExtra(DocumentsContract.EXTRA_INITIAL_URI, it) }
                            }
                        }
                        choose(intent, exportFolderRequest, result)
                    }
                    "saveSession" -> {
                        if (selection != null) {
                            result.error("busy", "A document picker is already open.", null)
                        } else {
                            try {
                                val raw = call.argument<String>("path") ?: throw IOException("Missing export path.")
                                val input = File(raw).canonicalFile
                                val own = File(filesDir, "pack-exports").canonicalPath + File.separator
                                val extension = input.extension.lowercase()
                                if (!input.path.startsWith(own) || !input.isFile || extension !in setOf("json", "zip")) {
                                    throw IOException("The export is not in app storage.")
                                }
                                exportSource = input
                                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = if (extension == "zip") "application/zip" else "application/json"
                                    putExtra(Intent.EXTRA_TITLE, input.name)
                                    if (Build.VERSION.SDK_INT >= 26) {
                                        retainedExportFolder()?.let { putExtra(DocumentsContract.EXTRA_INITIAL_URI, it) }
                                    }
                                }
                                choose(intent, exportRequest, result)
                            } catch (e: IOException) {
                                exportSource = null
                                result.error("export_invalid", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun retainedExportFolder(): Uri? {
        val raw = exportPreferences.getString(exportFolderKey, null) ?: return null
        val uri = Uri.parse(raw)
        return uri.takeIf { it.scheme == "content" &&
            DocumentsContract.isTreeUri(it) &&
            contentResolver.persistedUriPermissions.any { grant -> grant.uri == it && grant.isReadPermission } }
    }

    private fun releaseExportFolder(raw: String?) {
        if (raw != null) runCatching {
            contentResolver.releasePersistableUriPermission(Uri.parse(raw), Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }

    private fun choose(intent: Intent, request: Int, result: MethodChannel.Result) {
        if (selection != null) {
            result.error("busy", "A document picker is already open.", null)
            return
        }
        selection = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, request)
        } catch (e: Exception) {
            selection = null
            exportSource = null
            result.error("no_picker", "The Android document picker could not open.", null)
        }
    }

    @Deprecated("FlutterActivity forwards system document picker results here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode !in setOf(audioRequest, sessionRequest, exportRequest, artworkRequest, exportFolderRequest)) return
        val result = selection ?: return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            selection = null
            exportSource = null
            result.success(null)
            return
        }
        if (requestCode == exportFolderRequest) {
            executor.execute {
                val raw = uri.toString()
                val previous = exportPreferences.getString(exportFolderKey, null)
                try {
                    if (uri.scheme != "content" || !DocumentsContract.isTreeUri(uri) ||
                        ((data?.flags ?: 0) and Intent.FLAG_GRANT_READ_URI_PERMISSION) == 0) {
                        throw IOException("The folder picker did not grant access.")
                    }
                    val document = DocumentsContract.buildDocumentUriUsingTree(
                        uri, DocumentsContract.getTreeDocumentId(uri))
                    val label = contentResolver.query(document, arrayOf(OpenableColumns.DISPLAY_NAME),
                        null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
                        ?.takeIf { it.isNotBlank() }?.take(200)
                        ?: throw IOException("The selected folder is unavailable.")
                    contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    if (!exportPreferences.edit().putString(exportFolderKey, raw)
                            .putString(exportFolderLabel, label).commit()) {
                        if (previous != raw) releaseExportFolder(raw)
                        throw IOException("Could not remember the selected folder.")
                    }
                    if (previous != raw) releaseExportFolder(previous)
                    runOnUiThread { if (!destroyed.get()) { selection = null; result.success(true) } }
                } catch (_: Exception) {
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.error("folder_unavailable", "The selected folder could not be remembered. Save As is still available.", null)
                        }
                    }
                }
            }
            return
        }
        if (requestCode == exportRequest) {
            val source = exportSource
            exportSource = null
            if (source == null) {
                selection = null
                result.error("export_invalid", "Missing staged export.", null)
                return
            }
            executor.execute {
                try {
                    val output = contentResolver.openOutputStream(uri, "w")
                        ?: throw IOException("The selected destination could not be opened.")
                    source.inputStream().use { input ->
                        output.use { target ->
                            val bytes = ByteArray(64 * 1024)
                            while (true) {
                                if (destroyed.get()) throw IOException("Export was cancelled.")
                                val count = input.read(bytes)
                                if (count < 0) break
                                target.write(bytes, 0, count)
                            }
                            target.flush()
                        }
                    }
                    runOnUiThread { if (!destroyed.get()) { selection = null; result.success(true) } }
                } catch (e: Exception) {
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.error("export_failed", "The copy did not finish. The destination may contain an incomplete file.", null)
                        }
                    }
                }
            }
            return
        }
        val importingSession = requestCode == sessionRequest
        val importingArtwork = requestCode == artworkRequest
        executor.execute {
            var staged: File? = null
            try {
                val name = displayName(uri, importingSession, importingArtwork)
                val extension = name.substringAfterLast('.', "").lowercase()
                if (importingSession && extension !in setOf("zip", "json")) throw IOException("Choose a session JSON or ZIP.")
                if (importingArtwork && extension !in setOf("png", "jpg", "jpeg")) throw IOException("Choose a PNG or JPEG image.")
                if (!importingSession && !importingArtwork && extension !in allowed) throw IOException("Choose a WAV, FLAC, or MP3 file.")
                val limit = if (importingArtwork) 8L * 1024 * 1024 else if (extension == "json") 131072L else if (importingSession) 2L * 1024 * 1024 * 1024 else maxBytes
                val base = File(filesDir, "intake")
                if (!base.isDirectory && !base.mkdirs()) throw IOException("Could not prepare audio storage.")
                val temp = File.createTempFile("ocf-", ".$extension", base)
                staged = temp
                val input = contentResolver.openInputStream(uri)
                    ?: throw IOException("The selected file could not be opened.")
                input.use { source ->
                    temp.outputStream().buffered().use { target ->
                        val bytes = ByteArray(64 * 1024)
                        var total = 0L
                        while (true) {
                            if (destroyed.get()) throw IOException("File selection was cancelled.")
                            val read = source.read(bytes)
                            if (read < 0) break
                            total += read
                            if (total > limit) throw IOException("The selected file exceeds the supported size.")
                            target.write(bytes, 0, read)
                        }
                        if (total == 0L) throw IOException("The selected file is empty.")
                    }
                }
                runOnUiThread {
                    if (destroyed.get()) temp.delete() else {
                        selection = null
                        result.success(mapOf("path" to temp.absolutePath, "name" to name))
                    }
                }
            } catch (e: Exception) {
                staged?.delete()
                runOnUiThread {
                    if (!destroyed.get()) {
                        selection = null
                        result.error("file_import", e.message ?: "File import failed.", null)
                    }
                }
            }
        }
    }

    private fun displayName(uri: Uri, session: Boolean, artwork: Boolean): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0)?.let { name -> return name }
        }
        if (artwork) {
            return when (contentResolver.getType(uri)) {
                "image/png" -> "cover.png"
                "image/jpeg" -> "cover.jpg"
                else -> throw IOException("Choose a PNG or JPEG image.")
            }
        }
        if (session) {
            return when (contentResolver.getType(uri)) {
                "application/zip" -> "session.zip"
                "application/json" -> "session.json"
                else -> throw IOException("Could not identify the session file.")
            }
        }
        val extension = when (contentResolver.getType(uri)) {
            "audio/wav", "audio/x-wav", "audio/wave" -> "wav"
            "audio/flac", "audio/x-flac" -> "flac"
            "audio/mpeg", "audio/mp3" -> "mp3"
            else -> throw IOException("Could not identify this file. Choose WAV, FLAC, or MP3.")
        }
        return "Imported audio.$extension"
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, results: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, results)
        if (requestCode == microphoneRequest) {
            microphone?.success(results.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            microphone = null
        }
    }

    override fun onDestroy() {
        destroyed.set(true)
        selection?.error("activity_closed", "The audio picker was closed.", null)
        selection = null
        microphone?.success(false)
        microphone = null
        executor.shutdownNow()
        super.onDestroy()
    }
}
