#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Static package-bound gate. Never builds, signs, installs, or publishes an APK."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import runpy
import subprocess
import sys
import zipfile

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent / "tool"
STAGE = runpy.run_path(str(TOOLS / "stage-private-locale-preview.py"))
AUDIO = json.loads((TOOLS / "practice_affirmation_preview_pin.json").read_text())
IDENTITY = "org.ocfproject.ocf.preview"
PAIR = ("es", "pt-BR")
LOCALE_MARKERS = (*PAIR, ",".join(PAIR))
LABEL = "OCF Preview (Language Test)"
PREFIX = "assets/flutter_assets/"
RECEIPT = "assets/locale-canary/receipt.json"
ENGLISH = {
    "assets/personal/en-US.json": STAGE["ENGLISH_SHA"],
    "assets/practice/affirmations.json": STAGE["PRACTICE_ENGLISH_SHA"],
    "assets/practice/morning-cues.json": "ff23a290c950895b69ddcb046586f14339ba9256222ae233ec8e1a0235894935",
    "assets/catalog/documentation-index.json": STAGE["GUIDE_INDEX_SHA"],
    "assets/catalog/function-guides.json": STAGE["GUIDE_DETAIL_SHA"],
}
HEX40 = re.compile(r"[0-9a-f]{40}\Z")
HEX64 = re.compile(r"[0-9a-f]{64}\Z")
DRAFT_PATH = re.compile(
    r"(?:assets/(?:personal/provisional|catalog/(?:function|preparation)-locales-draft|locale-canary)/.+"
    r"|assets/practice/(?:affirmations|morning-cues)-[^/]+\.json)\Z"
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def pinned_drafts(locale):
    row = STAGE["LANGUAGES"][locale]
    return {
        f"assets/personal/provisional/{locale}.json": row["personal"],
        f"assets/practice/morning-cues-{locale}.json": row["morning"],
        f"assets/practice/affirmations-{locale}.json": row["affirmations"],
        f'{STAGE["PREPARATION_ASSET_DIRECTORY"]}/{locale}.json': STAGE["PREPARATION_PINS"][locale],
        **{
            f"assets/catalog/function-locales-draft/{name}.json": digest
            for name, digest in STAGE["GUIDE_PINS"].items()
            if name == locale or name.endswith(f"-{locale}")
        },
    }


def expected_receipt(locale, app_revision, website_revision, version_name, version_code):
    require(locale in LOCALE_MARKERS, "Unexpected Preview locale marker")
    tags = tuple(locale.split(","))
    language_fields = ({"schema": 1, "locale": tags[0]} if len(tags) == 1
                       else {"schema": 2, "locales": list(PAIR)})
    return {
        **language_fields, "channel": "android-preview-locale", "package": IDENTITY,
        "status": "provisional", "version_name": version_name,
        "version_code": version_code, "app_revision": app_revision,
        "core_revision": STAGE["CORE_REVISION"], "audio_revision": AUDIO["revision"],
        "website_revision": website_revision,
        "assets": {path: digest for tag in tags for path, digest in pinned_drafts(tag).items()},
    }


def unique_keys(pairs):
    result = {}
    for name, value in pairs:
        require(name not in result, "Duplicate JSON receipt key")
        result[name] = value
    return result


def verify_archive(archive, expected):
    assets = {**ENGLISH, **expected["assets"]}
    counts = {}
    for row in archive.infolist():
        # Reject ambiguous interpretations of any package members, even
        # outside the localized payload.
        name = row.filename
        key = name.removeprefix(PREFIX)
        require(not name.startswith("/") and "\\" not in name and
                all(part not in (".", "..") for part in name.split("/")),
                "Non-canonical APK path")
        require(name not in counts, f"Duplicate APK member: {name}")
        counts[name] = row
        if name.startswith(PREFIX) and DRAFT_PATH.fullmatch(key):
            require(key in expected["assets"] or key == RECEIPT,
                    f"Unexpected provisional asset: {key}")
    marker = counts.get(PREFIX + RECEIPT)
    require(marker is not None and marker.file_size <= 16 * 1024,
            "Missing or oversized package-bound canary receipt")
    actual = json.loads(archive.read(marker), object_pairs_hook=unique_keys)
    require(type(actual) is dict and type(actual.get("schema")) is int
            and type(actual.get("version_code")) is int and actual == expected,
            "Canary receipt differs from the expected build, locale, or source pins")
    for path, digest in assets.items():
        row = counts.get(PREFIX + path)
        require(row is not None and 0 < row.file_size <= 8 * 1024 * 1024,
                f"Missing or oversized APK asset: {path}")
        require(hashlib.sha256(archive.read(row)).hexdigest() == digest,
                f"APK asset differs from pinned bytes: {path}")


def package_info(apk, build_tools):
    output = subprocess.check_output(
        [str(build_tools / "aapt2"), "dump", "badging", str(apk)], text=True,
        stderr=subprocess.STDOUT,
    )
    line = next((line for line in output.splitlines() if line.startswith("package: ")), "")
    attrs = dict(re.findall(r"(\w+)='([^']*)'", line))
    require(attrs.get("name") == IDENTITY and "split" not in attrs,
            "Canary requires the ordinary standalone Preview package ID")
    match = re.search(r"(?m)^application-label:'([^']*)'$", output)
    require(match is not None and match.group(1) == LABEL,
            "Canary must have the distinct Preview Language Test app label")
    return attrs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-tools", required=True, type=Path)
    parser.add_argument("--cert-sha256", required=True, help="Independently verified public Preview certificate")
    parser.add_argument("--abi", required=True, choices=("arm64-v8a", "x86_64", "universal"))
    parser.add_argument("--locale", required=True, choices=LOCALE_MARKERS)
    parser.add_argument("--app-revision", required=True)
    parser.add_argument("--website-revision", required=True)
    parser.add_argument("--version-name", required=True)
    parser.add_argument("--version-code", required=True, type=int)
    parser.add_argument("--public-version-code", required=True, type=int)
    parser.add_argument("apk", type=Path)
    args = parser.parse_args()
    cert = args.cert_sha256.replace(":", "").lower()
    require(HEX64.fullmatch(cert), "Preview certificate must be an exact SHA-256")
    require(HEX40.fullmatch(args.app_revision) and HEX40.fullmatch(args.website_revision),
            "Expected exact App and tested website commits")
    require(re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]*", args.version_name),
            "Expected an explicit Alpha Preview version")
    require(0 < args.public_version_code < args.version_code <= 2100000000,
            "Canary must advance the verified public Preview version code")
    meta = package_info(args.apk, args.build_tools)
    require(meta.get("versionName") == args.version_name and
            meta.get("versionCode") == str(args.version_code), "Unexpected APK version")
    expected = expected_receipt(args.locale, args.app_revision, args.website_revision,
                                args.version_name, args.version_code)
    with zipfile.ZipFile(args.apk) as archive:
        verify_archive(archive, expected)
    delivery = runpy.run_path(str(HERE / "check-android-delivery.py"))
    delivery["check"](argparse.Namespace(
        build_tools=args.build_tools, package=IDENTITY, version_code=str(args.version_code),
        version_name=args.version_name, cert_sha256=cert, apk=[args.apk],
        abi=args.abi, universal=args.abi == "universal",
    ), verified_locale_canary=True)
    print("Locale canary static checks passed; runtime enablement and upgrade are not verified.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print(f"Canary verification failed: {error}", file=sys.stderr)
        raise SystemExit(1) from None
