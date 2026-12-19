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
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import java.util.UUID

/** Keeps the existing Dart transfer alive when its Activity is backgrounded.
 * Never starts a network request by itself and never restarts a stopped download. */
class OcfEditionDownloadService : Service() {
    private var generation: String? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var lastUpdate = 0L
    private val handler = Handler(Looper.getMainLooper())
    private val refresh = Runnable { refreshNotification() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val requested = intent?.getStringExtra("generation")
        if (requested == null || requested != leases.generation) {
            if (leases.generation == null) stopSelf(startId)
            return START_NOT_STICKY
        }
        generation = requested
        try {
            val initial = notification(leases.progress())
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIFICATION, initial, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(NOTIFICATION, initial)
            }
            if (wakeLock?.isHeld == true) wakeLock?.release()
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "ocf:offline-edition")
                .apply {
                    setReferenceCounted(false)
                    acquire(6 * 60 * 60 * 1000L)
                }
            active = this
        } catch (_: RuntimeException) {
            leases.clear(requested)
            stopSelf(startId)
        }
        return START_NOT_STICKY
    }

    private fun notification(items: List<OfficialDownloadLeases.Progress>): Notification {
        val first = items.first()
        val grouped = items.size > 1
        val appName = applicationInfo.loadLabel(packageManager)
        val notifications = getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            if (notifications.getNotificationChannel(CHANNEL) == null) {
                notifications.createNotificationChannel(
                    NotificationChannel(CHANNEL, appName, NotificationManager.IMPORTANCE_LOW),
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
        if (grouped) {
            val percentages = OcfNotificationText.downloadPercentFormat(this)
            val inbox = Notification.InboxStyle()
            for (item in items.take(6)) {
                val percent = item.percent?.let { " (${percentages.format(it / 100.0)})" }.orEmpty()
                val suffix = if (item.status == item.title) "" else ": ${item.status}"
                inbox.addLine("${item.title}$suffix$percent")
            }
            builder.setStyle(inbox).setNumber(items.size)
        }
        return builder.setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(if (grouped) appName else first.title)
            .setContentText(first.status)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(PendingIntent.getActivity(
                this, NOTIFICATION, returnToApp,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            ))
            .setProgress(100, if (grouped) 0 else first.percent ?: 0, grouped || first.percent == null)
            .build()
    }

    private fun update(immediate: Boolean = false) {
        handler.removeCallbacks(refresh)
        val wait = 750 - (SystemClock.elapsedRealtime() - lastUpdate)
        if (immediate || wait <= 0) refreshNotification()
        else handler.postDelayed(refresh, wait)
    }

    private fun refreshNotification() {
        if (active !== this || generation != leases.generation) return
        val items = leases.progress()
        if (items.isEmpty()) return
        lastUpdate = SystemClock.elapsedRealtime()
        runCatching {
            getSystemService(NotificationManager::class.java)
                .notify(NOTIFICATION, notification(items))
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        stopSelf(startId)
    }

    override fun onDestroy() {
        handler.removeCallbacks(refresh)
        if (wakeLock?.isHeld == true) wakeLock?.release()
        leases.clear(generation)
        if (active == null || active === this) {
            active = null
            stopForeground(STOP_FOREGROUND_REMOVE)
        }
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "ocf-offline-edition-download"
        private const val NOTIFICATION = 7491
        // The channel handler and all Service callbacks run on the main thread.
        private val leases = OfficialDownloadLeases()
        private var active: OcfEditionDownloadService? = null

        fun start(context: Context, title: String, status: String): String {
            val token = UUID.randomUUID().toString()
            val start = leases.add(token, title, status)
            if (!start.needsService) {
                if (active?.generation == start.generation) active?.update(immediate = true)
                return token
            }
            val intent = Intent(context, OcfEditionDownloadService::class.java)
                .putExtra("generation", start.generation)
            try {
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                else context.startService(intent)
            } catch (error: RuntimeException) {
                leases.clear(start.generation)
                throw error
            }
            return token
        }

        fun refreshLocalizedNotification() {
            active?.update(immediate = true)
        }

        fun isRunning(token: String?): Boolean =
            active != null && active?.generation == leases.generation && leases.contains(token)

        fun progress(token: String?, status: String, percent: Int?, title: String? = null) {
            if (token != null && leases.update(token, status, percent, title) && isRunning(token)) active?.update()
        }

        fun stop(context: Context, token: String?) {
            val before = leases.generation
            if (!leases.remove(token)) return
            if (leases.generation != null) {
                active?.update(immediate = true)
            } else if (active?.generation == before) {
                context.stopService(Intent(context, OcfEditionDownloadService::class.java))
            }
            // If start is still pending, its intent will stop itself unless a newer generation is pending.
        }
    }
}
