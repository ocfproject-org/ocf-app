#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify that visible localized release notes bind to current source entries."""
import argparse
import hashlib
import json
import re
from pathlib import Path

RELEASE_ID = re.compile(r"^0\.1\.0-alpha\.\d+(?:\.\d+)?$")
SUPPORTED = ("es", "pt-BR", "fr", "zh-Hans")


def parse_release_notes(text):
    """Match the app reader's literal heading, wrapped paragraph and bullet rules."""
    entries = {}
    title = None
    blocks = []
    paragraph = []

    def finish_block():
        if paragraph:
            blocks.append(" ".join(paragraph))
            paragraph.clear()

    def finish_release():
        finish_block()
        if title and blocks:
            version = title.split(" ", 1)[0]
            if not RELEASE_ID.fullmatch(version) or version in entries:
                raise ValueError(f"Unknown or duplicate release heading: {title}")
            entries[version] = {"title": title, "blocks": blocks.copy()}
        blocks.clear()

    for line in text.split("\n"):
        if line.startswith("## "):
            finish_release()
            heading = line[3:].strip()
            title = None if heading.lower() == "unreleased" else heading
        elif title is not None:
            content = line.strip()
            if not content:
                finish_block()
            elif content.startswith("- "):
                finish_block()
                paragraph.append("• " + content[2:])
            else:
                paragraph.append(content)
    finish_release()
    if not entries:
        raise ValueError("No release entries in the exact English source")
    return entries


def fingerprint(title, blocks):
    """Use the same compact UTF-8 JSON array as the Dart runtime."""
    before = json.dumps([title, *blocks], ensure_ascii=False, separators=(",", ":"))
    return hashlib.sha256(before.encode()).hexdigest()


def validate(source, pack, locale, required=()):
    if (
        not isinstance(pack, dict)
        or type(pack.get("schema")) is not int
        or pack["schema"] != 1
        or pack.get("locale") != locale
    ):
        raise ValueError(f"Unsupported or mismatched {locale} localized note pack")
    translations = pack.get("notes")
    if not isinstance(translations, dict):
        raise ValueError(f"Missing {locale} note records")
    errors = []
    for version in required or source:
        original = source.get(version)
        localized = translations.get(version)
        if original is None:
            errors.append(f"{version}: not in the exact English source")
        elif not isinstance(localized, dict):
            digest = fingerprint(original["title"], original["blocks"])
            errors.append(f"{version}: missing {locale} translation (expected source_sha256 {digest})")
        elif (
            localized.get("source_sha256")
            != fingerprint(original["title"], original["blocks"])
        ):
            digest = fingerprint(original["title"], original["blocks"])
            errors.append(f"{version}: {locale} source receipt does not match (expected {digest})")
        elif (
            not isinstance(localized.get("title"), str)
            or not localized["title"].startswith(version + " ")
            or (
                " · " in original["title"]
                and not localized["title"].endswith(
                    " · " + original["title"].rsplit(" · ", 1)[1]
                )
            )
            or not isinstance(localized.get("blocks"), list)
            or len(localized["blocks"]) != len(original["blocks"])
            or any(not isinstance(block, str) or not block.strip() for block in localized["blocks"])
        ):
            errors.append(f"{version}: {locale} release identity or paragraph shape changed")
    if errors:
        raise ValueError("\n".join(errors))


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate note-pack JSON key: {key}")
        result[key] = value
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--changelog", type=Path, default=Path("CHANGELOG.md"))
    parser.add_argument("--pack", type=Path, required=True)
    parser.add_argument("--locale", choices=SUPPORTED, required=True)
    parser.add_argument(
        "--require-version",
        action="append",
        default=[],
        help="verify this exact version; repeat for several versions (default: all source entries)",
    )
    args = parser.parse_args()
    try:
        source = parse_release_notes(args.changelog.read_text(encoding="utf-8"))
        pack = json.loads(args.pack.read_text(encoding="utf-8"), object_pairs_hook=_unique_object)
        validate(source, pack, args.locale, args.require_version)
    except (ValueError, OSError) as error:
        parser.exit(1, f"{error}\n")
    print(f"{args.locale}: {len(args.require_version or source)} release entries verified")


if __name__ == "__main__":
    main()
