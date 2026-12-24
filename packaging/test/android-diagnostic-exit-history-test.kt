// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.ApplicationExitInfo

fun main() {
    val now = 1_700_000_000_000L
    val exit = DiagnosticExitHistory.summarize(
        ApplicationExitInfo.REASON_CRASH_NATIVE, 11, now - 120_000, now,
    )
    check(exit == mapOf("code" to "native-crash", "ageMinutes" to 2, "signal" to 11))
    check(DiagnosticExitHistory.summarize(ApplicationExitInfo.REASON_ANR, 11, now, now) ==
        mapOf("code" to "anr", "ageMinutes" to 0))
    check(DiagnosticExitHistory.summarize(ApplicationExitInfo.REASON_SIGNALED, 128, now, now) ==
        mapOf("code" to "signaled", "ageMinutes" to 0))
    for (reason in listOf(ApplicationExitInfo.REASON_EXIT_SELF,
        ApplicationExitInfo.REASON_USER_REQUESTED, ApplicationExitInfo.REASON_PACKAGE_UPDATED,
        ApplicationExitInfo.REASON_OTHER, ApplicationExitInfo.REASON_UNKNOWN)) {
        check(DiagnosticExitHistory.summarize(reason, 0, now, now) == null)
    }
    check(DiagnosticExitHistory.summarize(ApplicationExitInfo.REASON_CRASH, 0, now + 1, now) == null)
    check(DiagnosticExitHistory.summarize(ApplicationExitInfo.REASON_CRASH, 0, now - 8L * 86400_000, now) == null)
    check(DiagnosticExitHistory.summarize(ApplicationExitInfo.REASON_CRASH, 0, now - 1, now, now) == null)
    check(DiagnosticExitHistory.summarize(ApplicationExitInfo.REASON_CRASH, 0, now, now, now) != null)
    println("Android exit reason allow-list, age, signal bounds and ordinary-stop rejection passed.")
}
