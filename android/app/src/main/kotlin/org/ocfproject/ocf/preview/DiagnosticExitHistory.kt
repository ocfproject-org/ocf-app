// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.annotation.TargetApi
import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build

/** Read only this app's primary process, only when reviewing a diagnostic report. */
internal object DiagnosticExitHistory {
    private const val maxAgeMinutes = 7 * 24 * 60

    fun read(context: Context): List<Map<String, Any>>? =
        if (Build.VERSION.SDK_INT < 30) null else try {
            readApi30(context)
        } catch (_: Exception) {
            null
        }

    @TargetApi(30)
    private fun readApi30(context: Context): List<Map<String, Any>>? {
        val manager = context.getSystemService(ActivityManager::class.java) ?: return null
        val now = System.currentTimeMillis()
        return manager.getHistoricalProcessExitReasons(context.packageName, 0, 16)
            .asSequence()
            .filter { it.processName == context.packageName }
            .mapNotNull { summarize(it.reason, it.status, it.timestamp, now) }
            .take(3)
            .toList()
    }

    // Never read description, trace, process state, PID, memory or user identifiers.
    // Do not classify normal stops, upgrades or user-requested exits as crashes.
    internal fun summarize(reason: Int, status: Int, time: Long, now: Long): Map<String, Any>? {
        if (time <= 0 || time > now) return null
        val age = (now - time) / 60_000
        if (age > maxAgeMinutes) return null
        val code = when (reason) {
            ApplicationExitInfo.REASON_CRASH -> "managed-crash"
            ApplicationExitInfo.REASON_CRASH_NATIVE -> "native-crash"
            ApplicationExitInfo.REASON_ANR -> "anr"
            ApplicationExitInfo.REASON_LOW_MEMORY -> "low-memory"
            ApplicationExitInfo.REASON_SIGNALED -> "signaled"
            ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> "initialization-failure"
            ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE -> "resource-limit"
            else -> return null
        }
        return buildMap {
            put("code", code)
            put("ageMinutes", age.toInt())
            if ((reason == ApplicationExitInfo.REASON_SIGNALED ||
                    reason == ApplicationExitInfo.REASON_CRASH_NATIVE) && status in 1..64) {
                put("signal", status)
            }
        }
    }
}
