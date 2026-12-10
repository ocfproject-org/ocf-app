#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify the 1–3 s WAV exported from the generated stereo picker fixture."""
import math
import struct
import sys
import wave


def check(path: str) -> None:
    with wave.open(path, "rb") as wav:
        rate = wav.getframerate()
        frames = wav.getnframes()
        if (wav.getnchannels(), wav.getsampwidth(), rate, frames) != (2, 2, 48000, 96000):
            raise SystemExit("Expected a 2-second, 48 kHz stereo PCM16 WAV")
        # Ignore edge tapers but check that the complete body is present.
        pcm = wav.readframes(frames)
        if len(pcm) != frames * 4:
            raise SystemExit("WAV data is truncated")
    samples = list(struct.iter_unpack("<hh", pcm))
    for second, frequencies in enumerate(((440, 470), (540, 570))):
        # Avoid edge tapers and the marker transition.
        middle = samples[second * rate + rate // 4:second * rate + 3 * rate // 4]
        for channel, wanted in enumerate(frequencies):
            def amplitude(hz: int) -> float:
                angle = 2 * math.pi * hz / rate
                real = sum(row[channel] * math.cos(i * angle) for i, row in enumerate(middle))
                imag = sum(row[channel] * math.sin(i * angle) for i, row in enumerate(middle))
                return 2 * math.hypot(real, imag) / len(middle)

            target = amplitude(wanted)
            if target < 500 or amplitude(frequencies[1 - channel]) > target / 20:
                raise SystemExit(f"Output second {second + 1}, channel {channel + 1} lacks isolated {wanted} Hz audio")
    print("Verified ordered 1–3 s stereo excerpt: 440/470 then 540/570 Hz")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: check_excerpt.py exported-excerpt.wav")
    check(sys.argv[1])
