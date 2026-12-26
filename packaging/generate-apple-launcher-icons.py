#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate Apple AppIcon catalogs from the existing OCF Cosmic Path vector."""
from decimal import Decimal
from pathlib import Path
import hashlib
import json
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
VECTOR = ROOT / "packaging/org.ocfproject.ocf.preview.svg"
MANIFEST = ROOT / "assets/branding/apple-app-icons.sha256"
CATALOGS = [ROOT / p / "Runner/Assets.xcassets/AppIcon.appiconset" for p in ("ios", "macos")]
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)


def catalog_sizes(catalog):
    sizes = {}
    for item in json.loads((catalog / "Contents.json").read_text())["images"]:
        width, height = map(Decimal, item["size"].split("x"))
        scale = Decimal(item["scale"].removesuffix("x"))
        assert width == height and width * scale == int(width * scale)
        size = int(width * scale)
        name = item["filename"]
        assert Path(name).name == name and sizes.get(name, size) == size
        sizes[name] = size
    return sizes


def main():
    # The original Android/Linux art has a rounded rect. Apple applies its own
    # icon mask. Extend the same existing cosmic gradient to the square canvas;
    # keep the stars, emblem geometry, palette and all authored layers intact.
    icon = ET.parse(VECTOR)
    bg = icon.getroot().find(f"{{{NS}}}rect")
    assert bg is not None and bg.attrib["width"] == bg.attrib["height"] == "1024"
    bg.attrib.pop("rx", None)
    bg.attrib.pop("ry", None)
    for part in icon.getroot():
        if part.attrib.get("clip-path") == "url(#ocf-legacy-tile)":
            part.attrib.pop("clip-path")
    full_master = ROOT / "assets/branding/ocf-app-icon-full-1024.png"
    outputs = [full_master]
    with tempfile.TemporaryDirectory() as d:
        tmp = Path(d)
        svg = tmp / "apple-icon.svg"
        master = tmp / "apple-icon.png"
        icon.write(svg, encoding="utf-8", xml_declaration=True)
        subprocess.run([
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(svg),
            "-frames:v", "1", "-threads", "1", str(master),
        ], check=True)
        width, height, opaque = subprocess.check_output([
            "identify", "-format", "%w %h %[opaque]", str(master)
        ], text=True).split()
        assert (width, height, opaque.lower()) == ("1024", "1024", "true")
        subprocess.run(["convert", str(master), "-filter", "Lanczos", "-resize", "1024x1024", "-strip", "PNG24:" + str(full_master)], check=True)
        for catalog in CATALOGS:
            for name, size in catalog_sizes(catalog).items():
                target = catalog / name
                # Native 1024 vector raster, never enlarge a smaller image.
                # RGB PNG (no alpha) is required for the iOS marketing icon;
                # use the same portable opaque artwork for both Apple targets.
                subprocess.run([
                    "convert", str(master), "-filter", "Lanczos", "-resize",
                    f"{size}x{size}", "-strip", "PNG24:" + str(target),
                ], check=True)
                outputs.append(target)
    paths = [VECTOR, *sorted(outputs)]
    MANIFEST.write_text("".join(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(ROOT).as_posix()}\n" for p in paths))


if __name__ == "__main__":
    main()
