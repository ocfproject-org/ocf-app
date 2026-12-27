#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Build the Android TV launcher tile from the established OCF icon artwork."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
ICON = ROOT / "assets/branding/ocf-app-icon-full-1024.png"
BANNER = ROOT / "android/app/src/main/res/drawable-xhdpi/ocf_tv_banner.png"
BANNER.parent.mkdir(parents=True, exist_ok=True)

# Android TV requires an xhdpi 320 x 180 banner with the app name in the graphic.
# OCF is a fixed brand name, not translated control text. Preserve the original
# emblem/master; the extra lettering uses the DejaVu Sans Bold system font.
subprocess.run(
    [
        "convert", "-size", "320x180", "xc:#081127",
        "(", str(ICON), "-resize", "146x146", ")", "-geometry", "+8+17",
        "-composite", "-font", "DejaVu-Sans-Bold", "-fill", "#f4f7ff",
        "-pointsize", "20", "-annotate", "+160+64", "OPEN",
        "-pointsize", "14", "-annotate", "+160+87", "CONSCIOUSNESS",
        "-pointsize", "17", "-annotate", "+160+112", "FUNCTIONS",
        "-strip", "PNG24:" + str(BANNER),
    ],
    check=True,
)
