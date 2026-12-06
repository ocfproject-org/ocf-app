package org.ocfproject.ocf.preview

import java.util.Calendar
import java.util.GregorianCalendar
import java.util.TimeZone

fun main() {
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
    checkRecurrence()

}

private fun checkRecurrence() {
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
}
