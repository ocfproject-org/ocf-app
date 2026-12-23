package org.ocfproject.ocf.preview

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import java.util.concurrent.Executors

class OcfPlaybackService : Service(), AudioManager.OnAudioFocusChangeListener {
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var audio: AudioManager
    private lateinit var session: MediaSession
    private var focus: AudioFocusRequest? = null
    private var hasFocus = false
    private var receiverRegistered = false
    private var wakeLock: PowerManager.WakeLock? = null
    private var lastState = -1
    private var idleDeadline = 0L
    private var foreground = false
    private val coverDecoder = Executors.newSingleThreadExecutor()
    private var presentationToken: Long? = null
    private val appLabel: String by lazy {
        packageManager.getApplicationLabel(applicationInfo).toString()
    }
    private lateinit var title: String
    private var subtitle = "Open Consciousness Functions"
    private lateinit var brandedCover: Bitmap
    private lateinit var cover: Bitmap

    private external fun nativeState(): Int
    private external fun nativePause(): Int
    private external fun nativeResume(): Int
    private external fun nativePauseForFocus(): Int
    private external fun nativeResumeFromFocus(): Int
    private external fun nativeSetTemporaryDucking(ducked: Boolean)
    private external fun nativeStop(): Int

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) {
                nativePause()
                update()
            }
        }
    }

    private val heartbeat = object : Runnable {
        override fun run() {
            val now = SystemClock.elapsedRealtime()
            val state = nativeState()
            update()
            if ((state == STOPPED || state == EXPIRED || state == FAILED) && now >= idleDeadline) {
                stopSelf()
                return
            }
            handler.postDelayed(this, 150)
        }
    }

    override fun onCreate() {
        super.onCreate()
        System.loadLibrary("ocf_engine")
        audio = getSystemService(AudioManager::class.java)
        updateChannelName(OcfNotificationText.forApp(this))
        title = appLabel
        session = MediaSession(this, appLabel)
        session.setSessionActivity(openApp())
        brandedCover = Bitmap.createBitmap(COVER_SIZE, COVER_SIZE, Bitmap.Config.ARGB_8888)
        packageManager.getApplicationIcon(applicationInfo).mutate().apply {
            setBounds(0, 0, COVER_SIZE, COVER_SIZE)
            draw(Canvas(brandedCover))
        }
        cover = brandedCover
        current = this
        publishMetadata()
        session.setCallback(object : MediaSession.Callback() {
            override fun onPlay() { resumeDeliberately() }
            override fun onPause() { nativePause(); update() }
            override fun onStop() { stopDeliberately() }
        }, handler)
        session.isActive = true
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(receiver, filter, RECEIVER_NOT_EXPORTED)
        else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }
        receiverRegistered = true
        wakeLock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "ocf-preview:playback")
            .apply { setReferenceCounted(false) }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            PREPARE -> {
                try {
                    idleDeadline = SystemClock.elapsedRealtime() + 12_000L
                    if (intent.hasExtra(TOKEN)) {
                        presentationToken = intent.getLongExtra(TOKEN, 0)
                        title = intent.getStringExtra(TITLE)?.take(250)
                            ?.takeIf { it.isNotBlank() } ?: appLabel
                        subtitle = intent.getStringExtra(SUBTITLE)?.take(250)
                            ?.takeIf { it.isNotBlank() } ?: "Open Consciousness Functions"
                        cover = brandedCover
                        publishMetadata()
                    }
                    if (!foreground) {
                        val n = notification(nativeState())
                        if (Build.VERSION.SDK_INT >= 29) {
                            startForeground(NOTIFICATION, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
                        } else {
                            startForeground(NOTIFICATION, n)
                        }
                        foreground = true
                    }
                    val ok = requestFocus()
                    finishPending(ok)
                    if (!ok && nativeState() != PLAYING && nativeState() != PAUSED) {
                        stopSelf()
                    } else {
                        handler.removeCallbacks(heartbeat)
                        handler.post(heartbeat)
                    }
                } catch (_: RuntimeException) {
                    finishPending(false)
                    stopSelf()
                }
            }
            PLAY -> resumeDeliberately()
            PAUSE -> { nativePause(); update() }
            STOP -> stopDeliberately()
            else -> stopSelf() // Never restart a session after process death.
        }
        return START_NOT_STICKY
    }

    private fun resumeDeliberately() {
        if (nativeState() == PAUSED && requestFocus()) nativeResume()
        update()
    }

    private fun stopDeliberately() {
        nativeStop()
        idleDeadline = 0L
        update()
        stopSelf()
    }

    override fun onAudioFocusChange(change: Int) {
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                nativePause()
                abandonFocus()
                update()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                hasFocus = false
                nativePauseForFocus()
                update()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                // A device can delegate attenuation to the app even when
                // system ducking is preferred (for example a native stream).
                // Lower only this stream, without advancing inaudibly or pausing.
                nativeSetTemporaryDucking(true)
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                hasFocus = true
                nativeSetTemporaryDucking(false)
                nativeResumeFromFocus()
                update()
            }
        }
    }

    private fun requestFocus(): Boolean {
        if (hasFocus) return true
        val result = if (Build.VERSION.SDK_INT >= 26) {
            val request = focus ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                // Android 8+ can briefly lower this media stream for a
                // notification without putting the session into Paused.
                .setWillPauseWhenDucked(false)
                .setOnAudioFocusChangeListener(this, handler)
                .build()
            focus = request
            audio.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(this, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
        }
        hasFocus = result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        return hasFocus
    }

    private fun abandonFocus() {
        nativeSetTemporaryDucking(false)
        if (Build.VERSION.SDK_INT >= 26) focus?.let { audio.abandonAudioFocusRequest(it) }
        else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(this)
        }
        focus = null
        hasFocus = false
    }

    private fun publishMetadata() {
        session.setMetadata(MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, subtitle)
            .putString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_DISPLAY_SUBTITLE, subtitle)
            .putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, cover)
            .build())
    }

    private fun decodeArtwork(token: Long, bytes: ByteArray) {
        if (token != presentationToken || bytes.size !in 1..(2 * 1024 * 1024)) return
        coverDecoder.execute {
            val resized = try {
                val original = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size, original)
                val longest = maxOf(original.outWidth, original.outHeight)
                if (original.outWidth < 1 || original.outHeight < 1 || longest > 4096 ||
                    original.outWidth.toLong() * original.outHeight > 12_000_000L) {
                    null
                } else {
                    val options = BitmapFactory.Options().apply { inSampleSize = 1 }
                    while (longest / options.inSampleSize > 2 * COVER_SIZE) {
                        options.inSampleSize *= 2
                    }
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)?.let { decoded ->
                        val ratio = minOf(1.0, COVER_SIZE.toDouble() / maxOf(decoded.width, decoded.height))
                        Bitmap.createScaledBitmap(decoded, maxOf(1, (decoded.width * ratio).toInt()),
                            maxOf(1, (decoded.height * ratio).toInt()), true)
                    }
                }
            } catch (_: RuntimeException) {
                null
            }
            handler.post {
                if (resized != null && current === this && presentationToken == token &&
                    (nativeState() == PLAYING || nativeState() == PAUSED)) {
                    cover = resized
                    publishMetadata()
                    if (foreground) getSystemService(NotificationManager::class.java)
                        .notify(NOTIFICATION, notification(nativeState()))
                }
            }
        }
    }

    private fun update() {
        val state = nativeState()
        if (state == PLAYING) {
            // Audio is active; keep CPU sleep from interrupting a native stream.
            val lock = wakeLock
            if (lock != null && !lock.isHeld) lock.acquire(60_000L)
            idleDeadline = 0L
        } else {
            wakeLock?.let { if (it.isHeld) it.release() }
        }
        if (state == lastState) return
        lastState = state
        val status = when (state) {
            PLAYING -> PlaybackState.STATE_PLAYING
            PAUSED -> PlaybackState.STATE_PAUSED
            else -> PlaybackState.STATE_STOPPED
        }
        session.setPlaybackState(PlaybackState.Builder()
            .setActions(PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
                PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP)
            .setState(status, PlaybackState.PLAYBACK_POSITION_UNKNOWN, if (state == PLAYING) 1f else 0f)
            .build())
        if (foreground) getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION, notification(state))
    }

    private fun openApp(): PendingIntent = PendingIntent.getActivity(
        this, 20, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
    private fun launchAction(action: String, code: Int): PendingIntent = PendingIntent.getService(
        this, code, Intent(this, OcfPlaybackService::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
    private fun updateChannelName(copy: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val notifications = getSystemService(NotificationManager::class.java)
            val name = copy.getString(R.string.ocf_playback_channel)
            val channel = notifications.getNotificationChannel(CHANNEL)
            if (channel == null) {
                notifications.createNotificationChannel(
                    NotificationChannel(CHANNEL, name, NotificationManager.IMPORTANCE_LOW)
                )
            } else if (channel.name != name) {
                channel.name = name
                notifications.createNotificationChannel(channel)
            }
        }
    }

    private fun refreshNotificationCopy() {
        if (!foreground) return
        val copy = OcfNotificationText.forApp(this)
        updateChannelName(copy)
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION, notification(nativeState(), copy))
    }

    private fun notification(
        state: Int,
        copy: Context = OcfNotificationText.forApp(this),
    ): Notification {
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL)
            else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
        builder.setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setLargeIcon(cover)
            .setContentIntent(openApp())
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
            .setOngoing(state == PLAYING)
        if (state == PLAYING || state == PAUSED) {
            val isPlaying = state == PLAYING
            builder.addAction(Notification.Action.Builder(
                if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                copy.getString(if (isPlaying) R.string.ocf_playback_pause else R.string.ocf_playback_resume),
                launchAction(if (isPlaying) PAUSE else PLAY, 1)
            ).build())
            builder.addAction(Notification.Action.Builder(android.R.drawable.ic_delete,
                copy.getString(R.string.ocf_playback_stop), launchAction(STOP, 2)).build())
            builder.setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken)
                .setShowActionsInCompactView(0, 1))
        }
        return builder.build()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        if (current === this) current = null
        coverDecoder.shutdownNow()
        handler.removeCallbacks(heartbeat)
        if (receiverRegistered) unregisterReceiver(receiver)
        val state = nativeState()
        if (state == PLAYING || state == PAUSED) nativeStop()
        wakeLock?.let { if (it.isHeld) it.release() }
        abandonFocus()
        session.isActive = false
        session.release()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "ocf_playback"
        private const val COVER_SIZE = 256
        private const val TOKEN = "ocf_presentation"
        private const val TITLE = "ocf_title"
        private const val SUBTITLE = "ocf_subtitle"
        private var current: OcfPlaybackService? = null
        private const val NOTIFICATION = 1200
        private const val PREPARE = "org.ocfproject.ocf.preview.PREPARE"
        private const val PLAY = "org.ocfproject.ocf.preview.PLAY"
        private const val PAUSE = "org.ocfproject.ocf.preview.PAUSE"
        private const val STOP = "org.ocfproject.ocf.preview.STOP"
        private const val STOPPED = 0
        private const val PLAYING = 1
        private const val PAUSED = 2
        private const val EXPIRED = 3
        private const val FAILED = 4
        private val main = Handler(Looper.getMainLooper())
        private var pending: ((Boolean) -> Unit)? = null

        fun refreshLocalizedNotification() {
            current?.refreshNotificationCopy()
        }

        fun setArtwork(token: Long, bytes: ByteArray) {
            current?.decodeArtwork(token, bytes)
        }

        fun prepare(context: Context, token: Long?, title: String?, subtitle: String?,
                    result: (Boolean) -> Unit) {
            if (pending != null) { result(false); return }
            pending = result
            val intent = Intent(context, OcfPlaybackService::class.java).setAction(PREPARE)
            if (token != null) intent.putExtra(TOKEN, token).putExtra(TITLE, title)
                .putExtra(SUBTITLE, subtitle)
            try {
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                else context.startService(intent)
                main.postDelayed({ if (pending === result) finishPending(false) }, 6000)
            } catch (_: RuntimeException) {
                finishPending(false)
            }
        }
        private fun finishPending(granted: Boolean) {
            val reply = pending
            pending = null
            reply?.invoke(granted)
        }
    }
}
