#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Assert each compiled notification resource has all five language configurations."""
import json
from pathlib import Path
import re
import runpy
import sys
import xml.etree.ElementTree as ET

stage = runpy.run_path(str(Path(__file__).with_name("stage-android-notification-copy.py")))

def ids(root):
    expected = {("string", "ocf_native_notification_locale")}
    for filename in stage["PACKS"]:
        expected.update((item.tag, item.attrib["name"]) for item in
                        ET.parse(root / stage["DEFAULT"] / filename).getroot())
    return expected

def verify(root, format, text, config=None):
    wanted = ids(root)
    seen = {}
    key = None
    for line in text.splitlines():
        if format == "apk":
            match = re.match(r"^\s*resource\s+0x[0-9a-f]+\s+(?:[^:\s]+:)?(\w+)/(\w+)\b", line)
            locale = re.match(r"^\s*\(([^)]*)\)", line)
            value = None if not locale else {"": "default", "pt-rBR": "pt-BR", "b+zh+Hans": "zh-Hans"}.get(locale[1], locale[1])
        else:
            match = re.match(r"^\s*0x[0-9a-f]+\s+-\s+(\w+)/(\w+)\s*$", line)
            locale = re.match(r'^\s*locale:\s*"([^"]+)"', line)
            value = "default" if re.match(r"^\s*\(default\)", line) else (locale[1] if locale else None)
        if match:
            key = match.groups() if match.groups() in wanted else None
            if key:
                if key in seen:
                    raise ValueError(f"Duplicate native resource: {key}")
                seen[key] = set()
        elif value is not None and key:
            seen[key].add(value)
    for key in wanted:
        if seen.get(key) != {"default", "es", "pt-BR", "fr", "zh-Hans"}:
            raise ValueError(f"Missing or unexpected native resource configurations: {key} {seen.get(key)}")
    if format == "aab":
        rows = config["optimizations"]["splitsConfig"]["splitDimension"]
        if not any(row.get("value") == "LANGUAGE" and row.get("negate") is True for row in rows):
            raise ValueError("Admitted Play packages must not split languages")

if __name__ == "__main__":
    root, format, table, *config = sys.argv[1:]
    verify(Path(root), format, Path(table).read_text(), json.loads(Path(config[0]).read_text()) if config else None)
    print("Complete compiled notification locale inventory verified")
