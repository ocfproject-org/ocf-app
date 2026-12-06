package org.ocfproject.ocf.preview

/** No Android dependencies: native input validation and dispatch calculations. */
internal data class OcfReminderEvent(
    val id: String,
    val action: String,
    val whenMs: Long,
    val tone: String,
    val exact: Boolean,
)

internal object OcfReminderPlan {
    const val MAX_EVENTS = 512
    private const val MAX_HORIZON_MS = 60L * 24 * 60 * 60 * 1000
    private const val DREAM_GRACE_MS = 15L * 60 * 1000
    private const val PRACTICE_GRACE_MS = 30L * 60 * 1000
    const val DEFAULT_TONE = "device"
    val actions = setOf("affirmations", "morning", "reality", "dream")
    val tones = setOf(DEFAULT_TONE, "soft-chime", "soft-bell")
    private val idPattern = Regex("[A-Za-z0-9._:@+\\-]{1,160}")

    fun event(id: String?, action: String?, epoch: Long, tone: String, exact: Boolean): OcfReminderEvent {
        require(id != null && idPattern.matches(id)) { "Invalid reminder ID." }
        require(action != null && action in actions && epoch > 0 && tone in tones) { "Invalid reminder." }
        require(!exact || action == "dream") { "Only a one-time dream reminder may request exact delivery." }
        return OcfReminderEvent(id, action, epoch, tone, exact)
    }

    fun decode(input: Any?, now: Long): List<OcfReminderEvent> {
        val items = input as? List<*> ?: throw IllegalArgumentException("Expected a reminder list.")
        require(items.size <= MAX_EVENTS) { "Too many reminders." }
        val decoded = items.map { raw ->
            val row = raw as? Map<*, *> ?: throw IllegalArgumentException("Invalid reminder.")
            require(row.keys.all { it in listOf("id", "action", "epochMs", "toneId", "exact") }) { "Unexpected reminder field." }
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
            event(row["id"] as? String, row["action"] as? String, epoch, tone, exact)
        }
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
        now - event.whenMs in 0..(if (event.action == "dream") DREAM_GRACE_MS else PRACTICE_GRACE_MS)
}
