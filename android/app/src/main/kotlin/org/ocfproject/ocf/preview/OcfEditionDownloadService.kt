// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import java.util.UUID

/** Keeps the existing Dart transfer alive when its Activity is backgrounded.
 * Never starts a network request by itself and never restarts a stopped download. */
class OcfEditionDownloadService : Service() {
    private var token: String? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var lastUpdate = 0L
    private lateinit var title: String

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val requested = intent?.getStringExtra("token")
        val label = intent?.getStringExtra("title")
        if (requested == null || label == null || requested != pending) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        title = label
        token = requested
        try {
            val initial = notification(intent.getStringExtra("status") ?: title, null)
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIFICATION, initial, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(NOTIFICATION, initial)
            }
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "ocf:offline-edition")
                .apply {
                    setReferenceCounted(false)
                    acquire(6 * 60 * 60 * 1000L)
                }
            active = this
        } catch (_: RuntimeException) {
            stopSelf(startId)
        }
        return START_NOT_STICKY
    }

    private fun notification(status: String, percent: Int?): Notification {
        val notifications = getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            if (notifications.getNotificationChannel(CHANNEL) == null) {
                notifications.createNotificationChannel(
                    NotificationChannel(CHANNEL, title, NotificationManager.IMPORTANCE_LOW),
                )
            }
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        if (Build.VERSION.SDK_INT >= 31) {
            // A user explicitly requested this transfer. Show its progress
            // even if Android would otherwise defer the service notification.
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        val returnToApp = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return builder.setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(status)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(PendingIntent.getActivity(
                this, NOTIFICATION, returnToApp,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            ))
            .setProgress(100, percent ?: 0, percent == null)
            .build()
    }

    private fun update(status: String, percent: Int?) {
        val now = SystemClock.elapsedRealtime()
        if (now - lastUpdate < 750) return
        lastUpdate = now
        runCatching {
            getSystemService(NotificationManager::class.java)
                .notify(NOTIFICATION, notification(status, percent))
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        stopSelf(startId)
    }

    override fun onDestroy() {
        if (wakeLock?.isHeld == true) wakeLock?.release()
        if (active === this) active = null
        if (pending == token) pending = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "ocf-offline-edition-download"
        private const val NOTIFICATION = 7491
        // The channel handler and all Service callbacks run on the main thread.
        private var pending: String? = null
        private var active: OcfEditionDownloadService? = null

        fun start(context: Context, title: String, status: String): String {
            check(pending == null)
            val token = UUID.randomUUID().toString()
            pending = token
            val intent = Intent(context, OcfEditionDownloadService::class.java)
                .putExtra("token", token)
                .putExtra("title", title.take(160))
                .putExtra("status", status.take(240))
            try {
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                else context.startService(intent)
            } catch (error: RuntimeException) {
                pending = null
                throw error
            }
            return token
        }

        fun isRunning(token: String?): Boolean =
            token != null && pending == token && active?.token == token

        fun progress(token: String?, status: String, percent: Int?) {
            if (isRunning(token)) active?.update(status.take(240), percent?.coerceIn(0, 100))
        }

        fun stop(context: Context, token: String?) {
            if (token == null || token != pending) return
            pending = null
            context.stopService(Intent(context, OcfEditionDownloadService::class.java))
        }
    }
}
