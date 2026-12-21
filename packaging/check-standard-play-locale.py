#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify the ordinary Play AAB does not inherit private locale staging."""
import argparse
from pathlib import Path
import re
from zipfile import BadZipFile, ZipFile

FLUTTER = "base/assets/flutter_assets/"
ENGLISH = (
    "assets/personal/en-US.json",
    "assets/practice/affirmations.json",
    "assets/practice/morning-cues.json",
    "assets/catalog/documentation-index.json",
    "assets/catalog/function-guides.json",
)

# Store admission, if implemented, needs its own production authority.
# Neither Android Preview's receipt nor the direct portable receipt is that.
PRIVATE = re.compile(
    r"^assets/(?:locale-canary/|locale-release/portable-receipt\.json$|"
    r"personal/provisional/|catalog/(?:function|preparation)-locales-draft/|"
    r"practice/(?:affirmations|morning-cues)-[^/]+\.json$|"
    r"help/(?:listening-help|release-notes)-[^/]+\.json$|"
    r"legal/android-privacy-[^/]+\.md$)"
)


def check(bundle, source):
    """Check packaged copies against the independently supplied source tree."""
    with ZipFile(bundle) as archive:
        entries = archive.infolist()
        by_name = {entry.filename: entry for entry in entries}
        if len(by_name) != len(entries):
            raise ValueError("Duplicate Play archive member")
        for name in by_name:
            parts = name.rstrip("/").split("/")
            if "\\" in name or any(part in ("", ".", "..") for part in parts):
                raise ValueError("Non-canonical Play archive member")
            if len(parts) >= 4 and parts[1:3] == ["assets", "flutter_assets"]:
                member = "/".join(parts[3:])
                if PRIVATE.match(member):
                    raise ValueError(f"Non-Play locale payload in standard Play bundle: {name}")
        for member in ENGLISH:
            authored = (source / member).read_bytes()
            entry = by_name.get(FLUTTER + member)
            if (entry is None or entry.file_size != len(authored) or
                    archive.read(entry) != authored):
                raise ValueError(f"English baseline missing or changed: {member}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--english-source", type=Path, required=True,
                        help="exact App source tree selected independently of the AAB")
    args = parser.parse_args()
    try:
        check(args.bundle, args.english_source)
    except (ValueError, OSError, BadZipFile) as exc:
        parser.error(str(exc))
    print("PASS: exact English file bytes; no private locale asset or receipt in standard Play AAB")


if __name__ == "__main__":
    main()
