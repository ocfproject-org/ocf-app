#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Create Android launcher resources from the bundled OCF Cosmic Path art."""
from copy import deepcopy
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)

def tag(name):
    return f"{{{NS}}}{name}"

source = ET.parse(ROOT / "packaging/org.ocfproject.ocf.preview.svg").getroot()
defs = source.find(tag("defs"))
emblem = source.find(tag("g"))
assert defs is not None and emblem is not None

def layer(*parts):
    root = ET.Element(tag("svg"), dict(source.attrib))
    for part in parts:
        root.append(deepcopy(part))
    return root

# The launcher applies its own mask; keep the background full bleed and the
# entire emblem centered at 70% scale, within the central adaptive safe zone.
background = layer(defs, *(x for x in source if x.tag in (tag("rect"), tag("circle"))))
background.find(tag("rect")).attrib.pop("rx")
for part in background:
    if part.attrib.get("clip-path") == "url(#ocf-legacy-tile)":
        part.attrib.pop("clip-path")
foreground = layer(defs)
ET.SubElement(foreground, tag("g"), transform="translate(153.6 153.6) scale(.70)").append(deepcopy(emblem))
mono = layer()
group = ET.SubElement(mono, tag("g"), transform="translate(153.6 153.6) scale(.70)")
figure = next(x for x in emblem if x.attrib.get("id") == "cosmic-path-figure")
original = figure.find(tag("g"))
assert original is not None
figure_group = ET.SubElement(group, tag("g"), transform=figure.attrib["transform"])
emblem_group = ET.SubElement(figure_group, tag("g"), transform=original.attrib["transform"])
for x in original.find(tag("g")):
    attrs = dict(x.attrib)
    if x.tag == tag("circle") and attrs.get("fill") == "none":
        attrs.update(stroke="#fff", **{"stroke-width": "7"})
    elif x.tag == tag("path") and attrs.get("stroke") == "url(#ribbon)":
        attrs.update(stroke="#fff", **{"stroke-width": "20"})
    elif x.tag == tag("path") and "stroke" not in attrs:
        attrs["fill"] = "#fff"
    else:
        continue
    attrs.pop("opacity", None)
    ET.SubElement(emblem_group, x.tag, attrs)
wordmark = deepcopy(next(x for x in emblem if x.attrib.get("id") == "ocf-wordmark"))
wordmark.set("stroke", "#fff")
group.append(wordmark)

with tempfile.TemporaryDirectory() as tmp:
    work = Path(tmp)
    for name, svg in (
        ("ocf_icon_background", background),
        ("ocf_icon_foreground", foreground),
        ("ocf_icon_monochrome", mono),
    ):
        path = work / f"{name}.svg"
        ET.ElementTree(svg).write(path, encoding="utf-8", xml_declaration=True)
        subprocess.run([
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(path),
            "-frames:v", "1", "-threads", "1", str(work / f"{name}.png"),
        ], check=True)
    for density, legacy, adaptive in [
        ("mdpi", 48, 108), ("hdpi", 72, 162), ("xhdpi", 96, 216),
        ("xxhdpi", 144, 324), ("xxxhdpi", 192, 432),
    ]:
        def resize(image, target, size):
            target.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run([
                "convert", str(image), "-filter", "Lanczos", "-resize",
                f"{size}x{size}", "-strip", "PNG32:" + str(target),
            ], check=True)
        resize(ROOT / "assets/branding/ocf-app-icon-1024.png",
               RES / f"mipmap-{density}/ic_launcher.png", legacy)
        for name in ("ocf_icon_background", "ocf_icon_foreground", "ocf_icon_monochrome"):
            resize(work / f"{name}.png", RES / f"drawable-{density}/{name}.png", adaptive)
