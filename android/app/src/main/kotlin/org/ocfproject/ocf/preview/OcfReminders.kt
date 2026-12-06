package org.ocfproject.ocf.preview

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.util.TimeZone
import java.util.UUID

/** Local rolling queue. A receiver only acts on an already opted-in registration. */
internal class OcfReminders(private val context: Context) {
    private val store = context.getSharedPreferences("ocf-reminders-v1", Context.MODE_PRIVATE)
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)

    private fun OcfReminderEvent.json() = JSONObject()
        .put("id", id)
        .put("action", action)
        .put("epochMs", whenMs)
        .put("toneId", tone)
        .put("exact", exact)

    fun enabled() =
        (Build.VERSION.SDK_INT < 33 ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
            notifications.areNotificationsEnabled()

    private fun exactAllowed() = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()

    private data class State(
        val events: List<OcfReminderEvent> = emptyList(),
        val rules: List<OcfReminderRecurrence.Rule> = emptyList(),
        val consumed: Set<String> = emptySet(),
    )

    private fun read(): State = try {
        val json = JSONArray(store.getString(QUEUE, "[]"))
        val spec = JSONArray(store.getString(RULES, "[]"))
        val recent = JSONArray(store.getString(CONSUMED, "[]"))
        require(json.length() <= OcfReminderPlan.MAX_EVENTS && spec.length() <= 100 &&
            recent.length() <= OcfReminderRecurrence.MAX_CONSUMED)
        val events = (0 until json.length()).map { i ->
            val row = json.getJSONObject(i)
            OcfReminderPlan.event(row.getString("id"), row.getString("action"), row.getLong("epochMs"),
                row.getString("toneId"), row.getBoolean("exact"))
        }
        val rules = (0 until spec.length()).map { i ->
            val row = spec.getJSONObject(i)
            row.keys().asSequence().associateWith { row.get(it) }
        }
        State(
            events,
            OcfReminderRecurrence.decode(rules),
            (0 until recent.length()).map { recent.getString(it) }.toSet(),
        )
    } catch (_: Exception) {
        // Corruption must never lead to an unexpected notification.
        State()
    }

    private fun persist(state: State) {
        val array = JSONArray().apply { state.events.forEach { put(it.json()) } }
        val recurring = JSONArray().apply { state.rules.forEach { put(JSONObject(it.payload())) } }
        val recent = JSONArray(state.consumed.toList())
        check(store.edit().putString(QUEUE, array.toString())
            .putString(RULES, recurring.toString()).putString(CONSUMED, recent.toString()).commit()) {
            "Could not save the reminder schedule."
        }
    }

    fun status(): Map<String, Any?> {
        val now = System.currentTimeMillis()
        val state = read()
        val future = state.events.filter { it.whenMs > now }
        val permitted = enabled()
        return mapOf(
            "supported" to true,
            "recurrenceSupported" to true,
            "recurringRules" to state.rules.size,
            "notificationsEnabled" to permitted,
            "exactAlarmAllowed" to exactAllowed(),
            "scheduled" to if (permitted) future.size else 0,
            "queued" to future.size,
            "nextEpochMs" to if (permitted) future.minOfOrNull { it.whenMs } else null,
            "tones" to tones.keys.toList(),
            "blockedToneIds" to if (Build.VERSION.SDK_INT >= 26)
                tones.keys.filter { notifications.getNotificationChannel(OcfReminderPlan.channelId(it))?.importance == NotificationManager.IMPORTANCE_NONE }
                else emptyList(),
        )
    }

    fun replace(input: Any?, rulesInput: Any? = null): Map<String, Any?> {
        val now = System.currentTimeMillis()
        val decoded = OcfReminderPlan.decode(input, now)
        val rules = if (rulesInput == null) emptyList() else OcfReminderRecurrence.decode(rulesInput)
            .filter { it.enabled && it.cadence != "once" }
        check(enabled() || (decoded.isEmpty() && rules.isEmpty())) {
            "Allow OCF notifications in Android settings first."
        }
        val state = read()
        val timeZone = TimeZone.getDefault()
        val future = OcfReminderRecurrence.replenish(decoded, rules, state.consumed, now, timeZone, resetWalls = false)
        persist(State(future, rules, state.consumed))
        val exactScheduled = try {
            arm(future)
        } catch (problem: RuntimeException) {
            // A failed platform replacement must not leave newer rules
            // persisted after the Flutter settings revert the edit.
            persist(state)
            try { arm(state.events) } catch (_: RuntimeException) { /* Retry on next resume. */ }
            throw problem
        }
        val ids = future.map { it.id }.toSet()
        state.events.asSequence().filterNot { it.id in ids }.forEach { notifications.cancel(it.id, NOTIFICATION_ID) }
        return status() + mapOf(
            "exactScheduled" to exactScheduled,
            "inexactFallback" to future.count { it.exact } - exactScheduled,
            "skippedPast" to decoded.count { it.whenMs <= now },
        )
    }

    fun cancel() {
        persist(State(consumed = read().consumed))
        arm(emptyList())
        // Do not cancel the separate, potentially active media notification.
        if (Build.VERSION.SDK_INT >= 24) {
            notifications.activeNotifications
                .filter { it.id == NOTIFICATION_ID && it.tag != null }
                .forEach { notifications.cancel(it.tag, it.id) }
        }
    }

    /**
     * Keep at most two OS alarms: an exact candidate and the next ordinary
     * reminder. An earlier inexact reminder must not delay a precise dream tone.
     * Return the number of queued exact candidates eligible for exact rearming.
     */
    private fun arm(events: List<OcfReminderEvent>): Int {
        val normal = timer(false)
        val precise = timer(true)
        alarms.cancel(normal)
        alarms.cancel(precise)
        if (!enabled() || events.isEmpty()) return 0
        var useExact = exactAllowed()
        val (exact, ordinaryOnSuccess) = OcfReminderPlan.next(events, useExact)
        if (exact.isNotEmpty()) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, exact.minOf { it.whenMs }, precise)
            } catch (_: SecurityException) {
                // Android may revoke special access after our capability check.
                useExact = false
            }
        }
        val ordinary = if (useExact) ordinaryOnSuccess else events
        if (ordinary.isNotEmpty()) {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ordinary.minOf { it.whenMs }, normal)
        }
        return if (useExact) exact.size else 0
    }

    private fun timer(exact: Boolean): PendingIntent = PendingIntent.getBroadcast(
        context,
        if (exact) 2 else 1,
        Intent(context, OcfReminderReceiver::class.java).setAction(FIRE),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Re-arm after a dispatch, launch-independent reboot, or clock adjustment. */
    fun receive(deliver: Boolean, resetWalls: Boolean = false) {
        val now = System.currentTimeMillis()
        val state = read()
        val zone = TimeZone.getDefault()
        val dispatch = OcfReminderRecurrence.dispatch(state.events, state.rules, state.consumed,
            now, zone, deliver, resetWalls)
        val next = State(dispatch.future, state.rules, dispatch.consumed)
        // Commit before posting so a crash or another broadcast cannot replay.
        if (next != state) persist(next)
        arm(dispatch.future)
        if (enabled()) dispatch.due.forEach { post(it) }
    }

    private fun post(event: OcfReminderEvent) {
        val sound = tones.getValue(event.tone)
        val toneUri = if (sound == null) Settings.System.DEFAULT_NOTIFICATION_URI
            else Uri.Builder().scheme("android.resource").authority(context.packageName)
                .appendPath(context.resources.getResourceTypeName(sound))
                .appendPath(context.resources.getResourceEntryName(sound)).build()
        val channel = OcfReminderPlan.channelId(event.tone)
        val token = routeToken()
        val open = Intent(context, MainActivity::class.java)
            .setAction(OPEN)
            .setData(Uri.Builder().scheme("ocf-reminder").authority("tap").appendPath(event.id).build())
            .putExtra(EXTRA_ACTION, event.action)
            .putExtra(EXTRA_TOKEN, token)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(context, 0, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val title = when (event.action) {
            "affirmations" -> "Affirmations"
            "morning" -> "My Morning"
            "reality" -> "Reality check"
            else -> "Lucid dream reminder"
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            val audio = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            notifications.createNotificationChannel(
                NotificationChannel(channel, channelNames.getValue(event.tone), NotificationManager.IMPORTANCE_DEFAULT)
                    .apply { setSound(toneUri, audio); enableVibration(false) },
            )
            Notification.Builder(context, channel)
                .setTimeoutAfter(if (event.action == "dream") 60_000 else 30L * 60_000)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setSound(toneUri)
        }
        builder.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
        // No insistent flag, full-screen intent, audio loop, or dismissal gate.
        try {
            notifications.notify(event.id, NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Notification permission can be revoked while the receiver runs.
        }
    }

    fun postRestoreReviewReady() {
        if (!enabled()) return
        val open = Intent(context, MainActivity::class.java)
            .setAction(OPEN)
            .setData(Uri.parse("ocf-reminder://tap/restore-review"))
            .putExtra(EXTRA_ACTION, RESTORE_ACTION)
            .putExtra(EXTRA_TOKEN, routeToken())
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(context, RESTORE_ID, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            notifications.createNotificationChannel(
                NotificationChannel(RESTORE_CHANNEL, "Backup review", NotificationManager.IMPORTANCE_LOW),
            )
            Notification.Builder(context, RESTORE_CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }
        notifications.notify(RESTORE_ID, builder
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle("Backup ready to review")
            .setContentText("Open OCF to review before restoring.")
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .build())
    }

    fun clearRestoreReviewReady() = notifications.cancel(RESTORE_ID)

    private fun routeToken(): String {
        store.getString(ROUTE_TOKEN, null)?.let { return it }
        val token = UUID.randomUUID().toString()
        check(store.edit().putString(ROUTE_TOKEN, token).commit()) { "Could not configure the reminder link." }
        return token
    }

    fun openAction(intent: Intent?): String? {
        if (intent?.action != OPEN || intent.data?.scheme != "ocf-reminder" ||
            intent.data?.authority != "tap") return null
        return try {
            val token = store.getString(ROUTE_TOKEN, null) ?: return null
            if (intent.getStringExtra(EXTRA_TOKEN) != token) return null
            val action = intent.getStringExtra(EXTRA_ACTION)?.takeIf {
                OcfReminderPlan.actions.contains(it) ||
                    (it == RESTORE_ACTION && intent.data?.path == "/restore-review")
            }
            intent.removeExtra(EXTRA_ACTION)
            intent.removeExtra(EXTRA_TOKEN)
            action
        } catch (_: RuntimeException) {
            // The launcher activity may receive external intents. Ignore invalid extras.
            null
        }
    }

    companion object {
        private const val QUEUE = "queue"
        private const val RULES = "recurring-rules"
        private const val CONSUMED = "recent-consumed-ids"
        private const val NOTIFICATION_ID = 9721
        private const val RESTORE_ID = 9722
        private const val RESTORE_CHANNEL = "ocf-backup-review-v1"
        private const val RESTORE_ACTION = "restore-review"
        internal const val FIRE = "org.ocfproject.ocf.reminder.FIRE"
        private const val OPEN = "org.ocfproject.ocf.reminder.OPEN"
        private const val EXTRA_ACTION = "ocfReminderAction"
        private const val EXTRA_TOKEN = "ocfReminderToken"
        private const val ROUTE_TOKEN = "route-token"
        // Keep static resource references for release shrinking, but pass a
        // name-based URI so saved notification channels survive ID changes.
        private val tones = mapOf(
            OcfReminderPlan.DEFAULT_TONE to null,
            "soft-chime" to R.raw.ocf_soft_chime,
            "soft-bell" to R.raw.ocf_soft_bell,
        )
        private val channelNames = mapOf(
            OcfReminderPlan.DEFAULT_TONE to "OCF reminders · Device tone",
            "soft-chime" to "OCF reminders · Soft chime",
            "soft-bell" to "OCF reminders · Soft bell",
        )

    }
}

class OcfReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            when (intent.action) {
                OcfReminders.FIRE -> OcfReminders(context).receive(deliver = true)
                Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_MY_PACKAGE_REPLACED,
                AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED ->
                    OcfReminders(context).receive(deliver = false)
                Intent.ACTION_TIME_CHANGED,
                Intent.ACTION_TIMEZONE_CHANGED ->
                    OcfReminders(context).receive(deliver = false, resetWalls = true)
            }
        } catch (_: Exception) {
            // A disabled or invalid schedule must not crash the app or post a tone.
        }
    }
}
