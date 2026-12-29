#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Stage exact native notification resources only for ordinary admitted Android builds."""
import argparse
from pathlib import Path
import re
import runpy
import shutil
import xml.etree.ElementTree as ET

gate = runpy.run_path(str(Path(__file__).with_name("regular-locale-payload.py")))
require = gate["require"]
read = gate["read_regular"]
DEFAULT = "android/app/src/main/res/values"
OUTPUT = "android/app/src/regularLocaleNotifications"
PACKS = {"ocf_playback.xml": "android-playback-draft", "ocf_reminders.xml": "android-reminders-draft"}
LOCALES = {"es": "values-es", "pt-BR": "values-pt-rBR", "fr": "values-fr", "zh-Hans": "values-b+zh+Hans"}

def keys(content):
    parsed = ET.fromstring(content)
    rows = {}
    for element in parsed:
        if element.tag not in {"string", "plurals"}:
            continue
        name = element.attrib["name"]
        if name in rows:
            raise ValueError(f"Duplicate native copy ID: {name}")
        values = (
            {"text": element.text}
            if element.tag == "string"
            else {item.attrib["quantity"]: item.text for item in element}
        )
        if not values or any(not text or not text.strip() for text in values.values()):
            raise ValueError(f"Empty native copy: {name}")
        rows[name] = {
            amount: tuple(sorted(re.findall(r"%\d+\$[a-z]", text)))
            for amount, text in values.items()
        }
    return rows



def stage(root, channel, revision, version, code, digest, pins=None):
    require(channel in ("github-preview", "play", "fdroid"), "Ordinary Android channel required")
    require(root.is_dir() and not root.is_symlink() and not (root / ".git").exists()
            and not (root / ".git").is_symlink(), "Use a disposable source archive")
    expected = gate["receipt"](pins or gate["load_pins"](), channel, revision, version, code)
    raw = read(root, gate["RECEIPT"], gate["MAX_RECEIPT"])
    require(raw == gate["encode"](expected) and gate["sha"](raw) == digest, "Mismatched registered locale receipt")
    for group in ("english", "localized"):
        gate["verified_bytes"](root, expected[group])
    output = root
    for part in OUTPUT.split("/"):
        output = output / part
        require(not output.is_symlink(), "Symlinked native output")
    require(not output.exists(), "Native notification stage already exists")
    writes = {}
    # The locale marker is looked up dynamically, and optimized release builds
    # can otherwise remove it. Retain only this verified notification inventory.
    keep = {"@string/ocf_native_notification_locale"}
    for filename, source in PACKS.items():
        english = read(root, f"{DEFAULT}/{filename}")
        expected = keys(english)
        keep.update(
            f"@{item.tag}/{item.attrib['name']}" for item in ET.fromstring(english)
            if item.tag in {"string", "plurals"}
        )
        for locale, qualifier in LOCALES.items():
            material = read(root, f"localization/{source}/{locale}.xml")
            require(keys(material) == expected, f"Native notification resource contract mismatch: {locale}/{filename}")
            writes[f"{qualifier}/{filename}"] = material
    for locale, qualifier in {"en": "values", **LOCALES}.items():
        writes[f"{qualifier}/ocf_notification_locale.xml"] = (
            f'<resources><string name="ocf_native_notification_locale">{locale}</string></resources>\n').encode()
    writes["raw/ocf_native_notification_locale_keep.xml"] = (
        '<resources xmlns:tools="http://schemas.android.com/tools" '
        f'tools:keep="{",".join(sorted(keep))}"/>\n'
    ).encode()
    output.mkdir()
    try:
        for relative, data in writes.items():
            target = output / "res" / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("xb") as handle:
                handle.write(data)
    except Exception:
        shutil.rmtree(output)
        raise
    return sorted(writes)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("channel", choices=("github-preview", "play", "fdroid"))
    parser.add_argument("revision")
    parser.add_argument("version")
    parser.add_argument("code", type=int)
    parser.add_argument("digest")
    args = parser.parse_args()
    print("\n".join(stage(args.root, args.channel, args.revision, args.version, args.code, args.digest)))
