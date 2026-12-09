package org.ocfproject.ocf.preview

import android.content.Context
import android.content.res.Configuration
import java.util.Locale

/** Effective app language for first-party reminder strings; never sets the OS locale. */
internal object OcfReminderLocale {
    private const val POLICY = 1
    private const val DEFAULT_TAG = "en"
    private const val PREFS = "ocf-reminder-copy-locale"
    private const val TAG = "policy-1-effective-tag"

    // Intentionally narrower than the collection of authored Flutter ARBs.
    // Extend only with a reviewed native and Flutter language release policy.
    private val supported = setOf(DEFAULT_TAG)

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun update(context: Context, arguments: Any?) {
        val message = arguments as? Map<*, *>
        val requested = message?.get("tag") as? String
        val tag = requested?.takeIf { message?.get("policy") == POLICY && it in supported }
            ?: DEFAULT_TAG
        val preferences = prefs(context)
        if (tag == DEFAULT_TAG) {
            // English requires no persisted state. Discard old/invalid locale data.
            if (preferences.contains(TAG)) preferences.edit().remove(TAG).commit()
        } else if (preferences.getString(TAG, null) != tag) {
            preferences.edit().putString(TAG, tag).commit()
        }
    }

    fun copyContext(context: Context): Context {
        val tag = try {
            prefs(context).getString(TAG, null)?.takeIf { it in supported }
        } catch (_: RuntimeException) {
            null
        } ?: DEFAULT_TAG
        // Configure just this resource lookup, not Android's app, process, or
        // broadcast context. One snapshot is shared by private + redacted text.
        val copy = Configuration(context.resources.configuration)
        copy.setLocale(Locale.forLanguageTag(tag))
        return context.createConfigurationContext(copy)
    }
}
