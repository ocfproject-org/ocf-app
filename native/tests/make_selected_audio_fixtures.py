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
# Extra synthetic fixtures for the gated portable backend safety proof.
for codec, name, channels, hz in (
    ("libvorbis", "mono-vorbis.ogg", 1, 44100),
    ("libopus", "mono-opus.ogg", 1, 48000),
    ("libvorbis", "surround-vorbis.ogg", 6, 48000),
    ("libopus", "surround-opus.ogg", 6, 48000),
):
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(source),
                    "-ac", str(channels), "-ar", str(hz), "-c:a", codec,
                    str(folder / name)], check=True)
for name in ("vorbis", "opus"):
    original = (folder / f"{name}.ogg").read_bytes()
    damaged = bytearray(original)
    damaged[len(damaged)//2] ^= 1  # invalid CRC on an otherwise real file
    (folder / f"bad-{name}.ogg").write_bytes(damaged)
    (folder / f"cut-{name}.ogg").write_bytes(original[:-1])
    (folder / f"chain-{name}.ogg").write_bytes(original + original)
source.unlink()
if len(sys.argv) > 2:
    if sys.argv[2:] != ['--with-long-ogg-cancel']:
        raise ValueError("unexpected fixture option")
    # Highly compressible 10-minute synthetic silence. A real writer must
    # visibly start before cancellation, with bounded scratch output.
    for codec in ("vorbis", "opus"):
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "lavfi",
                        "-i", "anullsrc=r=48000:cl=stereo", "-t", "600",
                        "-c:a", f"lib{codec}", str(folder / f"long-{codec}.ogg")],
                       check=True)
