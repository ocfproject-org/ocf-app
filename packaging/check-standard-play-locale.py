#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify the ordinary Play AAB does not inherit private locale staging."""
import argparse
from pathlib import Path
import re
import runpy
from zipfile import BadZipFile, ZipFile

FLUTTER = "base/assets/flutter_assets/"
ENGLISH = (
    "assets/personal/en-US.json",
    "assets/practice/affirmations.json",
    "assets/practice/morning-cues.json",
    "assets/catalog/documentation-index.json",
    "assets/catalog/function-guides.json",
)

# Share the current ordinary package authority, including its new receipt and
# historical cue inventory. Reject old private portable markers as well.
GATE = runpy.run_path(str(Path(__file__).resolve().with_name("regular-locale-payload.py")))
CHANGELOGS = ("assets/help/release-notes-es.json", "assets/help/release-notes-pt-BR.json", "assets/help/release-notes-fr.json", "assets/help/release-notes-zh-Hans.json")
HELP = ("assets/help/listening-help-es.json", "assets/help/listening-help-pt-BR.json", "assets/help/listening-help-fr.json", "assets/help/listening-help-zh-Hans.json")
PRIVACY = ("assets/legal/android-privacy-es.md", "assets/legal/android-privacy-pt-BR.md", "assets/legal/android-privacy-fr.md", "assets/legal/android-privacy-zh-Hans.md")
DOCUMENT_GROUPS = (CHANGELOGS, HELP, PRIVACY)
DOCUMENTS = tuple(path for group in DOCUMENT_GROUPS for path in group)
PRIVATE = re.compile(
    r"assets/(?:locale-release(?:/.*)?|help/listening-help-[^/]+\.json|"
    r"help/release-notes-[^/]+\.json|legal/android-privacy-[^/]+\.md)\Z"
)
NATIVE_MARKER = re.compile(r"assets/locale-(?:canary|package|release)(?:/.*)?\Z")


def registered_documents(source):
    """Recognize only exact explicitly registered Flutter document pairs."""
    manifest = GATE["read_regular"](source, "pubspec.yaml").decode("utf-8")
    registered = set()
    flutter = False
    assets = False
    for line in manifest.splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if not line[0].isspace():
            flutter = line == "flutter:"
            assets = False
        elif flutter and line.startswith("  ") and not line.startswith("    "):
            assets = line.strip() == "assets:"
        elif assets:
            match = re.fullmatch(r"    - ([^\s]+)", line)
            if match:
                registered.add(match.group(1))
    admitted = []
    for group in DOCUMENT_GROUPS:
        selected = tuple(path for path in group if path in registered)
        if selected and selected != group:
            raise ValueError("Incomplete localized document pair in exact App source: " + group[0])
        admitted.extend(selected)
    return tuple(admitted)


def check(bundle, source):
    """Check packaged copies against the independently supplied source tree."""
    if set(ENGLISH) != GATE["ENGLISH_PATHS"]:
        raise ValueError("English baseline policy differs from ordinary locale authority")
    # Registered Help, Privacy and changelog pairs are independent of locale
    # content-pack admission. Unregistered draft resources remain inadmissible.
    baseline = ENGLISH + registered_documents(source)
    with ZipFile(bundle) as archive:
        entries = archive.infolist()
        by_name = {entry.filename: entry for entry in entries}
        if len(by_name) != len(entries):
            raise ValueError("Duplicate Play archive member")
        for name in by_name:
            clean = name.removesuffix("/")
            parts = clean.split("/")
            if "\\" in name or any(part in ("", ".", "..") for part in parts):
                raise ValueError("Non-canonical Play archive member")
            if len(parts) >= 2 and NATIVE_MARKER.fullmatch("/".join(parts[1:])):
                raise ValueError(f"Non-Play locale payload in standard Play bundle: {name}")
            marker = "assets/flutter_assets/"
            if marker not in clean:
                continue
            member = clean.split(marker, 1)[1]
            if member in baseline:
                if name != FLUTTER + member:
                    raise ValueError(f"Non-Play locale payload in standard Play bundle: {name}")
            elif GATE["LOCALE_MEMBER"].fullmatch(member) or PRIVATE.fullmatch(member):
                raise ValueError(f"Non-Play locale payload in standard Play bundle: {name}")
        for member in baseline:
            try:
                authored = GATE["read_regular"](source, member)
                packed = GATE["archive_file"](archive, by_name, FLUTTER + member, GATE["MAX_ASSET"])
            except ValueError as exc:
                raise ValueError(f"English or registered document baseline missing or changed: {member}") from exc
            if packed != authored:
                raise ValueError(f"English or registered document baseline missing or changed: {member}")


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
    print("PASS: exact English and registered document bytes; no private locale asset or receipt in standard Play AAB")


if __name__ == "__main__":
    main()
