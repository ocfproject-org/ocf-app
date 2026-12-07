#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate matching soft test-tone WAVs, silent on the opposite channel."""
import argparse
import math
import struct
import wave
from pathlib import Path

RATE = 48000
FRAMES = int(RATE * 0.72)
RAMP = int(RATE * 0.035)
PEAK = 4096


def generate(folder: Path) -> None:
    for i, side in enumerate(("left", "right")):
        frames = bytearray()
        for sample in range(FRAMES):
            t = min(sample, FRAMES - 1 - sample, RAMP) / RAMP
            amplitude = PEAK * (1 - math.cos(math.pi * t)) / 2
            tone = round(amplitude * math.sin(2 * math.pi * 625 * sample / RATE))
            channels = [0, 0]
            channels[i] = tone
            frames.extend(struct.pack("<hh", *channels))
        with wave.open(str(folder / f"stereo-check-{side}.wav"), "wb") as wav:
            wav.setparams((2, 2, RATE, FRAMES, "NONE", "not compressed"))
            wav.writeframes(frames)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=Path("assets/starter"))
    generate(parser.parse_args().folder)
