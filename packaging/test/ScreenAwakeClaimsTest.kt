// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

fun main() {
    val changes = mutableListOf<Boolean>()
    val claims = ScreenAwakeClaims { changes.add(it) }

    claims.setGuided(1, true)
    check(changes.isEmpty()) // activity not yet visible
    claims.setForeground(true)
    check(changes == listOf(true))
    claims.setProjectM(true)
    claims.setProjectM(false)
    check(changes == listOf(true)) // old renderer closes under guided playback
    claims.setGuided(2, true)
    claims.setGuided(1, false)
    check(changes == listOf(true)) // stale route cannot clear newer claim
    claims.setForeground(false)
    check(changes == listOf(true, false))
    claims.setForeground(true)
    check(changes == listOf(true, false, true))
    claims.setGuided(2, false)
    check(changes == listOf(true, false, true, false))
    claims.setProjectM(true)
    claims.setGuided(3, true)
    claims.clearGuided()
    check(changes == listOf(true, false, true, false, true)) // renderer survives
    claims.setProjectM(false)
    check(changes == listOf(true, false, true, false, true, false))
    claims.setGuided(3, true)
    claims.setForeground(false)
    claims.clearGuided()
    claims.setForeground(true)
    check(changes == listOf(true, false, true, false, true, false, true, false))
    println("ScreenAwakeClaimsTest passed: ownership, foreground, stale release and cleanup")
}
