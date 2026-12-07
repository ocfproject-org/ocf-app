package org.ocfproject.ocf.preview

import java.util.Calendar
import java.util.GregorianCalendar
import java.util.TimeZone

private fun fixtureRealityCopy(path: String): OcfReminderPlan.RealityCopy {
    val root = javax.xml.parsers.DocumentBuilderFactory.newInstance().newDocumentBuilder()
        .parse(java.io.File(path)).documentElement
    val strings = root.getElementsByTagName("string")
    val resource = (0 until strings.length).associate { i ->
        val row = strings.item(i) as org.w3c.dom.Element
        row.getAttribute("name") to row.textContent.replace("\\'", "'")
    }
    val count = root.getElementsByTagName("item").item(0).textContent
    fun lookup(id: String, suffix: String): String {
        val key = id.replace(Regex("[A-Z]")) { "_${it.value.lowercase()}" }
        return resource.getValue("ocf_reminder_reality_${key}_$suffix")
    }
    return OcfReminderPlan.RealityCopy(
        prompt = { lookup(it, "prompt") },
        label = { lookup(it, "label") },
        countSummary = { String.format(java.util.Locale.ROOT, count, it) },
        customLine = { title, prompt ->
            String.format(java.util.Locale.ROOT, resource.getValue("ocf_reminder_reality_custom_line"), title, prompt)
        },
        missingCustom = { resource.getValue("ocf_reminder_reality_missing_custom") },
    )
}

fun main() {
    val copy = fixtureRealityCopy("android/app/src/main/res/values/ocf_reminders.xml")
    val spanish = fixtureRealityCopy("localization/android-reminders-draft/es.xml")
    val portuguese = fixtureRealityCopy("localization/android-reminders-draft/pt-BR.xml")
    check(OcfReminderPlan.isRealityCard("reality", "Prueba de realidad"))
    check(OcfReminderPlan.isRealityCard(null, "Reality check"))
    check(!OcfReminderPlan.isRealityCard("bedtime", "Reality check"))
    check(!OcfReminderPlan.isRealityCard(null, "My Morning"))

    val now = 1_800_000_000_000L
    fun row(
        at: Long = now + 10_000,
        action: String = "reality",
        exact: Boolean = false,
        tone: String = "soft-chime",
        id: String = "rule-alpha:$at",
    ) = mapOf("id" to id, "action" to action, "epochMs" to at, "toneId" to tone, "exact" to exact)

    fun rejects(body: () -> Unit) {
        check(runCatching(body).exceptionOrNull() is IllegalArgumentException)
    }
    val normal = row()
    val dream = row(now + 11_000, "dream", true, "soft-bell")
    val accepted = OcfReminderPlan.decode(listOf(normal, dream), now)
    check(accepted.size == 2 && accepted[0].id == "rule-alpha:${now + 10_000}")
    check(OcfReminderPlan.next(accepted, true) == (listOf(accepted[1]) to listOf(accepted[0])))
    check(OcfReminderPlan.next(accepted, false) == (emptyList<OcfReminderEvent>() to accepted))
    check(OcfReminderPlan.decode(emptyList<Any>(), now).isEmpty())
    rejects { OcfReminderPlan.decode(listOf(normal, normal), now) }
    rejects { OcfReminderPlan.decode(listOf(normal, row(exact = true)), now) }
    rejects { OcfReminderPlan.decode(listOf(row(tone = "external")), now) }
    rejects { OcfReminderPlan.decode(listOf(row(action = "arbitrary-route")), now) }
    rejects { OcfReminderPlan.decode(listOf(row(at = now + 61L * 24 * 60 * 60 * 1000)), now) }
    rejects { OcfReminderPlan.decode(listOf(normal + ("privateText" to "never recorded")), now) }
    rejects { OcfReminderPlan.decode(List(513) { row(id = "rule-$it") }, now) }
    check(!OcfReminderPlan.shouldDeliver(accepted[1], now))
    check(OcfReminderPlan.shouldDeliver(accepted[1], now + 11_000))
    check(!OcfReminderPlan.shouldDeliver(accepted[1], now + 11_000 + 16L * 60 * 1000))
    check(OcfReminderPlan.shouldDeliver(accepted[0], now + 10_000 + 16L * 60 * 1000))
    check(!OcfReminderPlan.shouldDeliver(accepted[0], now + 10_000 + 31L * 60 * 1000))
    check(OcfReminderPlan.tones.map(OcfReminderPlan::channelId).toSet() == setOf(
        "ocf-practice-v1-device",
        "ocf-practice-v1-soft-chime",
        "ocf-practice-v1-soft-bell",
    ))
    rejects { OcfReminderPlan.channelId("external") }
    println("PASS reminder tones have distinct versioned Android channel IDs")
    println("PASS native reminder limits, scoped actions, stable IDs, exact fallback, and expiry")

    val typed = OcfReminderPlan.decode(listOf(normal + ("realityType" to "readTwice")), now).single()
    check(typed.id == accepted[0].id && typed.realityType == "readTwice")
    check(copy.prompt(checkNotNull(typed.realityType)) ==
        "Read a short line. Look away, then reread it. Did anything change?")
    listOf("fingerThroughPalm", "stretchFinger", "pinchNose", "mentalFlight", "personalTotem").forEach { id ->
        val event = OcfReminderPlan.decode(listOf(normal + ("realityType" to id)), now).single()
        check(event.id == accepted[0].id && event.realityType == id)
        check(copy.prompt(checkNotNull(event.realityType)) != copy.prompt("standard"))
    }
    val fallback = OcfReminderPlan.decode(listOf(normal + ("realityType" to "unknown")), now).single()
    check(fallback == accepted[0] && OcfReminderPlan.realityNotice(fallback, copy).summary ==
        "Am I dreaming? Pause and notice what is happening around you.")
    rejects { OcfReminderPlan.decode(listOf(dream + ("realityType" to "readTwice")), now) }
    rejects { OcfReminderPlan.decode(listOf(normal + ("realityType" to 7)), now) }
    println("PASS selected built-in notification text and legacy or unknown-type fallback")

    val candidates = listOf("standard", "readTwice", "countFingers", "personalTotem")
    fun select(mode: String) = mapOf("realityTypes" to candidates, "realityDelivery" to mode)
    val multiple = OcfReminderPlan.decode(listOf(normal + select("together")), now).single()
    check(OcfReminderPlan.realityNotice(multiple, copy) == OcfReminderPlan.RealityNotice(
        "4 checks · Expand to see them", "Ask and observe • Read twice • Count your fingers • Personal totem",
    ))
    check(OcfReminderPlan.realityNotice(typed, copy).expanded == OcfReminderPlan.realityNotice(typed, copy).summary)
    for ((mode, count) in listOf("shuffleTwo" to 2, "shuffleThree" to 3)) {
        val combinations = (1..32).map { offset ->
            val at = now + offset * 1800_000L
            val chosen = OcfReminderPlan.decode(listOf(row(at) + select(mode)), now).single()
            val actual = OcfReminderPlan.realityNotice(chosen, copy)
            check(actual == OcfReminderPlan.realityNotice(chosen, copy))
            check(actual.expanded.split(" • ").toSet().size == count)
            check(actual.summary.startsWith("$count checks"))
            check(chosen.realitySelection!!.shown(chosen).all { it in candidates })
            actual.expanded.split(" • ").toSet()
        }.toSet()
        check(combinations.size > 1)
    }
    rejects { OcfReminderPlan.decode(listOf(dream + select("together")), now) }
    rejects { OcfReminderPlan.decode(listOf(normal + select("shuffleThree") + ("realityTypes" to listOf("standard", "readTwice"))), now) }
    rejects { OcfReminderPlan.decode(listOf(normal + select("together") + ("realityTypes" to listOf("standard", "standard"))), now) }
    rejects { OcfReminderPlan.decode(listOf(normal + select("together") + ("realityTypes" to listOf("standard", "arbitraryText"))), now) }
    val multiRule = OcfReminderRecurrence.decode(listOf(mapOf(
        "schema" to 1, "id" to "reality", "enabled" to true, "action" to "reality", "cadence" to "hourly",
        "startMinute" to 480, "endMinute" to 1260,
    ) + select("shuffleThree"))).single()
    check(OcfReminderRecurrence.decode(listOf(multiRule.payload())).single() == multiRule)
    val zone = TimeZone.getTimeZone("UTC")
    val recurring = OcfReminderRecurrence.plan(listOf(multiRule), now, zone)
    check(recurring.isNotEmpty() && recurring.all { it.realitySelection == multiRule.realitySelection })
    val refill = OcfReminderRecurrence.replenish(recurring, listOf(multiRule), emptySet(), now, zone, false)
    check(recurring.map { OcfReminderPlan.realityNotice(it, copy) } == refill.map { OcfReminderPlan.realityNotice(it, copy) })
    println("PASS native daytime expanded text, distinct shuffled counts, validation and recurrence persistence")
    checkRecurrence(copy, spanish, portuguese)

}

private fun checkRecurrence(copy: OcfReminderPlan.RealityCopy, spanish: OcfReminderPlan.RealityCopy, portuguese: OcfReminderPlan.RealityCopy) {
    val ny = TimeZone.getTimeZone("America/New_York")
    val la = TimeZone.getTimeZone("America/Los_Angeles")
    fun epoch(year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0, zone: TimeZone = ny) =
        GregorianCalendar(zone).apply { clear(); set(year, month - 1, day, hour, minute, 0) }.timeInMillis
    fun parts(value: Long, zone: TimeZone = ny) = GregorianCalendar(zone).apply { timeInMillis = value }
    fun mins(value: Long, zone: TimeZone = ny) = parts(value, zone).run { get(Calendar.HOUR_OF_DAY) * 60 + get(Calendar.MINUTE) }
    fun rule(id: String, action: String, cadence: String, extras: Map<String, Int>, enabled: Boolean = true) =
        mapOf("schema" to 1, "id" to id, "enabled" to enabled, "action" to action, "cadence" to cadence) + extras

    val now = epoch(2026, 12, 5)
    val random = rule("real", "reality", "random", mapOf("startMinute" to 480, "endMinute" to 1260, "checksPerDay" to 6))
    val daily = rule("daily", "morning", "daily", mapOf("minuteOfDay" to 420))
    val hourly = rule("hour", "reality", "hourly", mapOf("startMinute" to 487, "endMinute" to 610))
    val disabled = rule("disabled", "affirmations", "daily", mapOf("minuteOfDay" to 480), enabled = false)
    val rules = OcfReminderRecurrence.decode(listOf(random, daily, hourly, disabled))
    val planned = OcfReminderRecurrence.plan(rules, now, ny)
    val typedRules = OcfReminderRecurrence.decode(listOf(
        random + ("realityType" to "readTwice"), daily, hourly, disabled,
    ))
    check(typedRules.first().payload()["realityType"] == "readTwice")
    check(OcfReminderRecurrence.decode(listOf(typedRules.first().payload())) == listOf(typedRules.first()))
    val typedPlan = OcfReminderRecurrence.plan(typedRules, now, ny)
    check(typedPlan.map { it.id } == planned.map { it.id })
    check(typedPlan.filter { it.id.startsWith("real:") }.all { it.realityType == "readTwice" })
    val firstTyped = typedPlan.first { it.id.startsWith("real:") }
    val typedDispatch = OcfReminderRecurrence.dispatch(typedPlan, typedRules, emptySet(), firstTyped.whenMs, ny,
        deliver = true, resetWalls = false)
    check(firstTyped in typedDispatch.due)
    val withoutReality = typedRules.map { if (it.action == "reality") it.copy(enabled = false) else it }
    val remaining = OcfReminderRecurrence.replenish(emptyList(), withoutReality, emptySet(), now, ny, resetWalls = true)
    check(remaining.isNotEmpty() && remaining.all { it.action == "morning" && it.realityType == null })
    println("PASS native recurrence retains the type and disabling reality checks preserves daily reminders")

    val today = planned.filter { it.whenMs < epoch(2026,12,6) }
    check(today.filter { it.id.startsWith("real:") }.map { mins(it.whenMs) } == listOf(656,692,829,1065,1121,1175))
    check(today.filter { it.id.startsWith("hour:") }.map { mins(it.whenMs) } == listOf(487,547,607))
    check(today.none { it.id.startsWith("disabled:") } && planned.none { it.exact })
    check(planned.size == 30)
    check(runCatching { OcfReminderRecurrence.decode(listOf(daily, daily)) }.exceptionOrNull() is IllegalArgumentException)
    check(runCatching { OcfReminderRecurrence.decode(listOf(random + ("checksPerDay" to 13))) }.exceptionOrNull() is IllegalArgumentException)
    check(runCatching { OcfReminderRecurrence.decode(listOf(daily + ("action" to "dream"))) }.exceptionOrNull() is IllegalArgumentException)

    val afterLongClosure = epoch(2027,1,20)
    val refill = OcfReminderRecurrence.replenish(planned, rules, emptySet(), afterLongClosure, ny, resetWalls = false)
    check(refill.size == 30 && refill.all { it.whenMs > afterLongClosure })
    val dreamAt = epoch(2026,12,6,4,30)
    val dream = OcfReminderEvent("dream:$dreamAt", "dream", dreamAt, "soft-bell", true)
    val moved = OcfReminderRecurrence.replenish(planned + dream, rules, emptySet(), now, la, resetWalls = true)
    check(moved.single { it.action == "dream" } == dream)
    check(moved.filter { it.action == "morning" }.all { mins(it.whenMs, la) == 420 })
    val afterDream = OcfReminderRecurrence.replenish(moved, rules, emptySet(), dreamAt + 1, la, resetWalls = true)
    check(afterDream.none { it.action == "dream" })

    val spring = OcfReminderRecurrence.decode(listOf(rule("dst", "morning", "daily", mapOf("minuteOfDay" to 150))))
    val springPlan = OcfReminderRecurrence.plan(spring, epoch(2026,3,8), ny)
    check(springPlan.size == 2 && springPlan.none { parts(it.whenMs).get(Calendar.DAY_OF_MONTH) == 8 })
    val fall = OcfReminderRecurrence.decode(listOf(rule("dst", "morning", "daily", mapOf("minuteOfDay" to 90))))
    val fallNow = epoch(2026,11,1)
    val fallLate = epoch(2026,11,1,1,30)
    val fallEarly = fallLate - 3_600_000L
    val earlyPlan = OcfReminderEvent("dst:$fallEarly", "morning", fallEarly, "device", false)
    val retainedFold = OcfReminderRecurrence.replenish(listOf(earlyPlan), fall, emptySet(), fallNow, ny, resetWalls = false)
    check(retainedFold.filter { parts(it.whenMs).get(Calendar.DAY_OF_MONTH) == 1 } == listOf(earlyPlan))
    val noRepeat = OcfReminderRecurrence.replenish(emptyList(), fall,
        setOf(earlyPlan.id, OcfReminderRecurrence.wallSlot(earlyPlan,ny)), fallEarly + 1, ny, resetWalls = true)
    check(noRepeat.none { parts(it.whenMs).get(Calendar.DAY_OF_MONTH) == 1 })
    val deliveredAt = epoch(2026,12,5,7,0)
    val delivered = today.single { it.action == "morning" }
    val firstTick = OcfReminderRecurrence.dispatch(planned, rules, emptySet(), deliveredAt, ny,
        deliver = true, resetWalls = false)
    check(firstTick.due == listOf(delivered))
    val repeatedIntent = OcfReminderRecurrence.dispatch(firstTick.future, rules, firstTick.consumed, deliveredAt, ny,
        deliver = true, resetWalls = false)
    check(repeatedIntent.due.isEmpty())
    val duplicateReceipt = OcfReminderRecurrence.dispatch(planned, rules, firstTick.consumed, deliveredAt, ny,
        deliver = true, resetWalls = false)
    check(duplicateReceipt.due.isEmpty())
    val clockBack = OcfReminderRecurrence.dispatch(firstTick.future, rules, firstTick.consumed, deliveredAt - 60_000, ny,
        deliver = false, resetWalls = true)
    check(clockBack.future.none { it.id == delivered.id })
    val reboot = OcfReminderRecurrence.dispatch(planned + dream, rules, emptySet(), afterLongClosure, ny,
        deliver = false, resetWalls = false)
    check(reboot.due.isEmpty() && reboot.future.none { it.action == "dream" })
    check(reboot.future.count { it.action == "morning" } == 3)
    val evening = OcfReminderRecurrence.decode(listOf(
        rule("evening", "reality", "random",
            mapOf("startMinute" to 1200, "endMinute" to 1260, "checksPerDay" to 1)),
    )).single()
    val eveningTick = epoch(2026, 12, 5, 20, 55)
    val eveningEvent = OcfReminderEvent("evening:$eveningTick", "reality", eveningTick, "soft-chime", false)
    fun checkWindow(hour: Int, minute: Int,
        queue: List<OcfReminderEvent> = listOf(eveningEvent),
        currentRules: List<OcfReminderRecurrence.Rule> = listOf(evening),
    ) = OcfReminderRecurrence.dispatch(queue, currentRules, emptySet(),
        epoch(2026, 12, 5, hour, minute), ny, deliver = true, resetWalls = false)
    check(checkWindow(20, 59).due == listOf(eveningEvent))
    val cutoff = checkWindow(21, 0)
    check(cutoff.due.isEmpty() && eveningEvent.id in cutoff.consumed)
    check(checkWindow(21, 5).due.isEmpty())
    check(checkWindow(20, 59, currentRules = listOf(evening.copy(enabled = false))).due.isEmpty())
    check(checkWindow(20, 59, currentRules = listOf(evening.copy(id = "other"))).due.isEmpty())
    check(checkWindow(21, 5, currentRules = emptyList()).due == listOf(eveningEvent))
    val lateDaily = eveningEvent.copy(id = "late-daily:$eveningTick", action = "morning")
    val lateDream = eveningEvent.copy(id = "late-dream:$eveningTick", action = "dream", exact = true)
    check(checkWindow(21, 5, queue = listOf(eveningEvent, lateDaily, lateDream)).due ==
        listOf(lateDaily, lateDream))
    println("PASS delayed reality delivery cannot cross its local cutoff; legacy, daily, and dream expiry unchanged")
    val movedHourly = moved.filter { it.id.startsWith("hour:") }.map { mins(it.whenMs,la) }
    check(movedHourly.isNotEmpty() && movedHourly.toSet() == setOf(487,547,607))
    println("PASS native recurrence matches Dart random reference, refills, shifts wall time, keeps the dream instant and respects DST")
    val bedtime = OcfReminderRecurrence.decode(listOf(mapOf(
        "schema" to 1, "id" to "bedtime", "action" to "bedtime", "cadence" to "bedtime",
        "startMinute" to 23 * 60, "endMinute" to 3 * 60, "intervalMinutes" to 60, "maxPerNight" to 2,
        "enabled" to true, "toneId" to "soft-bell", "realityType" to "readTwice",
    ))).single()
    val utc = TimeZone.getTimeZone("UTC")
    fun utcAt(day: Int, hour: Int, minute: Int = 0) = GregorianCalendar(utc).apply {
        clear()
        set(2026, Calendar.DECEMBER, day, hour, minute)
    }.timeInMillis
    val after = utcAt(7, 0, 1)
    val overnight = OcfReminderRecurrence.plan(listOf(bedtime), after, utc)
    check(overnight.take(3).map { it.whenMs } == listOf(utcAt(7, 1), utcAt(8, 0), utcAt(8, 1)))
    check(overnight.all { !it.exact && it.tone == "soft-bell" && it.realityType == "readTwice" })
    check(OcfReminderRecurrence.plan(listOf(bedtime.copy(enabled = false)), after, utc).isEmpty())
    for (bad in listOf(mapOf("maxPerNight" to 5), mapOf("intervalMinutes" to 15),
        mapOf("toneId" to "device"), mapOf("endMinute" to 23 * 60), mapOf("id" to "dream"))) {
        check(runCatching { OcfReminderRecurrence.decode(listOf(bedtime.payload() + bad)) }.exceptionOrNull() is IllegalArgumentException)
    }
    val tick = overnight.first()
    fun dispatchCue(
        at: Long = tick.whenMs,
        receiver: Boolean = true,
        deliver: Boolean = true,
        enabled: Boolean = true,
        consumed: Set<String> = emptySet(),
    ) = OcfReminderRecurrence.dispatch(overnight, listOf(bedtime.copy(enabled = enabled)),
        consumed, at, utc, deliver = deliver, resetWalls = false, bedtimeReceiver = receiver)
    check(dispatchCue(receiver = false).due.isEmpty())
    check(tick in dispatchCue(receiver = false).future)
    check(dispatchCue().due == listOf(tick))
    check(dispatchCue(deliver = false).due.isEmpty())
    check(dispatchCue(enabled = false).due.isEmpty())
    check(dispatchCue(at = utcAt(7, 1, 5)).due.isEmpty())
    check(dispatchCue(at = utcAt(7, 3)).due.isEmpty())
    check(dispatchCue(consumed = dispatchCue().consumed).due.isEmpty())
    check(dispatchCue(consumed = setOf("bedtime-played:${utcAt(6, 23, 40)}",
        "bedtime-played:${utcAt(7, 0, 10)}")).due.isEmpty())
    val daylight = lateDaily.copy(whenMs = tick.whenMs)
    val joint = OcfReminderRecurrence.dispatch(listOf(tick, daylight), listOf(bedtime), emptySet(),
        tick.whenMs, utc, deliver = true, resetWalls = false, bedtimeReceiver = true)
    check(joint.due == listOf(tick) && daylight in joint.future)
    println("PASS opt-in bedtime native cross-midnight queue, strict bounds, separately delivered timers, stale " +
        "and duplicate suppression, and same-night cap across edits")

    val normal = mapOf("id" to "reality:test", "action" to "reality",
        "epochMs" to now + 10_000, "toneId" to "soft-chime", "exact" to false)
    fun rejects(body: () -> Unit) {
        check(runCatching(body).exceptionOrNull() is IllegalArgumentException)
    }
    val customId = "custom_0123456789abcdef0123456789abcdef"
    val privatePrompt = "Did the hands move backwards?"
    val customRow = mapOf("id" to customId, "title" to "My watch", "prompt" to privatePrompt)
    val customRule = mapOf(
        "id" to "reality", "enabled" to true, "schema" to 1, "action" to "reality",
        "cadence" to "hourly", "startMinute" to 540, "endMinute" to 720,
        "realityType" to "readTwice",
        "realityTypes" to listOf(customId, "readTwice"), "realityDelivery" to "together",
        OcfReminderPlan.CUSTOM_CHECKS to listOf(customRow),
    )
    val customSpec = OcfReminderRecurrence.decode(listOf(customRule)).single()
    check(OcfReminderRecurrence.decode(listOf(customSpec.payload())).single() == customSpec)
    val customEvent = OcfReminderPlan.decode(listOf(normal + mapOf(
        "realityType" to "readTwice", "realityTypes" to listOf(customId, "readTwice"),
        "realityDelivery" to "together",
    )), now).single()
    val privateNotice = OcfReminderPlan.realityNotice(customEvent, copy, customSpec.customChecks)
    check(privateNotice.expanded.contains(privatePrompt) && privateNotice.expanded.contains("Read twice"))
    check(!privateNotice.summary.contains(privatePrompt))
    for ((localized, readLabel, summary) in listOf(
        Triple(spanish, "Leer dos veces", "2 comprobaciones · Expande para verlas"),
        Triple(portuguese, "Ler duas vezes", "2 verificações · Expanda para vê-las"),
    )) {
        val notice = OcfReminderPlan.realityNotice(customEvent, localized, customSpec.customChecks)
        check(notice.expanded.contains(privatePrompt) && notice.expanded.contains(readLabel))
        check(notice.summary == summary && !notice.summary.contains(privatePrompt))
        val legacy = OcfReminderPlan.realityNotice(customEvent.copy(realitySelection = null), localized)
        check(legacy.summary == legacy.expanded && legacy.summary == localized.prompt("readTwice"))
    }
    val noCustom = OcfReminderPlan.realityNotice(customEvent, copy)
    check(!noCustom.expanded.contains(privatePrompt))
    rejects { OcfReminderRecurrence.decode(listOf(customRule - OcfReminderPlan.CUSTOM_CHECKS)) }
    rejects { OcfReminderRecurrence.decode(listOf(customRule + (
        OcfReminderPlan.CUSTOM_CHECKS to listOf(customRow + ("prompt" to "first\nsecond"))
    ))) }
    rejects { OcfReminderPlan.decode(listOf(normal + (OcfReminderPlan.CUSTOM_CHECKS to listOf(customRow))), now) }
    println("PASS custom checks: bounded local rules, ID-only events, private expanded text")

}
