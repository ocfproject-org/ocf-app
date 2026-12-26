#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare and check exact provisional locale payloads for ordinary native builds.

This is a data gate, not a runtime admission, signature or publication tool.
The ordinary target must independently verify native package identity, version,
signer, distribution permissions, runtime language selection and English parity.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import stat
import sys
import zipfile


HERE = Path(__file__).resolve().parent
PIN_FILE = HERE / "regular-locale-pins.json"
LOCALES = ("es", "pt-BR", "fr")
PACKAGES = {
    "github-preview": "org.ocfproject.ocf.preview",
    "play": "org.ocfproject.ocf",
    "private-labs": "org.ocfproject.ocf.labs",
    "github-linux-deb": "ocf-preview",
    "github-windows-preview": "ocf_preview.exe",
    "apple-macos-preview": "org.ocfproject.ocfPreview",
    "apple-ios-preview": "org.ocfproject.ocfPreview",
    "apple-ios-production": "org.ocfproject.ocf",
    "apple-macos-production": "org.ocfproject.ocf",
}
DESKTOP_CHANNELS = {"github-linux-deb", "github-windows-preview"}
APPLE_CHANNELS = {channel for channel in PACKAGES if channel.startswith("apple-")}
RECEIPT = "assets/locale-package/receipt.json"
PREFIXES = {"apk": "assets/flutter_assets/", "aab": "base/assets/flutter_assets/"}
HEX40 = re.compile(r"[0-9a-f]{40}\Z")
HEX64 = re.compile(r"[0-9a-f]{64}\Z")
MAX_ASSET = 8 << 20
MAX_RECEIPT = 16 << 10
ENGLISH_PATHS = {
    "assets/personal/en-US.json",
    "assets/practice/affirmations.json",
    "assets/practice/morning-cues.json",
    "assets/catalog/documentation-index.json",
    "assets/catalog/function-guides.json",
}
LOCALIZED_PATHS = {
    f"assets/{prefix}{locale}.json"
    for locale in LOCALES
    for prefix in (
        "personal/provisional/",
        "practice/affirmations-",
        "practice/morning-cues-",
        "catalog/function-locales-draft/",
        "catalog/function-locales-draft/browse-cues-",
        "catalog/function-locales-draft/cue-prose-",
        "catalog/function-locales-draft/guide-supplement-",
        "catalog/preparation-locales-draft/",
    )
} | {"assets/practice/historical-morning-cues.json"}
LOCALE_MEMBER = re.compile(
    r"assets/(?:personal/provisional(?:/.*)?|catalog/(?:function|preparation)-locales-draft(?:/.*)?"
    r"|locale-(?:canary|package)(?:/.*)?|practice/(?:affirmations|morning-cues)-[^/]+\.json"
    r"|practice/historical-morning-cues\.json)\Z"
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique_keys(pairs):
    data = {}
    for key, value in pairs:
        require(key not in data, "Duplicate JSON key: " + key)
        data[key] = value
    return data


def decode(raw):
    return json.loads(raw, object_pairs_hook=unique_keys)


def encode(value):
    return (json.dumps(value, sort_keys=True, separators=(",", ":")) + "\n").encode()


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def validate_pins(pins):
    require(type(pins) is dict and set(pins) == {
        "schema", "locale_order", "provenance", "english", "localized"
    }, "Unexpected locale pin schema")
    require(type(pins["schema"]) is int and pins["schema"] == 1 and
            pins["locale_order"] == list(LOCALES), "Expected the exact three-locale projection")
    provenance = pins["provenance"]
    require(type(provenance) is dict and set(provenance) == {
        "app_draft", "app_canonical", "core", "affirmations_audio", "historical_audio", "core_fr"
    } and all(isinstance(value, str) and HEX40.fullmatch(value)
              for value in provenance.values()), "Expected exact source revisions")
    for key, paths in (("english", ENGLISH_PATHS), ("localized", LOCALIZED_PATHS)):
        p = pins[key]
        require(type(p) is dict and set(p) == paths and
                all(isinstance(value, str) and HEX64.fullmatch(value) for value in p.values()),
                "Missing, unexpected or unpinned " + key + " locale resources")
    return pins


def load_pins():
    return validate_pins(decode(PIN_FILE.read_bytes()))


def receipt(pins, channel, app_revision, version_name, version_code):
    validate_pins(pins)
    require(channel in PACKAGES, "Unknown ordinary distribution channel")
    require(isinstance(app_revision, str) and HEX40.fullmatch(app_revision),
            "Expected an exact target App commit")
    pattern = (r"0\.1\.0-labs\.[1-9][0-9]{0,8}" if channel == "private-labs" else
               r"0\.1\.0-alpha\.[1-9][0-9]{0,8}(?:\.[1-9][0-9]{0,8})?")
    require(isinstance(version_name, str) and re.fullmatch(pattern, version_name),
            "Expected the exact channel version")
    require(type(version_code) is int and 0 < version_code <= 2100000000,
            "Invalid native build number")
    if channel == "private-labs":
        require(version_code == 5000 + int(version_name.rsplit(".", 1)[-1]),
                "Unexpected private Labs version code")
    if channel == "github-preview":
        require(version_name.count(".") == 3 and
                version_code == 2000 + int(version_name.rsplit(".", 1)[-1]),
                "Unexpected ordinary Preview version code")
    if channel in DESKTOP_CHANNELS:
        require(version_name.count(".") == 3 and
                (channel != "github-windows-preview" or version_code <= 65535),
                "Invalid desktop version or build number")
    if channel in APPLE_CHANNELS:
        require(version_name.count(".") == 3 and version_code <= 9999 and
                version_code == int(version_name.rsplit(".", 1)[-1]),
                "Apple build must match the regular Alpha version")
    return {
        "schema": 1,
        "channel": channel,
        "package": PACKAGES[channel],
        "status": "provisional-text",
        "official_localized_audio_available": False,
        "locales": list(LOCALES),
        "app_revision": app_revision,
        "version_name": version_name,
        "version_code": version_code,
        "provenance": pins["provenance"],
        "english": pins["english"],
        "localized": pins["localized"],
    }


def read_regular(root, relative, limit=MAX_ASSET):
    require(root.is_dir() and not root.is_symlink(), "Expected a real source directory")
    path = root
    for part in relative.split("/"):
        path = path / part
        require(not path.is_symlink(), "Refusing symlinked asset: " + relative)
    require(path.is_file() and 0 < path.stat().st_size <= limit,
            "Absent, empty or oversized asset: " + relative)
    with path.open("rb") as handle:
        raw = handle.read(limit + 1)
    require(0 < len(raw) <= limit, "Oversized asset: " + relative)
    return raw


def verified_bytes(root, mapping):
    result = {}
    for path, digest in sorted(mapping.items()):
        raw = read_regular(root, path)
        require(sha(raw) == digest, "Resource differs from reviewed bytes: " + path)
        result[path] = raw
    return result


def stage_payload(app_root, source_root, output, expected):
    """Copy the pair only to a fresh output; leave both input trees untouched."""
    require(not output.exists() and not output.is_symlink(), "Expected a new output directory")
    # Complete verification before creating any output. No fallback or partial pair.
    verified_bytes(app_root, expected["english"])
    payload = verified_bytes(source_root, expected["localized"])
    payload[RECEIPT] = encode(expected)
    output.mkdir(mode=0o700)
    try:
        for relative, raw in payload.items():
            dest = output / relative
            dest.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
            with dest.open("xb") as handle:
                handle.write(raw)
    except Exception:
        shutil.rmtree(output)
        raise


def archive_file(archive, rows, name, limit):
    item = rows.get(name)
    require(item is not None and not item.is_dir() and
            not stat.S_ISLNK(item.external_attr >> 16) and 0 < item.file_size <= limit,
            "Missing, invalid or oversized archive member: " + name)
    with archive.open(item) as handle:
        raw = handle.read(limit + 1)
    require(0 < len(raw) <= limit, "Oversized archive member: " + name)
    return raw


def verify_archive(archive, archive_format, expected):
    require(archive_format in PREFIXES and
            (expected["channel"] == "play" or
             (expected["channel"] in ("github-preview", "private-labs") and archive_format == "apk")),
            "Expected a Preview APK or Play AAB/base APK")
    prefix = PREFIXES[archive_format]
    allowed = set(expected["localized"]) | {RECEIPT}
    rows = {}
    for item in archive.infolist():
        name = item.filename
        clean = name.removesuffix("/")
        require(clean and not clean.startswith("/") and "\\" not in clean and
                all(part not in ("", ".", "..") for part in clean.split("/")),
                "Noncanonical archive member: " + name)
        require(name not in rows, "Duplicate archive member: " + name)
        rows[name] = item
        marker = "assets/flutter_assets/"
        if marker in clean:
            key = clean.split(marker, 1)[1]
            if LOCALE_MEMBER.fullmatch(key):
                if item.is_dir():
                    require(clean.startswith(prefix) and any(
                        path.startswith(key + "/") for path in allowed
                    ), "Unexpected locale directory: " + name)
                else:
                    require(clean == prefix + key and key in allowed,
                            "Unexpected locale member: " + name)
    actual = archive_file(archive, rows, prefix + RECEIPT, MAX_RECEIPT)
    require(actual == encode(expected), "Locale receipt differs from expected exact bytes")
    for path, digest in {**expected["english"], **expected["localized"]}.items():
        raw = archive_file(archive, rows, prefix + path, MAX_ASSET)
        require(sha(raw) == digest, "Archive resource differs from reviewed bytes: " + path)


def verify_native_tree(root, expected, channels):
    require(expected["channel"] in channels, "Unexpected native package channel")
    allowed = set(expected["localized"]) | {RECEIPT}
    for path in root.rglob("*"):
        key = path.relative_to(root).as_posix()
        if LOCALE_MEMBER.fullmatch(key):
            require(not path.is_symlink() and
                    (any(member.startswith(key + "/") for member in allowed)
                     if path.is_dir() else key in allowed),
                    "Unexpected native locale member: " + key)
    require(read_regular(root, RECEIPT, MAX_RECEIPT) == encode(expected),
            "Native locale receipt differs from expected exact bytes")
    verified_bytes(root, {**expected["english"], **expected["localized"]})


def verify_desktop_tree(root, expected):
    verify_native_tree(root, expected, DESKTOP_CHANNELS)


def verify_apple_tree(root, expected):
    verify_native_tree(root, expected, APPLE_CHANNELS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--channel", choices=PACKAGES, required=True)
    parser.add_argument("--app-revision", required=True)
    parser.add_argument("--version-name", required=True)
    parser.add_argument("--version-code", required=True, type=int)
    commands = parser.add_subparsers(dest="command", required=True)
    stage = commands.add_parser("stage")
    stage.add_argument("--app-root", required=True, type=Path)
    stage.add_argument("--source-root", required=True, type=Path)
    stage.add_argument("--output", required=True, type=Path)
    verify = commands.add_parser("verify")
    verify.add_argument("--archive-format", choices=PREFIXES, required=True)
    verify.add_argument("archive", type=Path)
    desktop = commands.add_parser("verify-desktop-tree")
    desktop.add_argument("flutter_assets", type=Path)
    apple = commands.add_parser("verify-apple-tree")
    apple.add_argument("flutter_assets", type=Path)
    args = parser.parse_args()
    try:
        expected = receipt(load_pins(), args.channel, args.app_revision,
                           args.version_name, args.version_code)
        if args.command == "stage":
            stage_payload(args.app_root, args.source_root, args.output, expected)
            print("Verified paired text payload staged; ordinary app activation is not verified.")
        elif args.command == "verify-desktop-tree":
            verify_desktop_tree(args.flutter_assets, expected)
            print("Exact desktop locale bytes verified; runtime admission remains separate.")
        elif args.command == "verify-apple-tree":
            verify_apple_tree(args.flutter_assets, expected)
            print("Exact Apple locale bytes verified; bundle identity and runtime admission remain separate.")
        else:
            with zipfile.ZipFile(args.archive) as archive:
                verify_archive(archive, args.archive_format, expected)
            print("Static payload verified; native identity, signer and runtime require separate checks.")
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        print(f"Locale payload rejected: {error}", file=sys.stderr)
        raise SystemExit(1) from None


if __name__ == "__main__":
    main()
