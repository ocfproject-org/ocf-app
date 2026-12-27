#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate native Apple TV layers from the admitted OCF launcher vector.

Nothing is fetched; the exact wordmarked source and original Cosmic Path
identity are pinned. Generate into a disposable path, then inspect before
promoting PNGs. The native rehearsal compiles the checked-in asset catalog.
"""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "packaging/org.ocfproject.ocf.preview.svg"
ORIGINAL = ROOT / "assets/branding/ocf-cosmic-path-original.svg"
SOURCE_SHA = "0b82970a37bad759db1d6ef3e496507e05619d25e9bcdc2337bb6c9f7f574394"
ORIGINAL_SHA = "bc0b7a3db8acf86ff0937c47b8cf8aa388463ee9c584daaf5a3921f66df34749"
CATALOG = ROOT / "tvos/distribution/Assets.xcassets"
BRAND = "App Icon & Top Shelf Image.brandassets"
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)
INFO = {"author": "xcode", "version": 1}
LAYERS = ("Wordmark", "Emblem", "Background")  # front to back
SLOTS = (
    ("App Icon - App Store.imagestack", "primary-app-icon", 1280, 768, (1,)),
    ("App Icon.imagestack", "primary-app-icon", 400, 240, (1, 2)),
    ("Top Shelf Image.imageset", "top-shelf-image", 1920, 720, (1, 2)),
    ("Top Shelf Image Wide.imageset", "top-shelf-image-wide", 2320, 720, (1, 2)),
)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def tag(name):
    return f"{{{NS}}}{name}"


def write_json(path, **values):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({**values, "info": INFO}, indent=2) + "\n", encoding="utf-8")


def svg(layer, width, height):
    source = ET.parse(SOURCE).getroot()
    # Work in a 240-unit-high canvas; fit the 400x240 brand composition
    # uniformly inside the native wide shape (never stretch the emblem).
    units = width * 240 / height
    out = ET.Element(tag("svg"), width=str(width), height=str(height),
                     viewBox=f"0 0 {units:.6f} 240")
    out.append(deepcopy(source.find(tag("defs"))))
    if layer in ("Background", "Composite"):
        ET.SubElement(out, tag("rect"), width=str(units), height="240", fill="url(#cosmos)")
        # Derive the exact original star pattern and palette from the vector.
        for star in source.findall(tag("circle")):
            copy = deepcopy(star)
            copy.attrib.pop("clip-path", None)
            copy.set("cx", str(float(star.get("cx")) * units / 1024))
            copy.set("cy", str(float(star.get("cy")) * 240 / 1024))
            copy.set("r", str(float(star.get("r")) * 240 / 1024))
            out.append(copy)
    if layer in ("Emblem", "Wordmark", "Composite"):
        logo = source.find(f"{tag('g')}[@id='ocf-icon-emblem']")
        center = ET.SubElement(out, tag("g"), transform=f"translate({(units-400)/2:.6f} 0)")
        for which, identity, transform in (
                ("Emblem", "cosmic-path-figure", "translate(-28 9) scale(.29)"),
                ("Wordmark", "ocf-wordmark", "translate(154 -92) scale(.26)")):
            if layer in (which, "Composite"):
                group = ET.SubElement(center, tag("g"), transform=transform)
                group.append(deepcopy(logo.find(f"{tag('g')}[@id='{identity}']")))
    return ET.tostring(out, encoding="utf-8", xml_declaration=True)


def render(layer, width, height, output):
    with tempfile.TemporaryDirectory() as td:
        src = Path(td) / "layer.svg"
        png = Path(td) / "raw.png"
        src.write_bytes(svg(layer, width, height))
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(src),
                        "-frames:v", "1", "-threads", "1", str(png)], check=True)
        fmt = "PNG24:" if layer in ("Background", "Composite") else "PNG32:"
        subprocess.run(["convert", str(png), "-strip", fmt + str(output)], check=True)


def build(catalog):
    assert sha(SOURCE) == SOURCE_SHA and sha(ORIGINAL) == ORIGINAL_SHA
    brand = catalog / BRAND
    write_json(catalog / "Contents.json")
    write_json(brand / "Contents.json", assets=[
        {"idiom": "tv", "filename": name, "role": role, "size": f"{w}x{h}"}
        for name, role, w, h, _ in SLOTS])
    for name, role, w, h, scales in SLOTS:
        folder = brand / name
        if role == "primary-app-icon":
            write_json(folder / "Contents.json", layers=[
                {"filename": layer + ".imagestacklayer"} for layer in LAYERS])
            slots = []
            for layer in LAYERS:
                path = folder / (layer + ".imagestacklayer")
                write_json(path / "Contents.json")
                slots.append((layer, path / "Content.imageset"))
        else:
            slots = [("Composite", folder)]
        for layer, image_set in slots:
            images = [{"filename": f"{layer}-{scale}x.png", "idiom": "tv", "scale": f"{scale}x"}
                      for scale in scales]
            write_json(image_set / "Contents.json", images=images)
            for scale, item in zip(scales, images):
                render(layer, w*scale, h*scale, image_set / item["filename"])
    paths = sorted(p for p in catalog.rglob("*") if p.is_file())
    return "".join(f"{sha(p)}  {p.relative_to(catalog).as_posix()}\n" for p in paths)


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path, help="New empty owned .xcassets directory")
    args = parser.parse_args()
    if args.output.exists() and any(args.output.iterdir()):
        parser.error("refuse to overwrite an existing nonempty asset catalog")
    print(build(args.output), end="")
