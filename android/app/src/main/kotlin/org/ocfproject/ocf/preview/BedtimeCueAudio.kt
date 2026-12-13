/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.min

/** Normalize a short user-selected WAV to deterministic, quiet PCM for Android. */
internal object BedtimeCueAudio {
    private const val MaxBytes = 2 * 1024 * 1024
    private const val MaxSeconds = 8
    private const val Peak = 8192 // Never amplify; at most -12 dBFS before system volume.
    private fun invalid(): Nothing = throw IOException(
        "Choose an uncompressed 16-bit PCM WAV, up to 8 seconds, with mono or stereo audio.",
    )

    fun readBounded(source: InputStream, checkActive: () -> Unit): ByteArray {
        val staged = ByteArrayOutputStream()
        val array = ByteArray(32768)
        while (true) {
            checkActive()
            val count = source.read(array)
            if (count == -1) break
            if (count <= 0 || count > MaxBytes - staged.size()) invalid()
            staged.write(array, 0, count)
        }
        checkActive()
        return staged.toByteArray()
    }

    fun prepare(source: InputStream, checkActive: () -> Unit): ByteArray {
        val raw = readBounded(source, checkActive)
        if (raw.size < 44) invalid()
        val inBytes = ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN)
        fun matches(at: Int, chars: String) = chars.indices.all { raw[at + it].toInt() == chars[it].code }
        if (!matches(0, "RIFF") || inBytes.getInt(4) != raw.size - 8 || !matches(8, "WAVE")) invalid()
        var format = -1
        var start = -1
        var length = 0
        var offset = 12
        while (offset <= raw.size - 8) {
            val size = inBytes.getInt(offset + 4)
            val body = offset + 8
            if (size < 0 || size > raw.size - body) invalid()
            if (matches(offset, "fmt ")) {
                if (format != -1 || size < 16) invalid()
                format = body
            } else if (matches(offset, "data")) {
                if (start != -1) invalid()
                start = body
                length = size
            }
            offset = body + size + (size and 1)
        }
        if (offset != raw.size || format == -1 || start == -1) invalid()
        val channels = inBytes.getShort(format + 2).toInt()
        val rate = inBytes.getInt(format + 4)
        val stride = channels * 2
        if (inBytes.getShort(format).toInt() != 1 || channels !in 1..2 ||
            rate !in 8000..48000 || inBytes.getShort(format + 14).toInt() != 16 ||
            inBytes.getShort(format + 12).toInt() != stride ||
            inBytes.getInt(format + 8) != rate * stride || length % stride != 0
        ) invalid()
        return preparePcm(raw.copyOfRange(start, start + length), rate, channels, checkActive)
    }

    /** Keep exported bytes exactly, but enforce the original gentle envelope. */
    fun verifyPortable(sound: ByteArray) {
        val prepared = prepare(sound.inputStream(), {})
        require(prepared.size == sound.size && prepared.copyOf(44).contentEquals(sound.copyOf(44)))
        val data = ByteBuffer.wrap(sound).order(ByteOrder.LITTLE_ENDIAN)
        val rate = data.getInt(24)
        val channels = data.getShort(22).toInt()
        val stride = channels * 2
        val frames = (sound.size - 44) / stride
        val fade = rate / 100
        for (frame in 0 until frames) {
            val edge = min(fade, min(frame, frames - 1 - frame))
            val limit = Peak * edge / fade
            for (channel in 0 until channels) {
                require(abs(data.getShort(44 + frame * stride + channel * 2).toInt()) <= limit)
            }
        }
    }

    fun preparePcm(pcm: ByteArray, rate: Int, channels: Int, checkActive: () -> Unit): ByteArray {
        if (rate !in 8000..48000 || channels !in 1..2) invalid()
        val inBytes = ByteBuffer.wrap(pcm).order(ByteOrder.LITTLE_ENDIAN)
        val stride = channels * 2
        val length = pcm.size
        if (length % stride != 0) invalid()
        val frames = length / stride
        if (frames < rate / 20 || frames > rate * MaxSeconds) invalid()
        var peak = 0
        for (sample in 0 until length / 2) {
            peak = maxOf(peak, abs(inBytes.getShort(sample * 2).toInt()))
        }
        if (peak == 0) throw IOException("This sound is silent. Choose a different file.")
        val output = ByteBuffer.allocate(44 + length).order(ByteOrder.LITTLE_ENDIAN)
        output.put("RIFF".toByteArray(Charsets.US_ASCII)).putInt(36 + length)
        output.put("WAVEfmt ".toByteArray(Charsets.US_ASCII)).putInt(16)
        output.putShort(1).putShort(channels.toShort()).putInt(rate).putInt(rate * stride)
        output.putShort(stride.toShort()).putShort(16)
        output.put("data".toByteArray(Charsets.US_ASCII)).putInt(length)
        val divisor = maxOf(peak, Peak)
        val fade = rate / 100
        for (frame in 0 until frames) {
            if (frame % 4096 == 0) checkActive()
            val edge = min(fade, min(frame, frames - 1 - frame))
            for (channel in 0 until channels) {
                val sample = inBytes.getShort(frame * stride + channel * 2).toInt()
                output.putShort((sample.toLong() * Peak * edge / (divisor.toLong() * fade)).toShort())
            }
        }
        return output.array()
    }
}
