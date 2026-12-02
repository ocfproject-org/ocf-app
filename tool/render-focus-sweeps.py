#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Development only: render the two fixed v1 overlays from pinned OCF code."""
import argparse
import hashlib
import sys
from pathlib import Path

import numpy as np

p = argparse.ArgumentParser(description=__doc__)
p.add_argument("source", type=Path, help="Folder containing the pinned OCF directional_*.py")
p.add_argument("output", type=Path, help="Empty/generated output folder")
args = p.parse_args()
for name, digest in {
    "directional_texture.py": "15c36a2a70626a2bf6267318f4e27cd0c3fcad43d5a873abc36870331558e5f0",
    "directional_overlay.py": "0f5e7293457c2a8cee07183cccc3ef0f68d2a57f55f09fe6fbbf2c522683c5c1",
}.items():
    if hashlib.sha256((args.source / name).read_bytes()).hexdigest() != digest:
        p.error(f"{name} does not match the approved source")
sys.path.insert(0, str(args.source))
from directional_overlay import overlay

rate = 48000
duration = 34
args.output.mkdir(parents=True, exist_ok=True)
for name, direction in [("up", 1), ("down", -1)]:
    pcm = overlay(
        np.zeros((rate * duration, 2), dtype=np.float64),
        rate,
        [{"start": 0, "arrival": 30, "end": duration, "direction": direction}],
        seed=90210,
        gain_db=-42.0,
        envelope="gentle-full-width-v1",
    )
    if float(np.abs(pcm).max()) >= 0.10:
        raise RuntimeError("Sweep exceeds app mix headroom")
    target = args.output / f"focus-{name}.s16le"
    target.write_bytes(np.rint(pcm * 32768).astype("<i2").tobytes())
    print(name, float(np.abs(pcm).max()), target)
