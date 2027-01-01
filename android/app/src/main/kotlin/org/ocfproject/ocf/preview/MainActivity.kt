package org.ocfproject.ocf.preview

import android.Manifest
import android.app.Activity
import android.app.UiModeManager
import android.content.res.Configuration
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.StatFs
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.util.UUID
import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

class MainActivity : FlutterActivity() {
    private val screenAwake = ScreenAwakeClaims { enabled ->
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (enabled) window.addFlags(flag) else window.clearFlags(flag)
    }
    private var guidedScreenAwakeChannel: MethodChannel? = null
    private var privateSourceChannel: AutoCloseable? = null
    private var labsRenderer: LabsProjectMRenderer? = null
    private var labsMilkDrop: LabsMilkDropPackChannel? = null
    private var labsSystemBars: LabsSystemBars? = null
    private val executor = Executors.newSingleThreadExecutor()
    private val destroyed = AtomicBoolean(false)
    private val previewInstallerStage = AtomicReference<String?>()
    private var selection: MethodChannel.Result? = null
    private val audioRequest = 1001
    private val microphoneRequest = 1002
    private val sessionRequest = 1003
    private val exportRequest = 1004
    private val artworkRequest = 1005
    private val exportFolderRequest = 1006
    private val officialAudioExportRequest = 1012
    private val diagnosticsScreenshotRequest = 1013
    private val webBackupRequest = 1007
    // Keep in sync with WebBackup.maxBytes and the website exporter.
    private val webBackupMaxBytes = (2048 + 128 + 16) * 1024
    private val nativeBackupImportRequest = 1008
    private val nativeBackupExportRequest = 1009
    private val nativeBackupStreamRequest = 1011
    private val selectiveBackupStreamRequest = 1014
    private data class BackupStream(
        val id: String, val uri: Uri, val input: InputStream, val reopened: Boolean = false,
        var reachedEnd: Boolean = false,
    )
    private val backupStream = AtomicReference<BackupStream?>()
    private val reminderPermissionRequest = 1010
    private val reminderScheduler by lazy { OcfReminders(this) }
    private var reminderPermission: MethodChannel.Result? = null
    private var reminderChannel: MethodChannel? = null
    private var pendingReminderAction: String? = null
    private var selectedRequest: Int? = null
    private data class BackupDestination(val id: String, val uri: Uri)
    private val backupDestination = AtomicReference<BackupDestination?>(null)
    private data class BackupSource(val file: File, val expected: BackupDocumentTransfer.Receipt)
    private val bedtimeSoundRequest = 1015
    private var previousBedtimeSound: String? = null
    private val bedtimeCueDraft by lazy { BedtimeCueDraft(this) }
    private var bedtimePreview: MediaPlayer? = null
    private var bedtimePreviewResult: MethodChannel.Result? = null

    /** Manual, one-shot audio sample only. Scheduling uses OcfReminders instead. */
    private fun stopBedtimePreview(outcome: String = "interrupted") {
        val player = bedtimePreview
        val result = bedtimePreviewResult
        bedtimePreview = null
        bedtimePreviewResult = null
        player?.release()
        if (outcome == "failed") result?.error("tone_preview_failed", "Unable to play the sample.", null)
        else result?.success(outcome)
    }

    private fun detectedPlaybackEffects(): Map<String, Any>? {
        if (Build.VERSION.SDK_INT < 32) return null
        val manager = getSystemService(AudioManager::class.java) ?: return null
        val spatializer = manager.spatializer
        if (!spatializer.isEnabled || !spatializer.isAvailable) return null
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        // Matches OCF's two-channel, 48 kHz float engine output. Query both
        // the active effect and whether Android can process this media format.
        val format = AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
            .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
            .setSampleRate(48_000)
            .build()
        if (!spatializer.canBeSpatialized(attributes, format)) return null
        val route = if (Build.VERSION.SDK_INT >= 33) {
            manager.getAudioDevicesForAttributes(attributes).map { it.id }.sorted().joinToString(",")
        } else ""
        return mapOf("spatial" to true, "route" to route)
    }

    private fun previewGentleTone(tone: String?, result: MethodChannel.Result) {
        val customDraft = BedtimeCueDraft.isCustom(tone)
        val resource = if (customDraft) null else OcfReminders.previewResource(tone)
            ?: throw IllegalArgumentException("Unknown gentle tone.")
        stopBedtimePreview()
        val audio = getSystemService(AudioManager::class.java)
        if (audio.isStreamMute(AudioManager.STREAM_MUSIC) ||
            audio.getStreamVolume(AudioManager.STREAM_MUSIC) == 0) {
            result.success("media-muted")
            return
        }
        // Use normal media routing (including headphones and system media
        // policy). Do not modify volume, ringer, DND, or notification permissions.
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val player = if (resource != null) {
            MediaPlayer.create(this, resource, attributes, 0)
                ?: throw IllegalStateException("Could not preview the tone.")
        } else {
            // The only source here is the normalized, bounded app-private file.
            val custom = MediaPlayer()
            try {
                custom.setAudioAttributes(attributes)
                bedtimeCueDraft.open(requireNotNull(tone)).use { custom.setDataSource(it.fd) }
                custom.prepare()
                custom
            } catch (e: Exception) {
                custom.release()
                throw e
            }
        }
        bedtimePreview = player
        bedtimePreviewResult = result
        player.setOnCompletionListener {
            if (bedtimePreview === it) stopBedtimePreview("played")
        }
        player.setOnErrorListener { source, _, _ ->
            if (bedtimePreview === source) stopBedtimePreview("failed")
            true
        }
        try {
            player.start()
        } catch (_: RuntimeException) {
            stopBedtimePreview("failed")
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) labsSystemBars?.restoreIfImmersive()
    }

    override fun onStart() {
        super.onStart()
        screenAwake.setForeground(true)
    }

    override fun onStop() {
        screenAwake.setForeground(false)
        super.onStop()
    }

    override fun onPause() {
        labsSystemBars?.suspendImmersive()
        stopBedtimePreview()
        super.onPause()
    }

    private val backupMime = "application/octet-stream"
    private val exportPreferences by lazy { getSharedPreferences("ocf-export-location", MODE_PRIVATE) }
    private val exportFolderKey = "tree"
    private val exportFolderLabel = "label"
    private var exportSource: File? = null
    private var officialExportItems: List<OfflineOfficialExport.Item>? = null
    private var microphone: MethodChannel.Result? = null
    private val maxBytes = 4L * 1024 * 1024 * 1024
    private val allowed = setOf("wav", "flac", "mp3", "m4a", "ogg")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        privateSourceChannel?.close()
        privateSourceChannel = null
        if (BuildConfig.OCF_DIRECT_GITHUB_PREVIEW) {
            // The implementation exists only in the existing private Preview
            // source set. Missing or unadmitted SDK support stays unavailable.
            privateSourceChannel = runCatching {
                Class.forName("org.ocfproject.ocf.preview.sources.SourceChannel")
                    .getMethod("attach", FlutterEngine::class.java, android.content.Context::class.java)
                    .invoke(null, flutterEngine, applicationContext) as AutoCloseable
            }.getOrNull()
        }
        registerStillwaterView(flutterEngine)
        guidedScreenAwakeChannel?.setMethodCallHandler(null)
        screenAwake.clearGuided()
        guidedScreenAwakeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "org.ocfproject.ocf/guided-screen-awake")
        guidedScreenAwakeChannel?.setMethodCallHandler { call, result ->
            val owner = call.argument<Number>("owner")?.toLong()
            val enabled = call.argument<Boolean>("enabled")
            if (call.method != "set") result.notImplemented()
            else if (owner == null || owner <= 0 || enabled == null) {
                result.error("invalid_claim", "Invalid guided screen-awake claim.", null)
            } else {
                screenAwake.setGuided(owner, enabled)
                result.success(null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.ocfproject.ocf/device-presentation")
            .setMethodCallHandler { call, result ->
                if (call.method == "isTelevision") {
                    result.success(isTelevisionDevice())
                } else {
                    result.notImplemented()
                }
            }
        if (BuildConfig.OCF_ANDROID_PROJECTM) {
            val messenger = flutterEngine.dartExecutor.binaryMessenger
            labsSystemBars?.close()
            labsSystemBars = null
            labsRenderer?.close()
            labsMilkDrop?.close()
            labsMilkDrop = null
            val pack = LabsMilkDropPackChannel(this, messenger)
            labsRenderer = try {
                LabsProjectMRenderer(screenAwake::setProjectM, flutterEngine.renderer, messenger, pack::preset)
            } catch (_: LinkageError) {
                // An optional graphics library must not stop audio or app startup.
                null
            } catch (_: RuntimeException) {
                null
            }
            if (labsRenderer != null) {
                labsMilkDrop = pack
                labsSystemBars = LabsSystemBars(window, messenger)
            } else {
                pack.close()
            }
        }
        if (BuildConfig.OCF_MAIN_GUIDED_VISUALS && labsSystemBars == null) {
            labsSystemBars = LabsSystemBars(window, flutterEngine.dartExecutor.binaryMessenger)
        }
        executor.execute { DiagnosticShare.clearExpired(applicationContext) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.ocfproject.ocf/playback-copy")
            .setMethodCallHandler { call, result ->
                if (call.method != "refresh") {
                    result.notImplemented()
                } else {
                    try {
                        OcfPlaybackService.refreshLocalizedNotification()
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("playback_copy_unavailable", null, null)
                    }
                }
            }
        reminderChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.ocfproject.ocf/reminders")
        reminderChannel?.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(reminderScheduler.status())
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT < 33 ||
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
                            result.success(reminderScheduler.enabled())
                        } else if (reminderPermission != null) {
                            result.error("busy", "A notification permission request is already open.", null)
                        } else {
                            reminderPermission = result
                            try {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), reminderPermissionRequest)
                            } catch (error: Exception) {
                                reminderPermission = null
                                throw error
                            }
                        }
                    }
                    "requestExactAlarms" -> {
                        if (Build.VERSION.SDK_INT >= 31 && reminderScheduler.status()["exactAlarmAllowed"] != true) {
                            startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
                        }
                        result.success(null)
                    }
                    "previewGentleTone" -> previewGentleTone(call.arguments as? String, result)
                    "pickBedtimeSoundDraft" -> {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "audio/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("audio/wav", "audio/x-wav", "audio/wave", "audio/vnd.wave",
                                    "audio/mpeg", "audio/mp3", "audio/x-mp3", "audio/flac", "audio/x-flac",
                                    "audio/mp4", "audio/m4a", "audio/x-m4a", "audio/ogg", "application/ogg"),
                            )
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        if (selection == null) previousBedtimeSound =
                            (call.arguments as? String)?.takeIf(OcfReminderPlan::customTone)
                        choose(intent, bedtimeSoundRequest, result)
                    }
                    "stageBedtimeSoundFromLibrary" -> {
                        val key = requireNotNull(call.argument<String>("key"))
                        val keep = call.argument<String>("keep")?.takeIf(OcfReminderPlan::customTone)
                        if (selection != null) {
                            result.error("busy", "An audio selection is already open.", null)
                        } else {
                            selection = result
                            executor.execute {
                                try {
                                    val source = BedtimeLibrarySource.read(filesDir, key, ::checkBackupActive) { metadata ->
                                        val row = org.json.JSONObject(metadata.toString(Charsets.UTF_8))
                                        val accepted = BedtimeLibrarySource.acceptedIndex(filesDir, ::checkBackupActive)?.let { index ->
                                            val data = org.json.JSONObject(index.toString(Charsets.UTF_8))
                                            require(data.getInt("schemaVersion") == 1)
                                            val rows = data.getJSONArray("takes")
                                            require(rows.length() <= 2048)
                                            // Read only stable audio IDs. The existing local index remains untouched.
                                            (0 until rows.length()).map { rows.getJSONObject(it).getString("audio") }.contains(key)
                                        } ?: false
                                        row.getString("sha256") == key.substringBefore('.') &&
                                            row.getString("format") == key.substringAfter('.') &&
                                            BedtimeLibrarySource.eligible(
                                                row.getString("role"), row.getDouble("seconds"),
                                                if (row.isNull("origin")) null else row.getString("origin"),
                                                accepted,
                                            )
                                    }
                                    val id = source.inputStream().use {
                                        bedtimeCueDraft.stage(it, reminderScheduler.activeCustomToneId(), keep, ::checkBackupActive)
                                    }
                                    runOnUiThread {
                                        if (!destroyed.get() && selection === result) {
                                            selection = null
                                            result.success(id)
                                        }
                                    }
                                } catch (_: Exception) {
                                    runOnUiThread {
                                        if (!destroyed.get() && selection === result) {
                                            selection = null
                                            result.error("bedtime_sound", "Choose a compatible, non-silent Library clip up to 8 seconds.", null)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    "readBedtimeSoundForBackup", "stageBedtimeSoundFromBackup" -> {
                        val id = call.argument<String>("id")
                        require(OcfReminderPlan.customTone(id))
                        executor.execute {
                            try {
                                val value = if (call.method == "readBedtimeSoundForBackup") {
                                    bedtimeCueDraft.readForBackup(requireNotNull(id))
                                } else {
                                    bedtimeCueDraft.stageFromBackup(
                                        requireNotNull(id), requireNotNull(call.argument<ByteArray>("wav")),
                                    )
                                }
                                runOnUiThread { result.success(value) }
                            } catch (_: Exception) {
                                runOnUiThread { result.error("bedtime_backup", "The bedtime sound could not be transferred.", null) }
                            }
                        }
                    }
                    "discardBedtimeSoundDraft" -> {
                        val id = call.arguments as? String
                        require(BedtimeCueDraft.isCustom(id))
                        executor.execute {
                            bedtimeCueDraft.discard(requireNotNull(id), reminderScheduler.activeCustomToneId())
                            runOnUiThread { result.success(null) }
                        }
                    }
                    "bedtimeSoundAvailable" -> result.success(
                        (call.arguments as? String)?.let(bedtimeCueDraft::available) == true,
                    )
                    "replaceSchedule" -> {
                        val wire = call.arguments as? Map<*, *>
                        val events = wire?.get("events") ?: call.arguments
                        result.success(reminderScheduler.replace(events, wire?.get("rules")))
                    }
                    "cancelBedtime" -> { reminderScheduler.cancelBedtime(); result.success(null) }
                    "cancelAll" -> { reminderScheduler.cancel(); result.success(null) }
                    "postRestoreReviewReady" -> {
                        reminderScheduler.postRestoreReviewReady()
                        result.success(null)
                    }
                    "clearRestoreReviewReady" -> {
                        reminderScheduler.clearRestoreReviewReady()
                        result.success(null)
                    }
                    "takeLaunchAction" -> {
                        val action = pendingReminderAction ?: reminderScheduler.openAction(intent)
                        pendingReminderAction = null
                        result.success(action)
                    }
                    else -> result.notImplemented()
                }
            } catch (problem: IllegalArgumentException) {
                result.error("invalid_reminders", problem.message, null)
            } catch (problem: IllegalStateException) {
                result.error("reminders_unavailable", problem.message, null)
            } catch (_: Exception) {
                result.error("reminders_unavailable", "Android could not update the reminder settings.", null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "org.ocfproject.ocf.preview/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "appData" -> result.success(filesDir.absolutePath)
                    "stillwaterLabsAvailable", "visualPracticeLabsAvailable" -> result.success(
                        BuildConfig.OCF_MAIN_GUIDED_VISUALS && !BuildConfig.OCF_PRIVATE_LABS &&
                            packageName in setOf("org.ocfproject.ocf", "org.ocfproject.ocf.preview"),
                    )
                    "shareReviewedDiagnostics" -> shareReviewedDiagnostics(
                        call.argument<String>("report"),
                        call.argument<ByteArray>("screenshotPng"),
                        result,
                    )
                    "diagnosticsOsRelease" -> result.success(android.os.Build.VERSION.RELEASE)
                    "diagnosticsExitHistory" -> {
                        executor.execute {
                            val history = DiagnosticExitHistory.read(applicationContext)
                            runOnUiThread { result.success(history) }
                        }
                    }
                    "diagnosticsDeviceModel" -> result.success(
                        listOf(android.os.Build.MANUFACTURER, android.os.Build.MODEL)
                            .filter { it.isNotBlank() }
                            .joinToString(" ")
                    )
                    "installedDirectPreview" -> result.success(installedDirectPreview(this))
                    "previewApkStagingRoot" -> result.success(PreviewApkArchive.stagingRoot(this))
                    "verifyPreviewApkArchive" -> {
                        val stage = call.argument<String>("stage")
                        val receipt = call.argument<Map<*, *>>("receipt")
                        if (stage == null || receipt == null) {
                            result.success(false)
                        } else {
                            executor.execute {
                                val verified = PreviewApkArchive.verify(this, stage, receipt)
                                runOnUiThread { if (!destroyed.get()) result.success(verified) }
                            }
                        }
                    }
                    "previewSystemInstallerAvailable" -> result.success(PreviewSystemInstaller.available(this))
                    "previewSystemInstallerStatus" -> result.success(PreviewSystemInstaller.readiness(this))
                    "openPreviewInstallSourceSettings" -> result.success(PreviewSystemInstaller.openSourceSettings(this))
                    "previewManualSaveAvailable" -> result.success(PreviewSystemInstaller.manualSaveAvailable(this))
                    "openPreviewDownloads" -> result.success(PreviewSystemInstaller.openDownloads(this))
                    "saveVerifiedPreviewApk" -> {
                        val stage = call.argument<String>("stage")
                        val receipt = call.argument<Map<*, *>>("receipt")
                        if (stage == null || receipt == null || !hasWindowFocus() ||
                            !PreviewSystemInstaller.manualSaveAvailable(this) || !previewInstallerStage.compareAndSet(null, stage)) {
                            result.success("unavailable")
                        } else {
                            executor.execute {
                                val saved = PreviewSystemInstaller.saveToDownloads(this, stage, receipt) {
                                    !destroyed.get() && previewInstallerStage.get() == stage
                                }
                                previewInstallerStage.compareAndSet(stage, null)
                                runOnUiThread { if (!destroyed.get()) result.success(saved) }
                            }
                        }
                    }
                    "cancelPreviewSystemInstallerHandoff" -> {
                        val stage = call.arguments as? String
                        if (stage != null && previewInstallerStage.get() == stage) {
                            previewInstallerStage.set(null)
                        }
                        result.success(null)
                    }
                    "handoffVerifiedPreviewApk" -> {
                        val stage = call.argument<String>("stage")
                        val receipt = call.argument<Map<*, *>>("receipt")
                        if (stage == null || receipt == null || !hasWindowFocus() ||
                            !PreviewSystemInstaller.available(this) || !previewInstallerStage.compareAndSet(null, stage)) {
                            result.success("unavailable")
                        } else {
                            executor.execute {
                                val verified = PreviewSystemInstaller.verify(this, stage, receipt)
                                runOnUiThread {
                                    if (!destroyed.get()) {
                                        val ready = previewInstallerStage.compareAndSet(stage, null)
                                        result.success(if (ready) PreviewSystemInstaller.handoff(this, verified) else "cancelled")
                                    }
                                }
                            }
                        }
                    }
                    "regularLocaleEvidence" -> result.success(AndroidRegularLocaleAdmission.read(this))
                    "appBuildInfo" -> {
                        @Suppress("DEPRECATION")
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                        result.success(mapOf(
                            "version" to info.versionName,
                            "number" to code.toString(),
                            "dateUtc" to BuildConfig.OCF_BUILD_DATE_UTC,
                        ))
                    }
                    "detectedPlaybackEffects" -> result.success(
                        runCatching { detectedPlaybackEffects() }.getOrNull(),
                    )
                    "preparePlayback" -> OcfPlaybackService.prepare(
                        this, call.argument<Number>("token")?.toLong(),
                        call.argument<String>("title"), call.argument<String>("subtitle")
                    ) { granted -> result.success(granted) }
                    "updatePlaybackArtwork" -> {
                        val token = call.argument<Number>("token")?.toLong()
                        val bytes = call.argument<ByteArray>("cover")
                        if (token != null && bytes != null) OcfPlaybackService.setArtwork(token, bytes)
                        result.success(null)
                    }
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
                            type = if (artwork) "image/*" else "*/*"
                            if (!session && !artwork) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("audio/*", "application/ogg"))
                            if (artwork) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/png", "image/jpeg"))
                            if (session) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/zip", "application/json"))
                        }
                        choose(intent, if (session) sessionRequest else if (artwork) artworkRequest else audioRequest, result)
                    }
                    "pickDiagnosticsScreenshot" -> {
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/png", "image/jpeg"))
                        }
                        choose(intent, diagnosticsScreenshotRequest, result)
                    }
                    "pickWebBackup" -> {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain", "application/octet-stream"))
                        }
                        choose(intent, webBackupRequest, result)
                    }
                    "nativeBackupRestoreAvailableBytes" -> result.success(
                        runCatching { StatFs(filesDir.canonicalPath).availableBytes }.getOrNull(),
                    )
                    "pickNativeBackup" -> {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            // Providers may not know the OCF extension.
                            type = "*/*"
                        }
                        choose(intent, nativeBackupImportRequest, result)
                    }
                    "pickNativeBackupStream" -> {
                        if (backupStream.get() != null) {
                            result.error("busy", "A backup is already open.", null)
                        } else {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            val request = if (call.argument<Boolean>("selective") == true) {
                                selectiveBackupStreamRequest
                            } else {
                                nativeBackupStreamRequest
                            }
                            choose(intent, request, result)
                        }
                    }
                    "readNativeBackupStream" -> {
                        val id = call.argument<String>("id")
                        val maximum = call.argument<Int>("maximum")
                        if (maximum == null || maximum !in 1..65536) {
                            result.error("backup_stream", "Invalid backup read size.", null)
                        } else {
                            executor.execute { readBackupStream(id, maximum, result) }
                        }
                    }
                    "reopenNativeBackupStream" -> {
                        val id = call.argument<String>("id")
                        executor.execute { reopenBackupStream(id, result) }
                    }
                    "closeNativeBackupStream" -> {
                        val id = call.argument<String>("id")
                        executor.execute {
                            val stream = backupStream.get()
                            if (stream != null && stream.id == id && backupStream.compareAndSet(stream, null)) {
                                runCatching { stream.input.close() }
                            }
                            runOnUiThread { result.success(null) }
                        }
                    }
                    "chooseNativeBackupDestination" -> {
                        val name = call.argument<String>("name") ?: ""
                        if (backupDestination.get() != null || selection != null) {
                            result.error("busy", "A backup destination is already open.", null)
                        } else if (!name.matches(Regex("[A-Za-z0-9][A-Za-z0-9_-]{0,79}\\.ocfbackup"))) {
                            result.error("backup_source", "Could not name the new backup.", null)
                        } else {
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = backupMime
                                putExtra(Intent.EXTRA_TITLE, name)
                                if (Build.VERSION.SDK_INT >= 26) {
                                    retainedExportFolder()?.let { putExtra(DocumentsContract.EXTRA_INITIAL_URI, it) }
                                }
                            }
                            choose(intent, nativeBackupExportRequest, result)
                        }
                    }
                    "writeNativeBackupDestination" -> {
                        val id = call.argument<String>("id")
                        try {
                            val destination = backupDestination.get()
                            if (destination == null || destination.id != id || selection != null) {
                                throw IOException("The backup destination is unavailable.")
                            }
                            val file = File(call.argument<String>("path") ?: "")
                            val size = call.argument<Number>("bytes")?.toLong() ?: 0L
                            val sha256 = call.argument<String>("sha256") ?: ""
                            val parent = file.parentFile
                            val workspace = parent?.parentFile
                            if (size !in BackupDocumentTransfer.MinBytes..BackupDocumentTransfer.MaxBytes ||
                                !sha256.matches(Regex("[0-9a-f]{64}")) ||
                                file.name != "OCF-backup.ocfbackup" ||
                                file.canonicalFile != file ||
                                parent == null || !parent.name.startsWith("ocf-backup-write-") ||
                                workspace == null || !workspace.name.startsWith("ocf-backup-export-") ||
                                workspace.parentFile != backupDirectory("exports") ||
                                !file.isFile || file.length() != size ||
                                !backupDestination.compareAndSet(destination, null)) {
                                throw IOException("The prepared backup is unavailable.")
                            }
                            selection = result
                            val source = BackupSource(file, BackupDocumentTransfer.Receipt(size, sha256))
                            executor.execute { exportBackup(destination.uri, source, result) }
                        } catch (_: Exception) {
                            result.error("backup_source", "Could not start saving the prepared backup.", null)
                        }
                    }
                    "closeNativeBackupDestination" -> {
                        val id = call.argument<String>("id")
                        val destination = backupDestination.get()
                        if (destination == null || destination.id != id ||
                            !backupDestination.compareAndSet(destination, null)) {
                            result.success(null)
                        } else {
                            executor.execute {
                                val removed = discardEmptyBackup(destination.uri)
                                runOnUiThread {
                                    if (removed) result.success(null)
                                    else result.error("backup_cleanup", "The provider may have kept an empty or changed file. Check the chosen destination.", null)
                                }
                            }
                        }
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
                    "officialPackTransferEnvironment" ->
                        result.success(OfficialPackTransferEnvironment.read(this))
                    "startOfficialPackDownloadService" -> {
                        try {
                            result.success(OcfEditionDownloadService.start(
                                this,
                                requireNotNull(call.argument<String>("title")),
                                requireNotNull(call.argument<String>("status")),
                            ))
                        } catch (_: RuntimeException) {
                            result.error("edition_background_unavailable", "Android could not start the download service.", null)
                        }
                    }
                    "officialPackDownloadServiceRunning" ->
                        result.success(OcfEditionDownloadService.isRunning(call.argument<String>("token")))
                    "progressOfficialPackDownloadService" -> {
                        OcfEditionDownloadService.progress(
                            call.argument<String>("token"),
                            call.argument<String>("status").orEmpty(),
                            call.argument<Int>("percent"),
                            call.argument<String>("title"),
                        )
                        result.success(null)
                    }
                    "stopOfficialPackDownloadService" -> {
                        OcfEditionDownloadService.stop(this, call.argument<String>("token"))
                        result.success(null)
                    }
                    "exportOfflineOfficialAudio" -> {
                        if (selection != null) {
                            result.error("busy", "A document picker is already open.", null)
                        } else {
                            try {
                                officialExportItems = OfflineOfficialExport.prepare(filesDir, call.argument<Any>("items"))
                                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                                }
                                choose(intent, officialAudioExportRequest, result)
                            } catch (_: Exception) {
                                officialExportItems = null
                                result.error("official_export_source", "An offline recording could not be verified.", null)
                            }
                        }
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
                                if (!input.path.startsWith(own) || !input.isFile || extension !in setOf("json", "zip", "flac", "wav")) {
                                    throw IOException("The export is not in app storage.")
                                }
                                exportSource = input
                                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = when (extension) {
                                        "zip" -> "application/zip"
                                        "flac" -> "audio/flac"
                                        "wav" -> "audio/wav"
                                        else -> "application/json"
                                    }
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

    private fun shareReviewedDiagnostics(
        report: String?,
        screenshot: ByteArray?,
        result: MethodChannel.Result,
    ) {
        if (report == null || destroyed.get()) {
            result.success(false)
            return
        }
        executor.execute {
            val prepared = try {
                DiagnosticShare.prepare(applicationContext, report, screenshot)
            } catch (_: Exception) {
                runOnUiThread { if (!destroyed.get()) result.success(false) }
                return@execute
            }
            runOnUiThread {
                if (destroyed.get()) {
                    prepared.image?.let { DiagnosticShare.remove(applicationContext, it) }
                    return@runOnUiThread
                }
                try {
                    startActivity(prepared.chooser)
                    prepared.image?.let { DiagnosticShare.scheduleCleanup(applicationContext, it) }
                    result.success(true)
                } catch (_: Exception) {
                    prepared.image?.let { DiagnosticShare.remove(applicationContext, it) }
                    result.success(false)
                }
            }
        }
    }

    private fun isTelevisionDevice(): Boolean =
        getSystemService(UiModeManager::class.java)?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION ||
            packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)

    private fun hasTelevisionDocumentStub(intent: Intent): Boolean {
        if (!isTelevisionDevice() || intent.action !in setOf(
                Intent.ACTION_OPEN_DOCUMENT, Intent.ACTION_CREATE_DOCUMENT, Intent.ACTION_OPEN_DOCUMENT_TREE,
            )) return false
        // AOSP Android TV's placeholder immediately cancels instead of showing
        // a document picker. Only reject this known stub, not a real OEM picker.
        val activity = packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)?.activityInfo
        return activity?.packageName == "com.android.tv.frameworkpackagestubs" &&
            activity.name.endsWith("\$DocumentsStub")
    }

    private fun choose(intent: Intent, request: Int, result: MethodChannel.Result) {
        if (selection != null) {
            result.error("busy", "A document picker is already open.", null)
            return
        }
        if (hasTelevisionDocumentStub(intent)) {
            exportSource = null
            officialExportItems = null
            result.error("tv_document_picker_unavailable", "This TV has no system document picker.", null)
            return
        }
        selection = result
        selectedRequest = request
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, request)
        } catch (e: Exception) {
            selection = null
            exportSource = null
            officialExportItems = null
            selectedRequest = null
            result.error("no_picker", "The Android document picker could not open.", null)
        }
    }

    @Deprecated("FlutterActivity forwards system document picker results here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        // Ignore stale results and duplicate callbacks while the executor is copying.
        if (requestCode != selectedRequest) return
        selectedRequest = null
        val result = selection ?: return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            selection = null
            exportSource = null
            officialExportItems = null
            result.success(null)
            return
        }
        if (requestCode == bedtimeSoundRequest) {
            val keep = previousBedtimeSound
            previousBedtimeSound = null
            executor.execute {
                try {
                    checkBackupActive()
                    val input = contentResolver.openInputStream(uri)
                        ?: throw IOException("Could not open the selected sound.")
                    val id = input.use {
                        bedtimeCueDraft.stage(it, reminderScheduler.activeCustomToneId(), keep, ::checkBackupActive)
                    }
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.success(id)
                        }
                    }
                } catch (_: Exception) {
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.error("bedtime_sound", "Choose a non-silent WAV, MP3, FLAC, M4A or OGG clip up to 8 seconds with mono or stereo audio and a compatible encoding.", null)
                        }
                    }
                }
            }
            return
        }
        if (requestCode == diagnosticsScreenshotRequest) {
            executor.execute {
                try {
                    val image = ByteArrayOutputStream()
                    val input = contentResolver.openInputStream(uri)
                        ?: throw IOException("Could not open the selected image.")
                    input.use { source ->
                        val buffer = ByteArray(64 * 1024)
                        while (!destroyed.get()) {
                            val count = source.read(buffer)
                            if (count < 0) break
                            if (image.size() + count > 8 * 1024 * 1024) {
                                throw IOException("The image exceeds 8 MB.")
                            }
                            image.write(buffer, 0, count)
                        }
                    }
                    val previewBytes = image.toByteArray()
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.success(previewBytes)
                        }
                    }
                } catch (_: Exception) {
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.error("screenshot_open", "Could not preview the selected image.", null)
                        }
                    }
                }
            }
            return
        }
        if (requestCode == officialAudioExportRequest) {
            val items = officialExportItems
            officialExportItems = null
            if (items == null) {
                selection = null
                result.error("official_export_source", "The selected recordings are unavailable.", null)
                return
            }
            executor.execute {
                val receipt = OfflineOfficialExport.write(contentResolver, uri, items, destroyed::get)
                runOnUiThread {
                    if (selection === result) {
                        selection = null
                        result.success(receipt)
                    }
                }
            }
            return
        }
        if (requestCode == nativeBackupStreamRequest || requestCode == selectiveBackupStreamRequest) {
            executor.execute { openBackupStream(uri, requestCode == selectiveBackupStreamRequest, result) }
            return
        }
        if (requestCode == nativeBackupExportRequest) {
            executor.execute { reserveBackupDestination(uri, result) }
            return
        }
        if (requestCode == nativeBackupImportRequest) {
            executor.execute { importBackup(uri, result) }
            return
        }
        if (requestCode == webBackupRequest) {
            executor.execute {
                try {
                    if (uri.scheme != "content") throw IOException("Select a backup from the document picker.")
                    val input = contentResolver.openInputStream(uri)
                        ?: throw IOException("Could not read the selected backup.")
                    val output = ByteArrayOutputStream()
                    input.use { stream ->
                        val buffer = ByteArray(32 * 1024)
                        while (true) {
                            if (destroyed.get()) throw IOException("Selection was cancelled.")
                            val count = stream.read(buffer)
                            if (count < 0) break
                            if (output.size() + count > webBackupMaxBytes) throw IOException("The website backup exceeds 2192 KiB.")
                            output.write(buffer, 0, count)
                        }
                    }
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.success(output.toByteArray())
                        }
                    }
                } catch (_: Exception) {
                    runOnUiThread {
                        if (!destroyed.get()) {
                            selection = null
                            result.error("backup_read", "Could not read this backup. Select an OCF website JSON backup up to 2192 KiB.", null)
                        }
                    }
                }
            }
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
                    val verifyAudio = source.extension.lowercase() in setOf("flac", "wav")
                    val expected = if (verifyAudio) MessageDigest.getInstance("SHA-256") else null
                    var bytesWritten = 0L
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
                                expected?.update(bytes, 0, count)
                                bytesWritten += count
                            }
                            target.flush()
                        }
                    }
                    if (expected != null) {
                        val actual = MessageDigest.getInstance("SHA-256")
                        var bytesRead = 0L
                        val copied = contentResolver.openInputStream(uri)
                            ?: throw IOException("Could not verify the saved audio.")
                        copied.use { stream ->
                            val bytes = ByteArray(64 * 1024)
                            while (true) {
                                if (destroyed.get()) throw IOException("Export was cancelled.")
                                val count = stream.read(bytes)
                                if (count < 0) break
                                bytesRead += count
                                if (bytesRead > bytesWritten) throw IOException("Saved audio is larger than expected.")
                                actual.update(bytes, 0, count)
                            }
                        }
                        if (bytesRead != bytesWritten || bytesRead == 0L ||
                            !MessageDigest.isEqual(expected.digest(), actual.digest())) {
                            throw IOException("Saved audio did not match the rendered file.")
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
                if (!importingSession && !importingArtwork && extension !in allowed) throw IOException("Choose a WAV, FLAC, MP3, M4A or OGG file.")
                val limit = if (importingArtwork) 8L * 1024 * 1024 else if (extension == "json") 131072L else if (importingSession) 2L * 1024 * 1024 * 1024 else maxBytes
                val base = File(filesDir.canonicalFile, "intake")
                if (base.canonicalFile != base ||
                    (!base.isDirectory && !base.mkdirs() && !base.isDirectory)) {
                    throw IOException("Could not prepare private intake storage.")
                }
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
                val canonical = temp.canonicalFile
                if (canonical != temp || canonical.parentFile != base || !canonical.isFile) {
                    throw IOException("The private intake file is unavailable.")
                }
                runOnUiThread {
                    if (destroyed.get()) temp.delete() else {
                        selection = null
                        result.success(mapOf("path" to canonical.path, "name" to name))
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

    private fun backupDirectory(kind: String): File {
        val root = File(filesDir.canonicalFile, "native-backup")
        val folder = File(root, kind)
        if (folder.canonicalFile != folder ||
            (!folder.isDirectory && !folder.mkdirs() && !folder.isDirectory)) {
            throw IOException("Private backup storage is unavailable.")
        }
        return folder
    }

    private fun checkBackupActive() {
        if (destroyed.get() || Thread.currentThread().isInterrupted) {
            throw IOException("The backup transfer was interrupted.")
        }
    }

    private fun backupDocumentName(uri: Uri): String {
        if (uri.scheme != "content" || !DocumentsContract.isDocumentUri(this, uri)) {
            throw IOException("Choose a file from the Android document picker.")
        }
        return contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
            ?.takeIf { it.length in 1..255 && it.none { c -> c.isISOControl() || c == '/' || c == '\\' } }
            ?: throw IOException("The provider did not identify the backup file.")
    }

    private fun backupDocumentSize(uri: Uri): Long? = try {
        contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)
            ?.use {
                val column = it.getColumnIndex(OpenableColumns.SIZE)
                if (column >= 0 && it.moveToFirst() && !it.isNull(column)) it.getLong(column) else null
            }
    } catch (_: Exception) {
        null // Some document providers cannot report a size before streaming.
    }

    private fun openBackupStream(uri: Uri, selective: Boolean, result: MethodChannel.Result) {
        var opened: BackupStream? = null
        try {
            checkBackupActive()
            val name = backupDocumentName(uri)
            if (!name.endsWith(".ocfbackup", ignoreCase = true)) throw IOException("Choose an OCF backup.")
            val budget = BackupDocumentTransfer.streamStagingBudget(
                backupDocumentSize(uri), StatFs(backupDirectory("work").path).availableBytes, selective,
            )
            val input = contentResolver.openInputStream(uri) ?: throw IOException("The backup could not be opened.")
            val stream = BackupStream(UUID.randomUUID().toString(), uri, input)
            opened = stream
            if (!backupStream.compareAndSet(null, stream)) throw IOException("A backup is already open.")
            checkBackupActive()
            runOnUiThread {
                if (!destroyed.get()) {
                    selection = null
                    val receipt = mutableMapOf<String, Any>("id" to stream.id, "name" to name)
                    receipt["maxStagedBytes"] = budget
                    result.success(receipt)
                }
            }
        } catch (error: Exception) {
            opened?.let {
                backupStream.compareAndSet(it, null)
                runCatching { it.input.close() }
            }
            runOnUiThread {
                if (!destroyed.get()) {
                    selection = null
                    if (error is BackupDocumentTransfer.InsufficientSpace) {
                        result.error("backup_space", error.message, null)
                    } else {
                        result.error("backup_read", "Could not open this OCF backup.", null)
                    }
                }
            }
        }
    }

    // Only the original picker grant and opaque handle are used. Reopen once,
    // at EOF, on the same executor as reads and closes. Never materialize a copy.
    private fun reopenBackupStream(id: String?, result: MethodChannel.Result) {
        val prior = backupStream.get()
        if (prior == null || prior.id != id || !prior.reachedEnd || prior.reopened) {
            runOnUiThread { result.error("backup_read", "This backup cannot be reopened. Select it again.", null) }
            return
        }
        try {
            checkBackupActive()
            val input = contentResolver.openInputStream(prior.uri)
                ?: throw IOException("The backup could not be reopened.")
            if (destroyed.get() || !backupStream.compareAndSet(prior, BackupStream(prior.id, prior.uri, input, reopened = true))) {
                runCatching { input.close() }
                throw IOException("The backup stream was closed.")
            }
            runCatching { prior.input.close() }
            runOnUiThread { result.success(null) }
        } catch (_: Exception) {
            runOnUiThread { result.error("backup_read", "Could not reopen this OCF backup. Select it again.", null) }
        }
    }

    private fun readBackupStream(id: String?, maximum: Int, result: MethodChannel.Result) {
        val stream = backupStream.get()
        if (stream == null || stream.id != id) {
            runOnUiThread { result.error("backup_read", "This backup is no longer open. Select it again.", null) }
            return
        }
        try {
            checkBackupActive()
            val buffer = ByteArray(maximum)
            val count = stream.input.read(buffer)
            if (count == 0) throw IOException("The document stream did not advance.")
            if (count == -1) stream.reachedEnd = true
            val chunk = if (count == -1) ByteArray(0) else if (count == maximum) buffer else buffer.copyOf(count)
            runOnUiThread { result.success(chunk) }
        } catch (_: Exception) {
            if (backupStream.compareAndSet(stream, null)) runCatching { stream.input.close() }
            runOnUiThread { result.error("backup_read", "Could not read this OCF backup. Select it again.", null) }
        }
    }

    private fun importBackup(uri: Uri, result: MethodChannel.Result) {
        var owned: File? = null
        try {
            checkBackupActive()
            val name = backupDocumentName(uri)
            if (!name.endsWith(".ocfbackup", ignoreCase = true)) throw IOException("Choose an OCF backup.")
            val intake = backupDirectory("intake")
            BackupDocumentTransfer.checkIntakeSpace(
                backupDocumentSize(uri), StatFs(intake.path).availableBytes, beforeCopy = true,
            )
            val staged = File.createTempFile("ocf-intake-", ".ocfbackup", intake)
            owned = staged
            val input = contentResolver.openInputStream(uri) ?: throw IOException("The backup could not be opened.")
            val receipt = input.use { stream ->
                staged.outputStream().use { output ->
                    BackupDocumentTransfer.transfer(stream, output, BackupDocumentTransfer.MaxBytes, ::checkBackupActive)
                }
            }
            BackupDocumentTransfer.checkIntakeSpace(
                receipt.bytes, StatFs(intake.path).availableBytes, beforeCopy = false,
            )
            runOnUiThread {
                if (destroyed.get()) staged.delete() else {
                    selection = null
                    result.success(mapOf("path" to staged.absolutePath, "name" to name, "bytes" to receipt.bytes))
                }
            }
        } catch (error: Exception) {
            owned?.delete()
            runOnUiThread {
                if (!destroyed.get()) {
                    selection = null
                    if (error is BackupDocumentTransfer.InsufficientSpace) {
                        result.error("backup_space", error.message, null)
                    } else {
                        result.error("backup_read", "Could not copy this OCF backup. Check the file and available space.", null)
                    }
                }
            }
        }
    }

    // ACTION_CREATE_DOCUMENT cannot select an existing document. Check that
    // the provider actually returned an empty readable reservation, and do
    // not persist its URI or acquire a grant spanning app restarts.
    private fun backupDestinationEmpty(uri: Uri): Boolean =
        uri.scheme == "content" && contentResolver.openInputStream(uri)?.use { it.read() == -1 } == true

    private fun discardEmptyBackup(uri: Uri): Boolean = runCatching {
        backupDestinationEmpty(uri) && DocumentsContract.deleteDocument(contentResolver, uri)
    }.getOrDefault(false)

    private fun reserveBackupDestination(uri: Uri, result: MethodChannel.Result) {
        try {
            checkBackupActive()
            if (!backupDestinationEmpty(uri) ||
                !backupDocumentName(uri).endsWith(".ocfbackup", ignoreCase = true)) {
                throw IOException("The provider did not create an empty backup document.")
            }
            val destination = BackupDestination(UUID.randomUUID().toString(), uri)
            if (!backupDestination.compareAndSet(null, destination)) throw IOException("A backup destination is already open.")
            runOnUiThread {
                if (destroyed.get()) {
                    if (backupDestination.compareAndSet(destination, null)) {
                        Thread { discardEmptyBackup(uri) }.start()
                    }
                } else {
                    selection = null
                    result.success(mapOf("id" to destination.id))
                }
            }
        } catch (_: Exception) {
            val removed = discardEmptyBackup(uri)
            runOnUiThread {
                if (!destroyed.get()) {
                    selection = null
                    result.error("backup_destination", if (removed) "Choose a writable backup destination."
                        else "Could not reserve a new backup. Check the chosen destination for an empty file.", null)
                }
            }
        }
    }

    private fun backupProviderLabel(uri: Uri): String? = runCatching {
        uri.authority?.let { authority ->
            packageManager.resolveContentProvider(authority, 0)?.loadLabel(packageManager)?.toString()
        }?.takeIf { it.isNotBlank() && it.length <= 100 && it.none { char -> char.isISOControl() } }
    }.getOrNull()

    private fun exportBackup(uri: Uri, source: BackupSource, result: MethodChannel.Result) {
        // Only this ACTION_CREATE_DOCUMENT result may be cleaned up, never
        // a filename or URI chosen for opening an existing archive.
        var wrote = false
        try {
            checkBackupActive()
            val name = backupDocumentName(uri)
            if (!name.endsWith(".ocfbackup", ignoreCase = true) || !backupDestinationEmpty(uri) ||
                source.file.canonicalFile != source.file || !source.file.isFile) {
                throw IOException("A valid backup destination and prepared file are required.")
            }
            val copied = source.file.inputStream().use { input ->
                val output = contentResolver.openOutputStream(uri, "rwt")
                    ?: throw IOException("The backup destination could not be opened.")
                wrote = true
                output.use { stream ->
                    BackupDocumentTransfer.transfer(input, stream, source.expected.bytes, ::checkBackupActive)
                }
            }
            if (copied != source.expected) throw IOException("The prepared backup changed.")
            val readback = contentResolver.openInputStream(uri)
                ?: throw IOException("The backup destination could not be reopened.")
            val actual = readback.use {
                BackupDocumentTransfer.transfer(it, null, source.expected.bytes, ::checkBackupActive)
            }
            if (actual != source.expected) throw IOException("The saved backup did not match.")
            val savedName = backupDocumentName(uri)
            if (!savedName.endsWith(".ocfbackup", ignoreCase = true)) {
                throw IOException("The provider changed the backup extension.")
            }
            val provider = backupProviderLabel(uri)
            // Notification availability must never change a verified save receipt.
            runCatching { reminderScheduler.postBackupSaved(savedName, provider) }
            runOnUiThread {
                if (!destroyed.get()) {
                    selection = null
                    result.success(mapOf("name" to savedName, "bytes" to actual.bytes, "sha256" to actual.sha256, "location" to provider))
                }
            }
        } catch (_: Exception) {
            val removed = if (wrote) runCatching {
                DocumentsContract.deleteDocument(contentResolver, uri)
            }.getOrDefault(false) else discardEmptyBackup(uri)
            runOnUiThread {
                if (!destroyed.get()) {
                    selection = null
                    val message = when {
                        !wrote && removed -> "Could not start saving the backup. The empty copy was removed."
                        !wrote -> "Could not start saving the backup. Check the destination for an empty or changed file."
                        removed -> "The saved copy could not be verified. The incomplete copy was removed."
                        else -> "The saved copy could not be verified. The destination may contain an incomplete file; do not use it to migrate."
                    }
                    result.error("backup_save", message, null)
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
            "audio/mp4", "audio/m4a", "audio/x-m4a" -> "m4a"
            "audio/ogg", "application/ogg" -> "ogg"
            else -> throw IOException("Could not identify this file. Choose WAV, FLAC, MP3, M4A or OGG.")
        }
        return "Imported audio.$extension"
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = reminderScheduler.openAction(intent) ?: return
        pendingReminderAction = action
        reminderChannel?.invokeMethod("openAction", action, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (pendingReminderAction == action) pendingReminderAction = null
            }
            override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) = Unit
            override fun notImplemented() = Unit
        })
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, results: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, results)
        if (requestCode == microphoneRequest) {
            microphone?.success(results.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            microphone = null
        } else if (requestCode == reminderPermissionRequest) {
            reminderPermission?.success(reminderScheduler.enabled())
            reminderPermission = null
        }
    }

    override fun onDestroy() {
        privateSourceChannel?.close()
        privateSourceChannel = null
        guidedScreenAwakeChannel?.setMethodCallHandler(null)
        guidedScreenAwakeChannel = null
        screenAwake.clearGuided()
        screenAwake.setForeground(false)
        labsSystemBars?.close()
        labsSystemBars = null
        labsRenderer?.close()
        labsRenderer = null
        labsMilkDrop?.close()
        labsMilkDrop = null
        stopBedtimePreview()
        destroyed.set(true)
        backupStream.getAndSet(null)?.let { stream ->
            // A provider can block in read or close. Do not hold the UI thread.
            Thread { runCatching { stream.input.close() } }.start()
        }
        selection?.error("activity_closed", "The document picker or transfer was closed.", null)
        selectedRequest = null
        backupDestination.getAndSet(null)?.let { destination ->
            Thread { discardEmptyBackup(destination.uri) }.start()
        }
        officialExportItems = null
        selection = null
        microphone?.success(false)
        microphone = null
        reminderPermission?.success(false)
        reminderPermission = null
        reminderChannel?.setMethodCallHandler(null)
        reminderChannel = null
        executor.shutdownNow()
        super.onDestroy()
    }
}
