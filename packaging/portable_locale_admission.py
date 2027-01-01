#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Validate exact non-Android locale inputs and post-build target evidence."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re

LOCALES = ("es", "pt-BR")
TARGETS = {
    "linux": ("linux-direct", {"x64"}),
    "windows": ("windows-direct", {"x64"}),
    "macos": ("macos-direct", {"arm64", "x64"}),
    "ios": ("ios-personal-signing", {"arm64"}),
}
RECEIPT = "assets/locale-release/portable-receipt.json"
HEX40 = re.compile(r"[0-9a-f]{40}\Z")
HEX64 = re.compile(r"[0-9a-f]{64}\Z")
ENGLISH = {
    "CHANGELOG.md",
    "assets/legal/android-privacy.md",
    "assets/help/listening-help.json",
    "assets/catalog/catalog.json",
    "assets/catalog/documentation-index.json",
    "assets/catalog/function-guides.json",
    "assets/personal/en-US.json",
    "assets/practice/affirmations.json",
    "assets/practice/morning-cues.json",
}
SOURCE = {"localized", "approved-proper-name", "user-content-or-filename",
          "english-audio-explicitly-labeled", "system-owned-copy", "unchanged-english"}
MAX_ASSET = 4 << 20
MAX_TOTAL_ASSETS = 32 << 20


def draft_paths(locale):
    return {
        f"assets/personal/provisional/{locale}.json",
        f"assets/practice/affirmations-{locale}.json",
        f"assets/practice/morning-cues-{locale}.json",
        f"assets/catalog/preparation-locales-draft/{locale}.json",
        *(f"assets/catalog/function-locales-draft/{prefix}{locale}.json"
          for prefix in ("", "browse-cues-", "cue-prose-", "guide-supplement-")),
        f"assets/help/listening-help-{locale}.json",
        f"assets/help/release-notes-{locale}.json",
        f"assets/legal/android-privacy-{locale}.md",
    }


def required_assets():
    return ENGLISH | set.union(*(draft_paths(locale) for locale in LOCALES))


def require(ok, message):
    if not ok:
        raise ValueError(message)


def unique_keys(items):
    result = {}
    for key, value in items:
        require(key not in result, f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def read_json(raw):
    obj = json.loads(raw, object_pairs_hook=unique_keys)
    require(isinstance(obj, dict), "Expected a JSON object")
    return obj


def hash_bytes(raw):
    return hashlib.sha256(raw).hexdigest()


def file_digest(file):
    dig = hashlib.sha256()
    with file.open("rb") as source:
        for block in iter(lambda: source.read(1 << 20), b""):
            dig.update(block)
    return dig.hexdigest()


def confined_file(root, relative):
    root = root.resolve()
    cursor = root
    for piece in relative.split("/"):
        require(piece not in ("", ".", "..") and "\\" not in piece, "Invalid asset path")
        cursor = cursor / piece
        require(not cursor.is_symlink(), f"Symlinked staged asset: {relative}")
    require(cursor.is_file(), f"Missing staged asset: {relative}")
    return cursor


def check_target(target):
    require(isinstance(target, dict)
            and set(target) == {"platform", "architecture", "channel"}, "Invalid portable locale target")
    platform = target["platform"]
    require(platform in TARGETS, "Only guarded non-Android direct packages are supported")
    channel, architectures = TARGETS[platform]
    require(target["channel"] == channel and target["architecture"] in architectures,
            "Unexpected delivery channel or architecture (iOS Simulator is not a release target)")


def read_plan(path, pinned_sha):
    raw = path.read_bytes()
    require(bool(HEX64.fullmatch(pinned_sha)) and hash_bytes(raw) == pinned_sha,
            "Locale plan does not match independently frozen digest")
    plan = read_json(raw)
    require(set(plan) == {"schema", "status", "target", "version", "locales", "revisions",
                          "registry_sha256", "inventory_sha256", "assets"}
            and plan["schema"] == 1 and plan["status"] == "provisional"
            and plan["locales"] == list(LOCALES), "Unexpected portable locale plan shape")
    check_target(plan["target"])
    require(re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", plan["version"]) is not None,
            "Expected an exact alpha release version")
    require(set(plan["revisions"]) == {"app", "core", "audio", "website"}
            and all(HEX40.fullmatch(value) for value in plan["revisions"].values()),
            "Source pins must name exact App/Core/Audio/website commits")
    require(HEX64.fullmatch(plan["registry_sha256"]) and HEX64.fullmatch(plan["inventory_sha256"]),
            "Missing exact staged registry or source-inventory digest")
    require(set(plan["assets"]) == required_assets()
            and all(HEX64.fullmatch(value) for value in plan["assets"].values()),
            "Incomplete, unexpected or malformed asset digest inventory")
    return plan


def verify_registry(plan, registry):
    raw = registry.read_bytes()
    require(hash_bytes(raw) == plan["registry_sha256"], "Canonical locale registry changed")
    doc = read_json(raw)
    require(doc.get("schema") == 1 and doc.get("core_revision") == plan["revisions"]["core"]
            and set(doc.get("locales", ())) >= set(LOCALES), "Wrong canonical Core locale registry")
    for locale, choice in (("es", "spanish"), ("pt-BR", "brazilianPortuguese")):
        row = doc["locales"][locale]
        require(row.get("language") == choice and row.get("prefix", "").isalpha(),
                f"Invalid canonical choice or cue prefix for {locale}")
        for key, relative in (
            ("personal", f"assets/personal/provisional/{locale}.json"),
            ("morning", f"assets/practice/morning-cues-{locale}.json"),
            ("affirmations", f"assets/practice/affirmations-{locale}.json"),
        ):
            require(row.get(key) == plan["assets"][relative], f"Canonical {locale}/{key} changed")


def verify_assets(plan, root):
    size = 0
    for path, checksum in plan["assets"].items():
        file = confined_file(root, path)
        amount = file.stat().st_size
        size += amount
        require(0 < amount <= MAX_ASSET and size <= MAX_TOTAL_ASSETS,
                f"Portable asset exceeds reviewed size bounds: {path}")
        require(file_digest(file) == checksum, f"Portable asset digest mismatch: {path}")


def candidate_receipt(plan, plan_sha):
    # Match Python bytes exactly at package/device inspection; no mutable prefs
    # or untrusted runtime flags can substitute for this packaged receipt.
    return (json.dumps({"channel": "portable-locale-direct", "plan_sha256": plan_sha, **plan},
                       sort_keys=True, ensure_ascii=False, separators=(",", ":")) + "\n").encode()


def verify_target_evidence(plan, inventory, evidence, package_sha, tested_source):
    """Apply #248’s evidence shape only to the requested target, no sibling block."""
    platform = plan["target"]["platform"]
    require(inventory.get("inventory_sha256") == evidence.get("inventory_sha256")
            == plan["inventory_sha256"], "Evidence does not match the exact source inventory")
    require(evidence.get("schema") == 1 and evidence.get("source_commit") == plan["revisions"]["app"],
            "Use the #248 exact-head evidence, not evidence from a different App source")
    markers = inventory.get("sites", [])
    require(isinstance(markers, list) and markers, "Missing source inventory sites")
    # Recompute the exact #248 byte-canonical digest rather than trusting a
    # copied top-level string on a trimmed or edited report.
    stable = [{key: value for key, value in site.items() if key != "line"} for site in markers]
    stable.sort(key=lambda site: site["id"])
    require(hash_bytes(json.dumps(stable, sort_keys=True, ensure_ascii=False).encode())
            == plan["inventory_sha256"], "Inventory sites no longer match their frozen digest")
    ids = [site["id"] for site in markers]
    require(len(set(ids)) == len(ids), "Duplicate source inventory sites")
    require(isinstance(evidence.get("sites"), dict) and evidence["sites"].keys() <= set(ids),
            "Unknown source evidence site")
    expected = [site for site in markers if platform in site["platforms"]]
    mandatory = {
        "manual::first-run", "manual::language-persistence",
        "manual::browse-assets", "manual::preparation-learning", "manual::help-assets",
    }
    require(mandatory <= {site["id"] for site in expected}, "Missing critical real UI routes")
    missing = Counter()
    for site in expected:
        rows = evidence["sites"].get(site["id"], {})
        for locale in ("en", *LOCALES):
            row = rows.get(locale, {})
            proof = row.get("installed", {}).get(platform, {})
            decision = row.get("source")
            if not (decision in SOURCE and (decision == "unchanged-english") == (locale == "en")
                    and row.get("observed_copy", "").strip() and row.get("entry", "").strip()):
                missing[locale, "source"] += 1
            if site["kind"] not in {"native", "native-resource"}:
                fixture = row.get("widget", "")
                try:
                    require(fixture.startswith("test/") and fixture.endswith(".dart"),
                            "Invalid evidence fixture path")
                    confined_file(tested_source, fixture)
                except (ValueError, OSError):
                    missing[locale, "widget"] += 1
            if not (proof.get("source_commit") == plan["revisions"]["app"]
                    and proof.get("package_sha256") == package_sha
                    and proof.get("run", "").strip() and proof.get("device", "").strip()
                    and (proof.get("result") == "passed"
                         or (site["id"] not in mandatory and proof.get("result") == "not-available"
                             and proof.get("availability_reason", "").strip()))):
                missing[locale, platform] += 1
    return missing


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("candidate", "release"))
    parser.add_argument("--plan", required=True, type=Path)
    parser.add_argument("--plan-sha256", required=True)
    parser.add_argument("--registry", required=True, type=Path)
    parser.add_argument("--assets-root", required=True, type=Path,
                        help="Candidate staged source root, or isolated extracted flutter_assets for release")
    parser.add_argument("--receipt-output", type=Path)
    parser.add_argument("--inventory", type=Path)
    parser.add_argument("--evidence", type=Path)
    parser.add_argument("--package", type=Path)
    parser.add_argument("--tested-source", type=Path)
    args = parser.parse_args()
    try:
        plan = read_plan(args.plan, args.plan_sha256)
        verify_registry(plan, args.registry)
        verify_assets(plan, args.assets_root)
        receipt = candidate_receipt(plan, args.plan_sha256)
        if args.command == "candidate":
            require(args.receipt_output is not None, "Candidate requires --receipt-output")
            with args.receipt_output.open("xb") as output:
                output.write(receipt)
            print(json.dumps({"target": plan["target"], "receipt_sha256": hash_bytes(receipt),
                              "receipt_asset": RECEIPT, "version": plan["version"],
                              "source_commit": plan["revisions"]["app"]}, sort_keys=True))
            return 0
        require(all((args.inventory, args.evidence, args.package, args.tested_source)),
                "Release check requires --inventory, --evidence, --package and --tested-source")
        require(confined_file(args.assets_root, RECEIPT).read_bytes() == receipt,
                "Extracted Flutter package receipt does not match the frozen candidate")
        evidence = read_json(args.evidence.read_bytes())
        inventory = read_json(args.inventory.read_bytes())
        missing = verify_target_evidence(plan, inventory, evidence, file_digest(args.package), args.tested_source)
        if missing:
            raise ValueError("Incomplete exact package evidence: " + ", ".join(
                f"{locale}/{kind}={count}" for (locale, kind), count in sorted(missing.items())
            ))
        print("Selected target locale inputs and evidence are complete. No publication performed.")
        return 0
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    raise SystemExit(main())
