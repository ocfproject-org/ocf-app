#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Create the common OCF wordmarked launcher master and desktop rasters."""
from copy import deepcopy
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
ORIGINAL = ROOT / "assets/branding/ocf-cosmic-path-original.svg"
MASTER = ROOT / "packaging/org.ocfproject.ocf.preview.svg"
PNG = ROOT / "assets/branding/ocf-app-icon-1024.png"
ICO = ROOT / "windows/runner/resources/app_icon.ico"
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)


def tag(name):
    return f"{{{NS}}}{name}"


def main():
    tree = ET.parse(ORIGINAL)
    root = tree.getroot()
    original = root.find(tag("g"))
    assert original is not None and original.find(tag("g")) is not None
    root.remove(original)
    # Leave the Cosmic Path artwork intact inside its original transform. Scale
    # the whole figure uniformly to leave a clean lower field for the wordmark.
    emblem = ET.SubElement(root, tag("g"), id="ocf-icon-emblem")
    figure = ET.SubElement(emblem, tag("g"), id="cosmic-path-figure",
                           transform="translate(112.64 -10) scale(.78)")
    figure.append(deepcopy(original))
    # Geometric vector letters, not a host-font-dependent text rendering.
    # OCF stays readable at small launcher sizes and inside adaptive masks.
    wordmark = ET.SubElement(emblem, tag("g"), id="ocf-wordmark", fill="none",
                             stroke="#edf4ff", **{"stroke-width": "27", "stroke-linecap": "round", "stroke-linejoin": "round"})
    ET.SubElement(wordmark, tag("rect"), x="268", y="778", width="130", height="145", rx="46")
    ET.SubElement(wordmark, tag("path"), d="M 573 801 Q 553 778 518 778 Q 452 778 452 850 Q 452 923 518 923 Q 553 923 573 900")
    ET.SubElement(wordmark, tag("path"), d="M 629 923 V 778 H 756 M 629 850 H 733")
    # Clip the legacy rounded tile so the star dots cannot float outside it.
    defs = root.find(tag("defs"))
    assert defs is not None
    clip = ET.SubElement(defs, tag("clipPath"), id="ocf-legacy-tile")
    ET.SubElement(clip, tag("rect"), width="1024", height="1024", rx="225")
    # Keep direct layers available to the existing Android adaptive split.
    for element in root:
        if element.tag in (tag("rect"), tag("circle")):
            element.set("clip-path", "url(#ocf-legacy-tile)")
    tree.write(MASTER, encoding="utf-8", xml_declaration=True)
    with tempfile.TemporaryDirectory() as d:
        rendered = Path(d) / "master.png"
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(MASTER),
                        "-frames:v", "1", "-threads", "1", str(rendered)], check=True)
        subprocess.run(["convert", str(rendered), "-strip", "PNG32:" + str(PNG)], check=True)
        subprocess.run(["convert", str(PNG), "-define", "icon:auto-resize=256,128,64,48,32,16", str(ICO)], check=True)


if __name__ == "__main__":
    main()
