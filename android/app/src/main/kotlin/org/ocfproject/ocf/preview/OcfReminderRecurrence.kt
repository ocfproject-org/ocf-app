package org.ocfproject.ocf.preview

import java.util.Calendar
import java.util.GregorianCalendar
import java.util.TimeZone

/** Rolling native mirror of the local-wall-clock Dart reminder contract. */
internal object OcfReminderRecurrence {
    private const val MIN_GAP_MINUTES = 15
    private const val MOD = 2147483647L
    const val MAX_CONSUMED = 1024
    private val idPattern = Regex("[a-zA-Z0-9_-]{1,64}")

    data class Rule(
        val id: String,
        val enabled: Boolean,
        val action: String,
        val cadence: String,
        val tone: String,
        val minute: Int? = null,
        val start: Int? = null,
        val end: Int? = null,
        val count: Int? = null,
        val once: Long? = null,
    ) {
        fun payload(): Map<String, Any> = buildMap {
            put("schema", 1)
            put("id", id)
            put("enabled", enabled)
            put("action", action)
            put("cadence", cadence)
            put("toneId", tone)
            minute?.let { put("minuteOfDay", it) }
            start?.let { put("startMinute", it) }
            end?.let { put("endMinute", it) }
            count?.let { put("checksPerDay", it) }
            once?.let { put("onceEpochMs", it) }
        }
    }

    fun decode(input: Any?): List<Rule> {
        val rows = input as? List<*> ?: throw IllegalArgumentException("Expected a reminder rule list.")
        require(rows.size <= 100) { "Too many reminder rules." }
        val seen = mutableSetOf<String>()
        return rows.map { value ->
            val row = value as? Map<*, *> ?: throw IllegalArgumentException("Invalid reminder rule.")
            val cadence = row["cadence"] as? String ?: throw IllegalArgumentException("Invalid reminder cadence.")
            val expected = setOf("schema", "id", "enabled", "action", "cadence") +
                (if (row.containsKey("toneId")) setOf("toneId") else emptySet()) + when (cadence) {
                    "daily" -> setOf("minuteOfDay")
                    "hourly" -> setOf("startMinute", "endMinute")
                    "random" -> setOf("startMinute", "endMinute", "checksPerDay")
                    "once" -> setOf("onceEpochMs")
                    else -> throw IllegalArgumentException("Invalid reminder cadence.")
                }
            require(row.keys == expected && row["schema"] == 1) { "Invalid reminder rule fields." }
            val id = (row["id"] as? String)?.takeIf(idPattern::matches)
                ?: throw IllegalArgumentException("Invalid reminder rule ID.")
            require(seen.add(id)) { "Duplicate reminder rule ID." }
            val enabled = row["enabled"] as? Boolean ?: throw IllegalArgumentException("Invalid reminder state.")
            val action = row["action"] as? String ?: throw IllegalArgumentException("Invalid reminder destination.")
            val tone = if (row.containsKey("toneId")) {
                (row["toneId"] as? String)?.takeIf(OcfReminderPlan.tones::contains)
                    ?: throw IllegalArgumentException("Invalid reminder tone.")
            } else OcfReminderPlan.DEFAULT_TONE
            fun int(key: String) = row[key] as? Int ?: throw IllegalArgumentException("Invalid reminder time.")
            when (cadence) {
                "daily" -> {
                    require(action == "affirmations" || action == "morning") { "Invalid daily reminder destination." }
                    val minute = int("minuteOfDay")
                    require(minute in 0..1439) { "Invalid daily time." }
                    Rule(id, enabled, action, cadence, tone, minute = minute)
                }
                "hourly", "random" -> {
                    require(action == "reality") { "Invalid reality-check destination." }
                    val start = int("startMinute")
                    val end = int("endMinute")
                    require(start in 0..1439 && end in (start + MIN_GAP_MINUTES)..1440) { "Invalid reality-check window." }
                    val count = if (cadence == "random") int("checksPerDay").also {
                        require(it in 1..12 && it <= (end - start) / MIN_GAP_MINUTES) { "Invalid check count." }
                    } else null
                    Rule(id, enabled, action, cadence, tone, start = start, end = end, count = count)
                }
                else -> {
                    // The explicit dated event carries the chosen exact/inexact mode.
                    val epoch = when (val once = row["onceEpochMs"]) {
                        is Long -> once
                        is Int -> once.toLong()
                        else -> throw IllegalArgumentException("Invalid dream reminder date.")
                    }
                    require(action == "dream" && row.containsKey("toneId") && epoch in 1..8640000000000000L) {
                        "Invalid dream reminder."
                    }
                    Rule(id, enabled, action, cadence, tone, once = epoch)
                }
            }
        }
    }

    /** Plan today's remainder and the next two calendar days. */
    fun plan(
        rules: List<Rule>,
        now: Long,
        timeZone: TimeZone,
    ): List<OcfReminderEvent> {
        val candidates = mutableListOf<OcfReminderEvent>()
        val day = GregorianCalendar(timeZone).apply {
            timeInMillis = now
            // Noon is less likely than midnight to be skipped by a zone transition.
            set(Calendar.HOUR_OF_DAY, 12)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        repeat(3) {
            val year = day.get(Calendar.YEAR)
            val month = day.get(Calendar.MONTH)
            val date = day.get(Calendar.DAY_OF_MONTH)
            for (rule in rules) {
                if (!rule.enabled || rule.cadence == "once") continue
                val minutes = when (rule.cadence) {
                    "daily" -> listOf(rule.minute!!)
                    "hourly" -> (rule.start!! until rule.end!! step 60).toList()
                    else -> randomMinutes(rule, year, month + 1, date)
                }
                for (minute in minutes) {
                    val calendar = GregorianCalendar(timeZone).apply {
                        clear()
                        isLenient = false
                        set(year, month, date, minute / 60, minute % 60, 0)
                    }
                    // Skip nonexistent spring-forward times. Calendar resolves
                    // a repeated fall-back wall minute to a single instant.
                    val epoch = try { calendar.timeInMillis } catch (_: IllegalArgumentException) { continue }
                    if (epoch > now) candidates += OcfReminderEvent("${rule.id}:$epoch", rule.action, epoch, rule.tone, false)
                }
            }
            day.add(Calendar.DAY_OF_MONTH, 1)
        }
        return candidates.sortedWith(compareBy<OcfReminderEvent> { it.whenMs }.thenBy { it.id })
    }

    private fun randomMinutes(rule: Rule, year: Int, month: Int, date: Int): List<Int> {
        var state = (year * 10000L + month * 100L + date) and MOD
        for (unit in rule.id) state = (state * 31 + unit.code) and MOD
        val gap = MIN_GAP_MINUTES - 1
        val count = rule.count!!
        val available = rule.end!! - rule.start!! - gap * (count - 1)
        val picks = mutableSetOf<Int>()
        for (j in available - count until available) {
            state = (state * 48271L + 1) % MOD
            val pick = (state % (j + 1)).toInt()
            if (!picks.add(pick)) picks.add(j)
        }
        return picks.sorted().mapIndexed { i, minute -> rule.start + minute + i * gap }
    }

    fun replenish(
        queued: List<OcfReminderEvent>,
        recurring: List<Rule>,
        consumed: Set<String>,
        now: Long,
        timeZone: TimeZone,
        resetWalls: Boolean,
    ): List<OcfReminderEvent> {
        // Explicit one-shot times never shift. During ordinary dispatch keep
        // Flutter's existing translations of an ambiguous wall time.
        val eligible = queued.filter { it.whenMs > now && (!resetWalls || it.action == "dream") }
        val existingWallSlots = eligible.mapNotNull { event ->
            if (event.action == "dream") null else wallSlot(event, timeZone)
        }.toSet()
        val filled = plan(recurring, now, timeZone).filterNot { wallSlot(it, timeZone) in existingWallSlots }
        val all = (eligible + filled)
            .filterNot { it.id in consumed || (it.action != "dream" && wallSlot(it, timeZone) in consumed) }
            .distinctBy { it.id }
            .sortedWith(compareBy<OcfReminderEvent> { it.whenMs }.thenBy { it.id })
            .distinctBy { it.action to it.whenMs }
        // Preserve explicit one-shot alarms even under an overly dense recurring plan.
        val dream = all.filter { it.action == "dream" }.take(OcfReminderPlan.MAX_EVENTS)
        val ordinary = all.filter { it.action != "dream" }.take(OcfReminderPlan.MAX_EVENTS - dream.size)
        return (dream + ordinary).sortedWith(compareBy<OcfReminderEvent> { it.whenMs }.thenBy { it.id })
    }

    data class Dispatch(
        val due: List<OcfReminderEvent>,
        val future: List<OcfReminderEvent>,
        val consumed: Set<String>,
    )

    /** Calculate the persisted next state before a receiver may post anything. */
    fun dispatch(
        queued: List<OcfReminderEvent>,
        rules: List<Rule>,
        consumed: Set<String>,
        now: Long,
        zone: TimeZone,
        deliver: Boolean,
        resetWalls: Boolean,
    ): Dispatch {
        val visited = consumed.toMutableSet()
        val enabledReality = rules.filter { it.enabled && it.action == "reality" }.associateBy { it.id }
        val wallMinute by lazy {
            GregorianCalendar(zone).apply { timeInMillis = now }.run {
                get(Calendar.HOUR_OF_DAY) * 60 + get(Calendar.MINUTE)
            }
        }
        fun insideRealityWindow(event: OcfReminderEvent): Boolean {
            // Legacy finite plans have no rule snapshot. Rolling plans must
            // still honor the selected local window when Android delays delivery.
            if (event.action != "reality" || rules.isEmpty()) return true
            val rule = enabledReality[event.id.substringBeforeLast(':', event.id)] ?: return false
            val start = rule.start ?: return false
            val end = rule.end ?: return false
            return wallMinute in start until end
        }
        val due = queued.filter { it.whenMs <= now }.filter { event ->
            // Duplicate broadcasts and clock moves back to a delivered minute
            // must not replay a tone. During reconciliation never label an
            // old occurrence using the newly selected time zone.
            val unseen = visited.add(event.id)
            val newWall = !deliver || event.action == "dream" || visited.add(wallSlot(event, zone))
            unseen && newWall && deliver &&
                OcfReminderPlan.shouldDeliver(event, now) && insideRealityWindow(event)
        }
        val retain = visited.toList().takeLast(MAX_CONSUMED).toSet()
        return Dispatch(due, replenish(queued, rules, retain, now, zone, resetWalls), retain)
    }

    fun wallSlot(event: OcfReminderEvent, timeZone: TimeZone): String {
        val instant = GregorianCalendar(timeZone).apply { timeInMillis = event.whenMs }
        val rule = event.id.substringBeforeLast(':', event.id)
        return "wall:$rule:${instant.get(Calendar.YEAR)}-${instant.get(Calendar.MONTH)}-${instant.get(Calendar.DAY_OF_MONTH)}:" +
            "${instant.get(Calendar.HOUR_OF_DAY) * 60 + instant.get(Calendar.MINUTE)}"
    }
}
