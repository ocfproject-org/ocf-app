// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.view.Window
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Android-only window chrome for the Labs full-screen route. */
internal class LabsSystemBars(private val window: Window, messenger: BinaryMessenger) {
    private val controller = WindowCompat.getInsetsController(window, window.decorView)
    private val bars = WindowInsetsCompat.Type.statusBars() or WindowInsetsCompat.Type.navigationBars()
    private val channel = MethodChannel(messenger, "org.ocfproject.ocf.labs/system-bars")
    private var previousBehavior: Int? = null
    private var previousStatusVisible = true
    private var previousNavigationVisible = true

    init {
        channel.setMethodCallHandler { call, result ->
            when {
                call.method != "immersive" -> result.notImplemented()
                call.arguments !is Boolean -> result.error("invalid_mode", null, null)
                else -> {
                    if (call.arguments == true) {
                        if (previousBehavior == null) {
                            previousBehavior = controller.systemBarsBehavior
                            val insets = ViewCompat.getRootWindowInsets(window.decorView)
                            previousStatusVisible = insets?.isVisible(WindowInsetsCompat.Type.statusBars()) ?: true
                            previousNavigationVisible = insets?.isVisible(WindowInsetsCompat.Type.navigationBars()) ?: true
                        }
                        restoreIfImmersive()
                    } else {
                        restoreNormal()
                    }
                    result.success(null)
                }
            }
        }
    }

    fun restoreIfImmersive() {
        if (previousBehavior == null) return
        // A deliberate edge swipe reveals transient bars; Android hides them
        // again. The middle of the screen still controls the Flutter overlay.
        controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(bars)
    }

    /** Restore the prior per-bar visibility, including a host already using
     * immersive navigation. Keep the lease during native activity pause until
     * Flutter releases it or the focused activity resumes. */
    fun suspendImmersive() {
        val behavior = previousBehavior ?: return
        controller.systemBarsBehavior = behavior
        if (previousStatusVisible) controller.show(WindowInsetsCompat.Type.statusBars())
        else controller.hide(WindowInsetsCompat.Type.statusBars())
        if (previousNavigationVisible) controller.show(WindowInsetsCompat.Type.navigationBars())
        else controller.hide(WindowInsetsCompat.Type.navigationBars())
    }

    private fun restoreNormal() {
        suspendImmersive()
        previousBehavior = null
    }

    fun close() {
        channel.setMethodCallHandler(null)
        restoreNormal()
    }
}
