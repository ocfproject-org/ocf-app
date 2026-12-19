// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.SystemClock
import android.view.Surface
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

/** All projectM calls stay on one worker; Flutter retains Surface ownership. */
internal class LabsProjectMRenderer(
    private val activity: android.app.Activity,
    private val registry: TextureRegistry,
    messenger: BinaryMessenger,
    private val packPreset: (String) -> LabsMilkDropPackChannel.Preset?,
) {
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "org.ocfproject.ocf.labs/visualizer")
    private var active: Session? = null
    private val presets = setOf("square", "orbit", "ribbons")

    init {
        System.loadLibrary("ocf_labs_projectm")
        channel.setMethodCallHandler { call, result ->
            val id = call.argument<Number>("id")?.toLong()
            val session = active?.takeIf { it.id == id }
            when (call.method) {
                "open" -> {
                    val preset = call.argument<String>("preset") ?: "square"
                    val width = call.argument<Int>("width") ?: 0
                    val height = call.argument<Int>("height") ?: 0
                    if (preset !in presets ||
                        width !in 1..1080 || height !in 1..1080) {
                        result.error("bad_scene", "Invalid Labs scene or surface size.", null)
                    } else {
                        closeSession()
                        val next = Session(registry.createSurfaceProducer(), preset)
                        active = next
                        next.start(width, height)
                        result.success(next.id)
                    }
                }
                "setPreset" -> {
                    val textureId = call.argument<Number>("textureId")?.toLong()
                    val preset = call.argument<String>("preset")
                    val target = active?.takeIf { it.id == textureId }
                    if (target == null || preset == null || preset !in presets) {
                        result.success(false)
                    } else {
                        target.setPreset(preset) { result.success(it) }
                    }
                }
                "setPackPreset" -> {
                    val textureId = call.argument<Number>("textureId")?.toLong()
                    val name = call.argument<String>("name")
                    val target = active?.takeIf { it.id == textureId }
                    val asset = name?.let(packPreset)
                    if (target == null || asset == null) result.success(false)
                    else target.setPackPreset(asset) { result.success(it) }
                }
                "state" -> {
                    if (session != null) {
                        session.animate(call.argument<Boolean>("animate") == true)
                        keepScreen(call.argument<Boolean>("keepScreenOn") == true)
                    }
                    result.success(null)
                }
                "pcm" -> {
                    val pcm = call.argument<FloatArray>("samples")
                    if (pcm != null && pcm.size in 2..1024 && pcm.size % 2 == 0) {
                        session?.samples?.set(pcm)
                    }
                    result.success(null)
                }
                "close" -> {
                    if (session != null) closeSession()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun keepScreen(enabled: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (enabled) activity.window.addFlags(flag) else activity.window.clearFlags(flag)
    }

    private fun closeSession() {
        val current = active
        active = null
        current?.close()
        keepScreen(false)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        closeSession()
    }

    private inner class Session(
        private val producer: TextureRegistry.SurfaceProducer,
        private var preset: String,
    ) {
        val id = producer.id()
        val samples = AtomicReference<FloatArray?>(null)
        private val closed = AtomicBoolean(false)
        private val thread = HandlerThread("OCF projectM").apply { start() }
        private val worker = Handler(thread.looper)
        private var handle = 0L
        private var selectedPackPreset: LabsMilkDropPackChannel.Preset? = null
        private var running = false
        private var switchAllowedAfter = 0L
        private var ownedSurface: Surface? = null
        private var notifiedFailure = false
        private val frame = Runnable { draw() }

        fun start(width: Int, height: Int) {
            producer.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
                override fun onSurfaceAvailable() {
                    main.post { if (!closed.get()) queueSurface(producer.surface) }
                }

                override fun onSurfaceCleanup() {
                    worker.post { destroySurface() }
                }
            })
            producer.setSize(width, height)
            queueSurface(producer.surface)
        }

        private fun queueSurface(surface: Surface) {
            worker.post {
                if (closed.get() || surface === ownedSurface || !surface.isValid) return@post
                destroySurface()
                handle = nativeCreate(surface, preset)
                if (handle == 0L && preset != "square") {
                    preset = "square"
                    handle = nativeCreate(surface, preset)
                }
                if (handle == 0L) {
                    reportFailure()
                    return@post
                }
                val selected = selectedPackPreset
                if (selected != null && !loadPackPreset(selected, false)) {
                    destroySurface()
                    reportFailure()
                    return@post
                }
                ownedSurface = surface
                draw() // A single still frame is useful even when motion is off.
            }
        }

        fun setPreset(id: String, complete: (Boolean) -> Unit) {
            worker.post {
                if (closed.get()) {
                    main.post { complete(false) }
                    return@post
                }
                val now = SystemClock.uptimeMillis()
                val changed = when {
                    preset == id && selectedPackPreset == null -> true
                    handle == 0L -> {
                        preset = id
                        selectedPackPreset = null
                        true
                    }
                    now < switchAllowedAfter -> false
                    nativeSetPreset(handle, id, running) -> {
                        preset = id
                        selectedPackPreset = null
                        // projectM forcibly finishes an existing transition
                        // when interrupted. Allow one full transition at a time.
                        switchAllowedAfter = SystemClock.uptimeMillis() + 1700L
                        if (!running) draw()
                        true
                    }
                    else -> false
                }
                main.post { complete(changed && !closed.get()) }
            }
        }

        private fun loadPackPreset(asset: LabsMilkDropPackChannel.Preset, animate: Boolean): Boolean =
            nativeSetPackPreset(
                handle,
                asset.file.absolutePath.toByteArray(Charsets.UTF_8),
                asset.textures.absolutePath.toByteArray(Charsets.UTF_8),
                animate,
            )

        fun setPackPreset(asset: LabsMilkDropPackChannel.Preset, complete: (Boolean) -> Unit) {
            worker.post {
                val changed = when {
                    closed.get() || handle == 0L -> false
                    selectedPackPreset == asset -> true
                    SystemClock.uptimeMillis() < switchAllowedAfter -> false
                    loadPackPreset(asset, running) -> {
                        selectedPackPreset = asset
                        switchAllowedAfter = SystemClock.uptimeMillis() + 1700L
                        if (!running) draw()
                        true
                    }
                    else -> false
                }
                main.post { complete(changed && !closed.get()) }
            }
        }

        fun animate(value: Boolean) {
            worker.post {
                if (closed.get() || running == value) return@post
                running = value
                worker.removeCallbacks(frame)
                samples.set(null)
                if (running) worker.post(frame)
            }
        }

        private fun draw() {
            if (closed.get() || handle == 0L) return
            val pcm = if (running) samples.getAndSet(null) else null
            if (!nativeRender(handle, pcm, (pcm?.size ?: 0) / 2)) {
                destroySurface()
                reportFailure()
                return
            }
            if (running) worker.postDelayed(frame, 33L)
        }

        private fun reportFailure() {
            if (notifiedFailure) return
            notifiedFailure = true
            main.post {
                if (active === this && !closed.get()) {
                    keepScreen(false)
                    channel.invokeMethod("surfaceFailed", id)
                }
            }
        }

        private fun destroySurface() {
            worker.removeCallbacks(frame)
            if (handle != 0L) nativeDestroy(handle)
            handle = 0L
            ownedSurface = null
        }

        fun close() {
            if (!closed.compareAndSet(false, true)) return
            producer.setCallback(null)
            worker.post {
                destroySurface()
                thread.quitSafely()
                main.post { producer.release() }
            }
        }
    }

    private external fun nativeCreate(surface: Surface, preset: String): Long
    private external fun nativeSetPreset(handle: Long, preset: String, animate: Boolean): Boolean
    private external fun nativeSetPackPreset(
        handle: Long, presetPathUtf8: ByteArray, texturePathUtf8: ByteArray, animate: Boolean,
    ): Boolean
    private external fun nativeRender(handle: Long, samples: FloatArray?, frames: Int): Boolean
    private external fun nativeDestroy(handle: Long)
}
