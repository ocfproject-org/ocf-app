/*
 * SPDX-License-Identifier: Apache-2.0
 */
package org.ocfproject.ocf.preview

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.SystemClock
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Decode a short document locally. Cues are always stored as normalized, bounded WAV. */
internal object BedtimeCueDecoder {
    private val compressedTypes = setOf(MediaFormat.MIMETYPE_AUDIO_MPEG, MediaFormat.MIMETYPE_AUDIO_FLAC,
        MediaFormat.MIMETYPE_AUDIO_AAC, MediaFormat.MIMETYPE_AUDIO_VORBIS,
        MediaFormat.MIMETYPE_AUDIO_OPUS, "audio/alac")

    fun prepare(input: InputStream, cache: File, checkActive: () -> Unit): ByteArray {
        val bytes = BedtimeCueAudio.readBounded(input, checkActive)
        if (bytes.size >= 4 && bytes.copyOf(4).contentEquals("RIFF".toByteArray())) {
            return BedtimeCueAudio.prepare(bytes.inputStream(), checkActive)
        }
        val temporary = File.createTempFile("bedtime-cue-", ".bin", cache)
        try {
            temporary.writeBytes(bytes)
            return decode(temporary, bytes.copyOf(4).contentEquals("fLaC".toByteArray()), checkActive)
        } finally {
            temporary.delete()
        }
    }

    private fun decode(file: File, nativeFlac: Boolean, checkActive: () -> Unit): ByteArray {
        val demux = MediaExtractor()
        try {
            demux.setDataSource(file.path)
            require(demux.trackCount == 1) { "Choose a single audio clip." }
            val format = demux.getTrackFormat(0)
            val mime = format.getString(MediaFormat.KEY_MIME)
            val extractedFlac = nativeFlac && mime == MediaFormat.MIMETYPE_AUDIO_RAW
            require(mime != null && (extractedFlac || mime in compressedTypes)) {
                "Choose a WAV, MP3, FLAC, M4A or OGG clip."
            }
            if (format.containsKey(MediaFormat.KEY_DURATION)) {
                require(format.getLong(MediaFormat.KEY_DURATION) <= 8_000_000L) {
                    "Choose a clip no longer than eight seconds."
                }
            }
            demux.selectTrack(0)
            // Android's native FLAC extractor decodes internally on some
            // versions, presenting a raw PCM track rather than audio/flac.
            if (extractedFlac) return collectFlacPcm(demux, format, checkActive)
            val codec = MediaCodec.createDecoderByType(mime)
            try {
                codec.configure(format, null, null, 0)
                codec.start()
                return collect(demux, codec, checkActive)
            } finally {
                codec.release()
            }
        } finally {
            demux.release()
        }
    }

    private fun collectFlacPcm(
        demux: MediaExtractor, format: MediaFormat, checkActive: () -> Unit,
    ): ByteArray {
        val rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        val channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        val encoding = if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
            format.getInteger(MediaFormat.KEY_PCM_ENCODING)
        } else AudioFormat.ENCODING_PCM_16BIT
        require(rate in 8000..48000 && channels in 1..2)
        require(encoding == AudioFormat.ENCODING_PCM_16BIT || encoding == AudioFormat.ENCODING_PCM_FLOAT)
        val sampleBytes = if (encoding == AudioFormat.ENCODING_PCM_FLOAT) 4 else 2
        val output = ByteBuffer.allocate(rate * channels * 2 * 8).order(ByteOrder.LITTLE_ENDIAN)
        val chunk = ByteBuffer.allocate(512 * 1024).order(ByteOrder.LITTLE_ENDIAN)
        val deadline = SystemClock.elapsedRealtime() + 10_000
        while (SystemClock.elapsedRealtime() < deadline) {
            checkActive()
            chunk.clear()
            val size = demux.readSampleData(chunk, 0)
            if (size < 0) {
                return BedtimeCueAudio.preparePcm(output.array().copyOf(output.position()), rate, channels, checkActive)
            }
            require(size > 0 && size <= chunk.capacity() && size % (sampleBytes * channels) == 0)
            require(size / sampleBytes <= output.remaining() / 2)
            chunk.position(0)
            chunk.limit(size)
            if (sampleBytes == 2) output.put(chunk)
            else while (chunk.hasRemaining()) {
                val sample = chunk.float
                require(sample.isFinite())
                output.putShort((sample.coerceIn(-1.0f, 1.0f) * 32767).toInt().toShort())
            }
            demux.advance()
        }
        throw IOException("The clip could not be decoded in time.")
    }

    private fun collect(demux: MediaExtractor, codec: MediaCodec, checkActive: () -> Unit): ByteArray {
        val pcm = ByteArrayOutputStream()
        val deadline = SystemClock.elapsedRealtime() + 10_000
        val info = MediaCodec.BufferInfo()
        var inputEnded = false
        var samplesPerSecond = 0
        var channels = 0
        while (SystemClock.elapsedRealtime() < deadline) {
            checkActive()
            if (!inputEnded) {
                val slot = codec.dequeueInputBuffer(10_000)
                if (slot >= 0) {
                    val inBuffer = requireNotNull(codec.getInputBuffer(slot))
                    inBuffer.clear()
                    val size = demux.readSampleData(inBuffer, 0)
                    inputEnded = size < 0
                    codec.queueInputBuffer(slot, 0, maxOf(size, 0),
                        if (inputEnded) 0 else demux.sampleTime,
                        if (inputEnded) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                    if (!inputEnded) demux.advance()
                }
            }
            when (val slot = codec.dequeueOutputBuffer(info, 10_000)) {
                MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    val output = codec.outputFormat
                    val rate = output.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    val count = output.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    val encoding = if (output.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                        output.getInteger(MediaFormat.KEY_PCM_ENCODING)
                    } else AudioFormat.ENCODING_PCM_16BIT
                    require(rate in 8000..48000 && count in 1..2 && encoding == AudioFormat.ENCODING_PCM_16BIT)
                    require(pcm.size() == 0 || (samplesPerSecond == rate && channels == count))
                    samplesPerSecond = rate
                    channels = count
                }
                else -> if (slot >= 0) {
                    try {
                        if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                            val budget = samplesPerSecond * channels * 2 * 8
                            require(samplesPerSecond > 0 && info.size <= budget - pcm.size())
                            val out = requireNotNull(codec.getOutputBuffer(slot))
                            out.position(info.offset)
                            out.limit(info.offset + info.size)
                            val bytes = ByteArray(info.size)
                            out.get(bytes)
                            pcm.write(bytes)
                        }
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                            return BedtimeCueAudio.preparePcm(pcm.toByteArray(), samplesPerSecond, channels, checkActive)
                        }
                    } finally {
                        codec.releaseOutputBuffer(slot, false)
                    }
                }
            }
        }
        throw IOException("The clip could not be decoded in time.")
    }
}
