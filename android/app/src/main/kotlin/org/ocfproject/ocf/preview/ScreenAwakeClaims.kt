// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

/** Main-thread ownership for the Activity's display-only flag. A stale route
 * or optional ProjectM renderer closing cannot release another active claim.
 * The playback service's independent CPU wakelock is not changed. */
internal class ScreenAwakeClaims(private val apply: (Boolean) -> Unit) {
    private val guided = mutableSetOf<Long>()
    private var projectM = false
    private var foreground = false
    private var applied = false

    fun setGuided(owner: Long, enabled: Boolean) {
        if (enabled) guided.add(owner) else guided.remove(owner)
        sync()
    }

    fun clearGuided() {
        guided.clear()
        sync()
    }

    fun setProjectM(enabled: Boolean) {
        projectM = enabled
        sync()
    }

    fun setForeground(visible: Boolean) {
        foreground = visible
        sync()
    }

    private fun sync() {
        val shouldKeepAwake = foreground && (projectM || guided.isNotEmpty())
        if (applied == shouldKeepAwake) return
        apply(shouldKeepAwake)
        applied = shouldKeepAwake
    }
}
