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

    private external fun nativeState(): Int
    private external fun nativePause(): Int
    private external fun nativeResume(): Int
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
        val notifications = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            notifications.createNotificationChannel(
                NotificationChannel(CHANNEL, "OCF playback", NotificationManager.IMPORTANCE_LOW)
            )
        }
        session = MediaSession(this, "OCF Preview")
        session.setSessionActivity(openApp())
        session.setMetadata(MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, "OCF Preview").build())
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
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                hasFocus = false
                nativePause()
                if (change == AudioManager.AUDIOFOCUS_LOSS) abandonFocus()
                update()
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                hasFocus = true // Resume is an explicit choice.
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
                .setWillPauseWhenDucked(true)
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
        if (Build.VERSION.SDK_INT >= 26) focus?.let { audio.abandonAudioFocusRequest(it) }
        else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(this)
        }
        focus = null
        hasFocus = false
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
    private fun notification(state: Int): Notification {
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL)
            else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
        builder.setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle("OCF Preview")
            .setContentText(when (state) {
                PLAYING -> "Playing local audio"
                PAUSED -> "Paused"
                else -> "Preparing playback"
            })
            .setContentIntent(openApp())
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
            .setOngoing(state == PLAYING)
        if (state == PLAYING || state == PAUSED) {
            val isPlaying = state == PLAYING
            builder.addAction(Notification.Action.Builder(
                if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                if (isPlaying) "Pause" else "Resume",
                launchAction(if (isPlaying) PAUSE else PLAY, 1)
            ).build())
            builder.addAction(Notification.Action.Builder(android.R.drawable.ic_delete,
                "Stop", launchAction(STOP, 2)).build())
            builder.setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken)
                .setShowActionsInCompactView(0, 1))
        }
        return builder.build()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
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

        fun prepare(context: Context, result: (Boolean) -> Unit) {
            if (pending != null) { result(false); return }
            pending = result
            val intent = Intent(context, OcfPlaybackService::class.java).setAction(PREPARE)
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
