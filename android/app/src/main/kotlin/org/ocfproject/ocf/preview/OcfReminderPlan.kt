package org.ocfproject.ocf.preview

/** No Android dependencies: native input validation and dispatch calculations. */
internal data class OcfReminderEvent(
    val id: String,
    val action: String,
    val whenMs: Long,
    val tone: String,
    val exact: Boolean,
    val realityType: String? = null,
    val realitySelection: OcfReminderPlan.RealitySelection? = null,
)

internal object OcfReminderPlan {
    const val MAX_EVENTS = 512
    private const val MAX_HORIZON_MS = 60L * 24 * 60 * 60 * 1000
    private const val DREAM_GRACE_MS = 15L * 60 * 1000
    private const val PRACTICE_GRACE_MS = 30L * 60 * 1000
    internal const val BEDTIME_GRACE_MS = 120_000L
    internal val gentleTones = setOf("soft-chime", "soft-bell")
    const val DEFAULT_TONE = "device"
    val actions = setOf("affirmations", "morning", "reality", "dream", "bedtime")
    private val customToneId = Regex("clip-[0-9a-f]{24}")
    fun customTone(tone: String?) = tone != null && customToneId.matches(tone)
    fun bedtimeTone(tone: String) = tone in gentleTones || customTone(tone)
    fun acceptsTone(action: String, tone: String) =
        if (action == "bedtime") bedtimeTone(tone) else tone in tones
    val tones = setOf(DEFAULT_TONE, "soft-chime", "soft-bell")
    private val idPattern = Regex("[A-Za-z0-9._:@+\\-]{1,160}")

    // Stable IDs shared with the Flutter picker and existing saved schedules.
    private val realityTypes = setOf(
        "standard",
        "fingerThroughPalm",
        "stretchFinger",
        "pinchNose",
        "checkTime",
        "simpleMath",
        "mentalFlight",
        "checkReflection",
        "readTwice",
        "countFingers",
        "personalTotem",
        "traceSteps",
    )

    data class RealitySelection(val types: List<String>, val delivery: String) {
        val count get() = when (delivery) {
            "shuffleTwo" -> 2
            "shuffleThree" -> 3
            else -> types.size
        }

        fun shown(event: OcfReminderEvent): List<String> {
            if (delivery == "together") return types
            // Stable for one occurrence across queue regeneration and reboot;
            // a different scheduled occurrence gets a fresh mix.
            val seed = event.whenMs xor (event.id.hashCode().toLong() shl 32)
            val choices = types.toMutableList()
            java.util.Collections.shuffle(choices, java.util.Random(seed))
            return choices.take(count)
        }
    }

    val realityFields = setOf("realityTypes", "realityDelivery")
    const val CUSTOM_CHECKS = "customRealityChecks"
    private val customId = Regex("custom_[0-9a-f]{32}")
    private val prohibited = Regex("[\\u0000-\\u001f\\u007f-\\u009f\\u2028\\u2029\\u202a-\\u202e\\u2066-\\u2069]")

    data class CustomCheck(val id: String, val title: String, val prompt: String) {
        fun payload() = mapOf("id" to id, "title" to title, "prompt" to prompt)
    }

    fun customChecks(action: String, row: Map<*, *>): Map<String, CustomCheck> {
        if (!row.containsKey(CUSTOM_CHECKS)) return emptyMap()
        require(action == "reality") { "Custom checks require a daytime reality reminder." }
        val input = row[CUSTOM_CHECKS] as? List<*> ?: throw IllegalArgumentException("Invalid custom checks.")
        require(input.size <= 8) { "Too many custom checks." }
        val checks = input.map {
            val item = it as? Map<*, *> ?: throw IllegalArgumentException("Invalid custom check.")
            require(item.keys == setOf("id", "title", "prompt")) { "Invalid custom check fields." }
            val id = item["id"] as? String ?: throw IllegalArgumentException("Missing custom check ID.")
            val title = (item["title"] as? String)?.trim() ?: throw IllegalArgumentException("Missing custom check name.")
            val prompt = (item["prompt"] as? String)?.trim() ?: throw IllegalArgumentException("Missing custom check prompt.")
            require(customId.matches(id) && title.length in 1..50 && prompt.length in 1..160 &&
                !prohibited.containsMatchIn(title) && !prohibited.containsMatchIn(prompt)) { "Invalid custom check." }
            CustomCheck(id, title, prompt)
        }.associateBy { it.id }
        require(checks.size == input.size) { "Duplicate custom check." }
        return checks
    }

    fun selection(action: String, legacy: String?, row: Map<*, *>): RealitySelection? {
        if (row.keys.none { it in realityFields }) return null
        require(action == "reality") { "Multiple checks require a daytime reality reminder." }
        val raw = row["realityTypes"] as? List<*> ?: throw IllegalArgumentException("Invalid check list.")
        require(raw.size in 1..(realityTypes.size + 8) && raw.distinct().size == raw.size)
        val types = raw.map {
            (it as? String)?.takeIf { id -> id in realityTypes || customId.matches(id) } ?: throw IllegalArgumentException("Unknown check.")
        }
        require((types.firstOrNull(realityTypes::contains) ?: "standard") == (legacy ?: "standard")) { "Inconsistent first reality check." }
        val delivery = when (val value = row["realityDelivery"]) {
            "together", "shuffleTwo", "shuffleThree" -> value as String
            else -> throw IllegalArgumentException("Invalid check delivery mode.")
        }
        return RealitySelection(types, delivery).also { require(it.count <= types.size) }
    }

    // Existing cards from before action metadata used this exact English title.
    internal fun isRealityCard(action: String?, title: CharSequence?): Boolean =
        if (action == null) title?.toString() == "Reality check" else action == "reality"

    data class RealityNotice(val summary: String, val expanded: String)

    /** Resolve text at delivery; saved schedules carry IDs, never rendered copy. */
    class RealityCopy(
        val prompt: (String) -> String,
        val label: (String) -> String,
        val countSummary: (Int) -> String,
        val customLine: (String, String) -> String,
        val missingCustom: () -> String,
    )

    fun realityNotice(
        event: OcfReminderEvent,
        copy: RealityCopy,
        custom: Map<String, CustomCheck> = emptyMap(),
    ): RealityNotice {
        val selection = event.realitySelection
        if (selection == null) {
            val legacy = copy.prompt(event.realityType ?: "standard")
            return RealityNotice(legacy, legacy)
        }
        val shown = selection.shown(event)
        fun line(id: String, single: Boolean): String {
            val check = custom[id]
            if (check != null) return copy.customLine(check.title, check.prompt)
            if (id in realityTypes) return if (single) copy.prompt(id) else copy.label(id)
            return if (single) copy.prompt("standard") else copy.missingCustom()
        }
        if (shown.size == 1) {
            val text = line(shown.single(), true)
            return RealityNotice(text, text)
        }
        return RealityNotice(copy.countSummary(shown.size), shown.joinToString(" • ") { line(it, false) })
    }

    fun retainedRealityType(action: String, value: Any?): String? {
        if (value == null) return null
        require((action == "reality" || action == "bedtime") && value is String) { "Invalid reality check type." }
        return value.takeIf { it != "standard" && it in realityTypes }
    }

    fun event(id: String?, action: String?, epoch: Long, tone: String, exact: Boolean, realityType: Any? = null, row: Map<*, *> = emptyMap<String, Any>()): OcfReminderEvent {
        require(id != null && idPattern.matches(id)) { "Invalid reminder ID." }
        require(action != null && action in actions && epoch > 0 && acceptsTone(action, tone)) { "Invalid reminder." }
        require(action != "bedtime" || (id.startsWith("bedtime:") && bedtimeTone(tone)))
        require(!exact || action == "dream") { "Only a one-time dream reminder may request exact delivery." }
        val legacy = retainedRealityType(action, realityType)
        return OcfReminderEvent(id, action, epoch, tone, exact, legacy, selection(action, legacy, row))
    }

    fun decode(input: Any?, now: Long): List<OcfReminderEvent> {
        val items = input as? List<*> ?: throw IllegalArgumentException("Expected a reminder list.")
        require(items.size <= MAX_EVENTS) { "Too many reminders." }
        val decoded = items.map { raw ->
            val row = raw as? Map<*, *> ?: throw IllegalArgumentException("Invalid reminder.")
            require(row.keys.all { it in listOf("id", "action", "epochMs", "toneId", "exact", "realityType") || it in realityFields }) { "Unexpected reminder field." }
            val epoch = when (val value = row["epochMs"]) {
                is Long -> value
                is Int -> value.toLong()
                else -> throw IllegalArgumentException("Invalid reminder date.")
            }
            val exact = row["exact"]?.let {
                it as? Boolean ?: throw IllegalArgumentException("Invalid precision setting.")
            } ?: false
            val tone = row["toneId"]?.let {
                it as? String ?: throw IllegalArgumentException("Invalid reminder tone.")
            } ?: DEFAULT_TONE
            if (row.containsKey("realityType")) require(row["realityType"] is String) { "Invalid reality check type." }
            event(row["id"] as? String, row["action"] as? String, epoch, tone, exact, row["realityType"], row)
        }
        require(decoded.none { it.action == "bedtime" }) { "Bedtime cues must be generated from a local rule." }
        require(decoded.map { it.id }.toSet().size == decoded.size) { "Duplicate reminder ID." }
        require(decoded.all { it.whenMs <= now + MAX_HORIZON_MS }) { "Reminder date is too far away." }
        return decoded
    }

    fun channelId(tone: String): String {
        require(tone in tones) { "Invalid reminder tone." }
        return "ocf-practice-v1-$tone"
    }

    fun next(events: List<OcfReminderEvent>, allowExact: Boolean) =
        events.partition { it.exact && allowExact }

    fun shouldDeliver(event: OcfReminderEvent, now: Long): Boolean =
        now - event.whenMs in 0..when (event.action) {
            "bedtime" -> BEDTIME_GRACE_MS
            "dream" -> DREAM_GRACE_MS
            else -> PRACTICE_GRACE_MS
        }
}
