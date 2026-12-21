#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare reviewed Linux locale inputs; does not build, install or publish."""
import argparse
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tarfile

from portable_locale_admission import (
    RECEIPT, candidate_receipt, confined_file, file_digest, hash_bytes,
    read_plan, require, verify_assets, verify_registry,
)

DECLARATION = "    - " + RECEIPT
LIMIT = 96 << 20
MAX_FILES = 12000
FORBIDDEN = re.compile(r"^[ \t]*-[ \t]+assets/(?:locale-(?:canary|release)|personal/provisional|catalog/(?:function|preparation)-locales-draft|practice/(?:affirmations|morning-cues)-)", re.M)
PRIVATE_TEST_SWITCHES = ("OCF_PRIVATE_PROVISIONAL_LOCALES", "OCF_ANDROID_LOCALE_CANARY")


def checked_extract(archive, expected, dest):
    require(archive.stat().st_size <= LIMIT and file_digest(archive) == expected,
            "Archive differs from the independently frozen staged source")
    require(dest.is_dir() and not any(dest.iterdir()), "Use a fresh staging directory")
    contents, total = {}, 0
    with tarfile.open(archive, "r:gz") as source:
        for member in source:
            path = member.name
            canonical = PurePosixPath(path)
            require(path == canonical.as_posix() and path not in contents
                    and not canonical.is_absolute() and path != "."
                    and "." not in canonical.parts and ".." not in canonical.parts
                    and "\\" not in path and not any(part == ".git" for part in canonical.parts)
                    and (member.isfile() or member.isdir()), f"Unexpected source archive member: {path}")
            total += member.size
            require(total <= LIMIT and len(contents) < MAX_FILES,
                    "Staged source exceeds the supported archive budget")
            contents[path] = member
        for path, member in contents.items():
            target = dest / path
            if member.isdir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            with source.extractfile(member) as src, target.open("xb") as output:
                shutil.copyfileobj(src, output, 1 << 20)
            target.chmod(0o755 if member.mode & 0o111 else 0o644)


def verify_ordinary_catalog(stage, ordinary):
    for filename in ("pubspec.yaml", "pubspec.lock", RECEIPT):
        if filename == RECEIPT:
            require(not (stage / filename).exists() and not (ordinary / filename).exists(),
                    "Input may not supply its own locale receipt")
        else:
            confined_file(stage, filename)
            confined_file(ordinary, filename)
    require(not FORBIDDEN.search((ordinary / "pubspec.yaml").read_text()),
            "Ordinary manifest unexpectedly admits provisional data")
    require((stage / "pubspec.lock").read_bytes() == (ordinary / "pubspec.lock").read_bytes(),
            "Staged dependency lock is not the exact intended App source")
    for relative in (
        "assets/legal/android-privacy.md", "assets/help/listening-help.json",
        "assets/catalog/catalog.json", "assets/catalog/documentation-index.json",
        "assets/catalog/function-guides.json", "assets/personal/en-US.json",
        "assets/practice/affirmations.json", "assets/practice/morning-cues.json",
    ):
        require(confined_file(stage, relative).read_bytes() == confined_file(ordinary, relative).read_bytes(),
                f"English baseline differs from exact ordinary App: {relative}")
    previous = confined_file(ordinary, "CHANGELOG.md").read_text(encoding="utf-8")
    packed = confined_file(stage, "CHANGELOG.md").read_text(encoding="utf-8")
    tracked = re.split(r"(?m)(?=^## )", previous)[1:]
    cursor = 0
    require(tracked, "Ordinary App lacks tracked English history")
    for chapter in tracked:
        found = packed.find(chapter, cursor)
        require(found >= 0, "Staging rewrote, reordered, or removed English history")
        cursor = found + len(chapter)


def prepare(args):
    plan = read_plan(args.plan, args.plan_sha256)
    require(plan["target"] == {"platform": "linux", "architecture": "x64", "channel": "linux-direct"},
            "Only direct x64 Linux candidates are accepted")
    require(plan["revisions"]["app"] == args.runtime_sha,
            "Frozen plan targets a different App runtime; do not reuse a widget/test SHA")
    head = subprocess.check_output(
        ["git", "-C", str(args.ordinary), "rev-parse", "--verify", "HEAD"],
        text=True,
    ).strip()
    require(head == args.runtime_sha, "Ordinary checkout is not the exact reviewed runtime source")
    checked_extract(args.staged_archive, args.archive_sha256, args.stage)
    verify_ordinary_catalog(args.stage, args.ordinary)
    for path in ("lib/timeline.dart", "lib/timeline_page.dart"):
        require(confined_file(args.stage, path).read_bytes() ==
                confined_file(args.ordinary, path).read_bytes(),
                f"Staging changed exact runtime title/editor source: {path}")
    launcher = confined_file(args.stage, "lib/main.dart").read_text()
    policy_name = "lib/l10n/portable_locale_admission.dart"
    require("readPortableLocaleAdmission(" in launcher
            and "portable_locale_admission.dart" in launcher
            and all(flag not in launcher for flag in PRIVATE_TEST_SWITCHES),
            "Staged launcher must use the separate portable admission helper, not test/Android gating")
    require(confined_file(args.stage, policy_name).read_bytes() ==
            confined_file(args.policy, policy_name).read_bytes(),
            "Staged portable guard differs from the audited guard")
    registry = confined_file(args.stage, "tool/private-locale-registry.json")
    verify_registry(plan, registry)
    verify_assets(plan, args.stage)
    receipt = candidate_receipt(plan, args.plan_sha256)
    path = args.stage / RECEIPT
    path.parent.mkdir(parents=True, exist_ok=False)
    with path.open("xb") as f:
        f.write(receipt)
    manifest = args.stage / "pubspec.yaml"
    text = manifest.read_text(encoding="utf-8")
    anchor = "    - assets/catalog/catalog.json\n"
    require(text.count(anchor) == 1 and DECLARATION not in text,
            "Unexpected staged Flutter declaration shape")
    manifest.write_text(text.replace(anchor, anchor + DECLARATION + "\n"), encoding="utf-8")
    print(json.dumps({"runtime": head, "version": plan["version"],
                      "archive_sha256": args.archive_sha256,
                      "plan_sha256": args.plan_sha256, "receipt_sha256": hash_bytes(receipt)}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("plan", "ordinary", "stage", "policy", "staged-archive"):
        parser.add_argument("--" + key, required=True, type=Path)
    for key in ("runtime-sha", "plan-sha256", "archive-sha256"):
        parser.add_argument("--" + key, required=True)
    try:
        prepare(parser.parse_args())
    except (OSError, ValueError, subprocess.CalledProcessError, tarfile.TarError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
