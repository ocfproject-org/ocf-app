// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

fun main() {
    val leases = OfficialDownloadLeases()
    check(leases.add("focus", "Quick Play", "Focus 10") ==
        OfficialDownloadLeases.Start("focus", needsService = true))
    check(leases.add("edition", "Whole edition", "Preparing") ==
        OfficialDownloadLeases.Start("focus", needsService = false))
    check(leases.contains("focus") && leases.contains("edition"))
    check(leases.update("focus", "Focus 10 MSS", 73))
    check(leases.update("edition", "Recording 1 of 60", 101))
    check(leases.progress() == listOf(
        OfficialDownloadLeases.Progress("Quick Play", "Focus 10 MSS", 73),
        OfficialDownloadLeases.Progress("Whole edition", "Recording 1 of 60", 100),
    ))
    check(leases.update("focus", "Preparando", 73, "Reproducción rápida"))
    check(leases.progress().first() ==
        OfficialDownloadLeases.Progress("Reproducción rápida", "Preparando", 73))
    check(leases.update("focus", "Progresso", 75, "Reprodução rápida"))
    check(leases.progress().first().title == "Reprodução rápida")
    check(leases.update("focus", "Progress", 75))
    check(leases.progress().first().title == "Reprodução rápida")
    check(leases.update("focus", "Progress", 75, "Quick Play"))
    check(leases.generation == "focus" && leases.progress().last().percent == 100)
    check(leases.remove("focus"))
    check(!leases.update("focus", "Late progress", 90, "Stale title"))
    check(!leases.remove("focus"))
    check(leases.generation == "focus" && leases.contains("edition"))
    check(leases.progress().single().status == "Recording 1 of 60")
    check(leases.remove("edition") && leases.generation == null)
    check(leases.add("retry", "Official recording", "Retrying").needsService)
    leases.clear("focus") // An old Service.onDestroy must leave the new generation alone.
    check(leases.contains("retry"))
    leases.clear("retry")
    check(leases.generation == null && leases.progress().isEmpty())
    println("Parallel download ownership, progress, cancellation, and stale callbacks passed.")
}
