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
import android.os.Bundle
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
        .apply {
            realityType?.let { put("realityType", it) }
            realitySelection?.let {
                put("realityTypes", JSONArray(it.types))
                put("realityDelivery", it.delivery)
            }
        }

    private fun JSONObject.toPayload(): Map<String, Any> =
        keys().asSequence().associateWith { key ->
            val value = get(key)
            if (value is JSONArray) (0 until value.length()).map { index ->
                val item = value.get(index)
                if (item is JSONObject) item.toPayload() else item
            } else value
        }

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

    private fun bedtimeStateKey(value: String) = value.startsWith("bedtime:") ||
        value.startsWith("wall:bedtime:") || value.startsWith("bedtime-played:")

    private fun read(): State {
        val legacy = readState(QUEUE, RULES, CONSUMED, bedtime = false)
        val bedtime = readState(BED_QUEUE, BED_RULES, BED_CONSUMED, bedtime = true)
        return State(legacy.events + bedtime.events, legacy.rules + bedtime.rules, legacy.consumed + bedtime.consumed)
    }

    private fun readState(queue: String, ruleKey: String, consumedKey: String, bedtime: Boolean): State = try {
        val json = JSONArray(store.getString(queue, "[]"))
        val spec = JSONArray(store.getString(ruleKey, "[]"))
        val recent = JSONArray(store.getString(consumedKey, "[]"))
        require(json.length() <= OcfReminderPlan.MAX_EVENTS && spec.length() <= 100 &&
            recent.length() <= OcfReminderRecurrence.MAX_CONSUMED)
        val events = (0 until json.length()).map { i ->
            val row = json.getJSONObject(i)
            OcfReminderPlan.event(row.getString("id"), row.getString("action"), row.getLong("epochMs"),
                row.getString("toneId"), row.getBoolean("exact"),
                if (row.has("realityType")) row.getString("realityType") else null, row.toPayload())
        }
        val rules = (0 until spec.length()).map { i ->
            val row = spec.getJSONObject(i)
            row.toPayload()
        }
        State(
            events.filter { (it.action == "bedtime") == bedtime },
            OcfReminderRecurrence.decode(rules).filter { (it.action == "bedtime") == bedtime },
            (0 until recent.length()).map { recent.getString(it) }
                .filter { bedtimeStateKey(it) == bedtime }.toSet(),
        )
    } catch (_: Exception) {
        // Corruption must never lead to an unexpected notification.
        State()
    }

    private fun persist(state: State) {
        // A versioned key namespace prevents older apps from decoding any
        // bedtime state. Commit both logical partitions atomically.
        val writer = store.edit()
        fun write(queue: String, ruleKey: String, consumedKey: String, bedtime: Boolean) {
            val array = JSONArray().apply {
                state.events.filter { (it.action == "bedtime") == bedtime }.forEach { put(it.json()) }
            }
            val recurring = JSONArray().apply {
                state.rules.filter { (it.action == "bedtime") == bedtime }
                    .forEach { put(JSONObject(it.payload())) }
            }
            val recent = JSONArray(state.consumed.filter { bedtimeStateKey(it) == bedtime })
            writer.putString(queue, array.toString())
                .putString(ruleKey, recurring.toString()).putString(consumedKey, recent.toString())
        }
        write(QUEUE, RULES, CONSUMED, bedtime = false)
        write(BED_QUEUE, BED_RULES, BED_CONSUMED, bedtime = true)
        check(writer.commit()) {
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

    fun activeCustomToneId(): String? = read().rules.firstOrNull {
        it.action == "bedtime" && it.enabled && BedtimeCueDraft.isCustom(it.tone)
    }?.tone

    fun replace(input: Any?, rulesInput: Any? = null): Map<String, Any?> {
        val now = System.currentTimeMillis()
        val decoded = OcfReminderPlan.decode(input, now)
        val rules = if (rulesInput == null) emptyList() else OcfReminderRecurrence.decode(rulesInput)
            .filter { it.enabled && it.cadence != "once" }
        val customIds = (decoded.filter { it.action == "bedtime" }.map { it.tone } +
            rules.filter { it.action == "bedtime" }.map { it.tone }).filter(BedtimeCueDraft::isCustom).toSet()
        if (customIds.isNotEmpty()) {
            val selection = rules.singleOrNull { it.action == "bedtime" }?.tone
            require(selection != null && customIds == setOf(selection) && BedtimeCueDraft(context).available(selection)) {
                "Choose the bedtime sound again; it is no longer available."
            }
        }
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
        val oldReality = state.rules.firstOrNull { it.action == "reality" }
        val newReality = rules.firstOrNull { it.action == "reality" }
        if (oldReality?.realityType != newReality?.realityType ||
            oldReality?.realitySelection != newReality?.realitySelection ||
            oldReality?.customChecks != newReality?.customChecks ||
            (oldReality != null && newReality == null)) {
            // Previously dispatched cards are no longer in the queue. Remove just
            // our reality cards, including ones created by older app versions.
            notifications.activeNotifications
                .filter { it.id == NOTIFICATION_ID && it.tag != null &&
                    OcfReminderPlan.isRealityCard(
                        it.notification.extras?.getString(EXTRA_ACTION),
                        it.notification.extras?.getCharSequence(Notification.EXTRA_TITLE),
                    ) }
                .forEach { notifications.cancel(it.tag, it.id) }
        }
        if (state.rules.find { it.action == "bedtime" } != rules.find { it.action == "bedtime" }) {
            clearBedtimeCards()
        }
        return status() + mapOf(
            "exactScheduled" to exactScheduled,
            "inexactFallback" to future.count { it.exact } - exactScheduled,
            "skippedPast" to decoded.count { it.whenMs <= now },
        )
    }

    private fun clearBedtimeCards() {
        notifications.activeNotifications
            .filter { it.id == NOTIFICATION_ID && it.tag?.startsWith("bedtime:") == true }
            .forEach { notifications.cancel(it.tag, it.id) }
    }

    fun cancelBedtime() {
        // Leave legacy keys, alarm identities, and notification cards alone.
        check(store.edit().remove(BED_QUEUE).remove(BED_RULES).commit()) {
            "Could not turn off bedtime cues."
        }
        alarms.cancel(timer(3, FIRE_BEDTIME))
        clearBedtimeCards()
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
     * Keep separate OS alarms for an exact candidate, the next ordinary
     * reminder, and the next bedtime cue (no idle bypass). An earlier inexact reminder must not delay a precise dream tone.
     * Return the number of queued exact candidates eligible for exact rearming.
     */
    private fun arm(events: List<OcfReminderEvent>): Int {
        val normal = timer(1, FIRE)
        val precise = timer(2, FIRE)
        val bedtime = timer(3, FIRE_BEDTIME)
        alarms.cancel(normal)
        alarms.cancel(precise)
        alarms.cancel(bedtime)
        if (!enabled() || events.isEmpty()) return 0
        var useExact = exactAllowed()
        events.filter { it.action == "bedtime" }.minOfOrNull { it.whenMs }?.let {
            alarms.set(AlarmManager.RTC_WAKEUP, it, bedtime)
        }
        val daytime = events.filterNot { it.action == "bedtime" }
        val (exact, ordinaryOnSuccess) = OcfReminderPlan.next(daytime, useExact)
        if (exact.isNotEmpty()) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, exact.minOf { it.whenMs }, precise)
            } catch (_: SecurityException) {
                // Android may revoke special access after our capability check.
                useExact = false
            }
        }
        val ordinary = if (useExact) ordinaryOnSuccess else daytime
        if (ordinary.isNotEmpty()) {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ordinary.minOf { it.whenMs }, normal)
        }
        return if (useExact) exact.size else 0
    }

    private fun timer(request: Int, action: String): PendingIntent = PendingIntent.getBroadcast(
        context,
        request,
        Intent(context, OcfReminderReceiver::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Re-arm after a dispatch, launch-independent reboot, or clock adjustment. */
    fun receive(deliver: Boolean, resetWalls: Boolean = false, bedtimeReceiver: Boolean = false) {
        val now = System.currentTimeMillis()
        val state = read()
        val zone = TimeZone.getDefault()
        val dispatch = OcfReminderRecurrence.dispatch(state.events, state.rules, state.consumed,
            now, zone, deliver && enabled(), resetWalls, bedtimeReceiver)
        val next = State(dispatch.future, state.rules, dispatch.consumed)
        // Commit before posting so a crash or another broadcast cannot replay.
        if (next != state) persist(next)
        arm(dispatch.future)
        if (enabled()) dispatch.due.forEach { event ->
            val custom = if (event.action == "reality") {
                val ruleId = event.id.substringBeforeLast(':', event.id)
                state.rules.firstOrNull { it.action == "reality" && it.id == ruleId }?.customChecks.orEmpty()
            } else emptyMap()
            post(event, custom)
        }
    }

    private val realityCopyResources = mapOf(
        "standard" to (R.string.ocf_reminder_reality_standard_label to R.string.ocf_reminder_reality_standard_prompt),
        "fingerThroughPalm" to (R.string.ocf_reminder_reality_finger_through_palm_label to R.string.ocf_reminder_reality_finger_through_palm_prompt),
        "stretchFinger" to (R.string.ocf_reminder_reality_stretch_finger_label to R.string.ocf_reminder_reality_stretch_finger_prompt),
        "pinchNose" to (R.string.ocf_reminder_reality_pinch_nose_label to R.string.ocf_reminder_reality_pinch_nose_prompt),
        "checkTime" to (R.string.ocf_reminder_reality_check_time_label to R.string.ocf_reminder_reality_check_time_prompt),
        "simpleMath" to (R.string.ocf_reminder_reality_simple_math_label to R.string.ocf_reminder_reality_simple_math_prompt),
        "mentalFlight" to (R.string.ocf_reminder_reality_mental_flight_label to R.string.ocf_reminder_reality_mental_flight_prompt),
        "checkReflection" to (R.string.ocf_reminder_reality_check_reflection_label to R.string.ocf_reminder_reality_check_reflection_prompt),
        "readTwice" to (R.string.ocf_reminder_reality_read_twice_label to R.string.ocf_reminder_reality_read_twice_prompt),
        "countFingers" to (R.string.ocf_reminder_reality_count_fingers_label to R.string.ocf_reminder_reality_count_fingers_prompt),
        "personalTotem" to (R.string.ocf_reminder_reality_personal_totem_label to R.string.ocf_reminder_reality_personal_totem_prompt),
        "traceSteps" to (R.string.ocf_reminder_reality_trace_steps_label to R.string.ocf_reminder_reality_trace_steps_prompt),
    )

    private fun realityCopy(text: Context): OcfReminderPlan.RealityCopy = OcfReminderPlan.RealityCopy(
        prompt = { id -> text.getString(realityCopyResources.getValue(id).second) },
        label = { id -> text.getString(realityCopyResources.getValue(id).first) },
        countSummary = { count ->
            text.resources.getQuantityString(R.plurals.ocf_reminder_reality_count, count, count)
        },
        customLine = { title, prompt -> text.getString(R.string.ocf_reminder_reality_custom_line, title, prompt) },
        missingCustom = { text.getString(R.string.ocf_reminder_reality_missing_custom) },
    )

    private fun post(event: OcfReminderEvent, custom: Map<String, OcfReminderPlan.CustomCheck>) {
        val customCue = event.action == "bedtime" && BedtimeCueDraft.isCustom(event.tone)
        // Never substitute a louder system sound when the custom clip is missing.
        if (customCue && (activeCustomToneId() != event.tone || !BedtimeCueDraft(context).available(event.tone))) return
        val sound = if (customCue) null else tones.getValue(event.tone)
        val toneUri = if (customCue) BedtimeCueSoundProvider.soundUri(context)
            else if (sound == null) Settings.System.DEFAULT_NOTIFICATION_URI
            else Uri.Builder().scheme("android.resource").authority(context.packageName)
                .appendPath(context.resources.getResourceTypeName(sound))
                .appendPath(context.resources.getResourceEntryName(sound)).build()
        val bedtime = event.action == "bedtime"
        val channel = if (customCue) "ocf-bedtime-v1-custom"
            else if (bedtime) "ocf-bedtime-v1-${event.tone}" else OcfReminderPlan.channelId(event.tone)
        val token = routeToken()
        val open = Intent(context, MainActivity::class.java)
            .setAction(OPEN)
            .setData(Uri.Builder().scheme("ocf-reminder").authority("tap").appendPath(event.id).build())
            .putExtra(EXTRA_ACTION, event.action)
            .putExtra(EXTRA_TOKEN, token)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(context, 0, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val text = OcfNotificationText.forApp(context)
        val title = when (event.action) {
            "affirmations" -> text.getString(R.string.ocf_reminder_affirmations)
            "morning" -> text.getString(R.string.ocf_reminder_morning)
            "reality" -> text.getString(R.string.ocf_reminder_reality)
            "bedtime" -> text.getString(R.string.ocf_reminder_bedtime)
            else -> text.getString(R.string.ocf_reminder_dream)
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            val audio = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            notifications.createNotificationChannel(
                NotificationChannel(
                    channel,
                    if (bedtime) text.getString(R.string.ocf_reminder_channel_bedtime,
                        text.getString(toneLabelResource(event.tone)))
                    else text.getString(channelNames.getValue(event.tone)),
                    NotificationManager.IMPORTANCE_DEFAULT,
                )
                    .apply { setSound(toneUri, audio); enableVibration(false) },
            )
            Notification.Builder(context, channel)
                .setTimeoutAfter(if (event.action == "dream" || bedtime) 60_000 else 30L * 60_000)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setSound(toneUri)
        }
        builder.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            // A stable action marker, not display text, identifies new cards.
            .addExtras(Bundle().apply { putString(EXTRA_ACTION, event.action) })
            .setContentTitle(title)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(if (bedtime) Notification.VISIBILITY_SECRET else Notification.VISIBILITY_PRIVATE)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
        if (event.action == "reality") {
            val notice = OcfReminderPlan.realityNotice(event, realityCopy(text), custom)
            val publicBuilder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, channel)
                else @Suppress("DEPRECATION") Notification.Builder(context)
            val publicNotice = publicBuilder
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(text.getString(R.string.ocf_reminder_reality))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .build()
            builder.setContentText(notice.summary)
                .setStyle(Notification.BigTextStyle().bigText(notice.expanded))
                .setPublicVersion(publicNotice)
        }
        // No insistent flag, full-screen intent, audio loop, or dismissal gate.
        try {
            notifications.notify(event.id, NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Notification permission can be revoked while the receiver runs.
        }
    }

    fun postRestoreReviewReady() {
        if (!enabled()) return
        val text = OcfNotificationText.forApp(context)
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
                NotificationChannel(RESTORE_CHANNEL, text.getString(R.string.ocf_reminder_backup_channel), NotificationManager.IMPORTANCE_LOW),
            )
            Notification.Builder(context, RESTORE_CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }
        notifications.notify(RESTORE_ID, builder
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle(text.getString(R.string.ocf_reminder_backup_title))
            .setContentText(text.getString(R.string.ocf_reminder_backup_body))
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .build())
    }

    fun postBackupSaved(name: String, provider: String?) {
        if (!enabled() || !validBackupName(name) || (provider != null && !validBackupProvider(provider))) return
        val text = OcfNotificationText.forApp(context)
        val title = text.getString(R.string.ocf_backup_complete_title)
        val destination = provider ?: text.getString(R.string.ocf_backup_selected_location)
        val detail = text.getString(R.string.ocf_backup_complete_location, name, destination)
        val open = Intent(context, MainActivity::class.java)
            .setAction(OPEN)
            .setData(Uri.parse("ocf-reminder://tap/backup-complete"))
            .putExtra(EXTRA_ACTION, BACKUP_COMPLETE_ACTION)
            .putExtra(EXTRA_BACKUP_NAME, name)
            .apply { if (provider != null) putExtra(EXTRA_BACKUP_PROVIDER, provider) }
            .putExtra(EXTRA_TOKEN, routeToken())
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(context, BACKUP_COMPLETE_ID, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        fun builder(): Notification.Builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, BACKUP_COMPLETE_CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }
        if (Build.VERSION.SDK_INT >= 26) {
            notifications.createNotificationChannel(NotificationChannel(
                BACKUP_COMPLETE_CHANNEL, text.getString(R.string.ocf_backup_complete_channel),
                NotificationManager.IMPORTANCE_LOW,
            ))
        }
        val publicNotice = builder()
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle(title)
            .build()
        notifications.notify(BACKUP_COMPLETE_ID, builder()
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle(title)
            .setContentText(detail)
            .setStyle(Notification.BigTextStyle().bigText(detail))
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(publicNotice)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .build())
    }

    private fun validBackupName(value: String) =
        value.length in 1..255 && value.endsWith(".ocfbackup", ignoreCase = true) &&
            value.none { it.isISOControl() || it == '/' || it == '\\' }

    private fun validBackupProvider(value: String) =
        value.isNotBlank() && value.length <= 100 && value.none { it.isISOControl() }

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
            val requested = intent.getStringExtra(EXTRA_ACTION)
            val action = if (requested == BACKUP_COMPLETE_ACTION && intent.data?.path == "/backup-complete") {
                // A verified save's immutable, token-protected PendingIntent outlives
                // the Flutter process. Carry only the checked display name and safe
                // provider label; never a document URI, path, or access grant.
                val name = intent.getStringExtra(EXTRA_BACKUP_NAME)
                val provider = intent.getStringExtra(EXTRA_BACKUP_PROVIDER)
                if (name == null || !validBackupName(name) ||
                    (intent.hasExtra(EXTRA_BACKUP_PROVIDER) && (provider == null || !validBackupProvider(provider)))) null
                else BACKUP_COMPLETE_ACTION + ":" + JSONObject()
                    .put("name", name).put("location", provider ?: JSONObject.NULL).toString()
            } else requested?.takeIf {
                OcfReminderPlan.actions.contains(it) ||
                    (it == RESTORE_ACTION && intent.data?.path == "/restore-review")
            }
            intent.removeExtra(EXTRA_ACTION)
            intent.removeExtra(EXTRA_TOKEN)
            intent.removeExtra(EXTRA_BACKUP_NAME)
            intent.removeExtra(EXTRA_BACKUP_PROVIDER)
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
        private const val BED_QUEUE = "bedtime-v1-queue"
        private const val BED_RULES = "bedtime-v1-rules"
        private const val BED_CONSUMED = "bedtime-v1-consumed"
        private const val NOTIFICATION_ID = 9721
        private const val RESTORE_ID = 9722
        private const val BACKUP_COMPLETE_ID = 68319
        private const val BACKUP_COMPLETE_CHANNEL = "ocf-backup-complete-v1"
        private const val RESTORE_CHANNEL = "ocf-backup-review-v1"
        private const val RESTORE_ACTION = "restore-review"
        private const val BACKUP_COMPLETE_ACTION = "backup-complete"
        private const val EXTRA_BACKUP_NAME = "ocfBackupName"
        private const val EXTRA_BACKUP_PROVIDER = "ocfBackupProvider"
        internal fun previewResource(tone: String?) =
            tone?.takeIf { it in OcfReminderPlan.gentleTones }?.let(tones::get)

        private fun toneLabelResource(tone: String) =
            if (tone == "soft-bell") R.string.ocf_reminder_tone_bell else R.string.ocf_reminder_tone_chime
        internal const val FIRE_BEDTIME = "org.ocfproject.ocf.reminder.FIRE_BEDTIME"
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
            OcfReminderPlan.DEFAULT_TONE to R.string.ocf_reminder_channel_device,
            "soft-chime" to R.string.ocf_reminder_channel_chime,
            "soft-bell" to R.string.ocf_reminder_channel_bell,
        )

    }
}

class OcfReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            when (intent.action) {
                OcfReminders.FIRE_BEDTIME -> OcfReminders(context).receive(deliver = true, bedtimeReceiver = true)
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
