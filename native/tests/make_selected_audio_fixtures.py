#!/usr/bin/env python3
"""Generate deterministic nonmusical 2-second mono/stereo codec smoke fixtures."""
from pathlib import Path
import math
import struct
import subprocess
import sys
import wave

folder = Path(sys.argv[1])
folder.mkdir(parents=True, exist_ok=True)
source = folder / "source.wav"
rate = 48000
with wave.open(str(source), "wb") as output:
    output.setparams((2, 2, rate, 0, "NONE", "not compressed"))
    output.writeframes(b"".join(struct.pack("<hh",
        round(9000 * math.sin(2 * math.pi * 511 * frame / rate)),
        round(6000 * math.sin(2 * math.pi * 743 * frame / rate + .8)))
        for frame in range(2 * rate)))
for codec, name in (("aac", "aac.m4a"), ("alac", "alac.m4a"),
                    ("libvorbis", "vorbis.ogg"), ("libopus", "opus.ogg")):
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(source),
                    "-c:a", codec, str(folder / name)], check=True)
source.unlink()
