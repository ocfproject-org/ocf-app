#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Recover the exact bundled changelog for one public release tag."""
import argparse
import json
import re
from pathlib import Path

from bundled_history_snapshot import replay_bundled_changelog
from release_plan_receipt import LINE, PREFIX, TAG


def release_input(release, tag, sha):
    if not re.fullmatch(TAG, tag) or not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("Invalid tag or source")
    if (release.get("tag_name") != tag or release.get("draft") is not False
            or release.get("prerelease") is not True):
        raise ValueError("Expected an existing public prerelease")
    body = release["body"]
    lines = body.splitlines()
    ownership = f"<!-- ocf-desktop-release-source:{sha} -->"
    if lines.count(ownership) != 1:
        raise ValueError("Missing exact source ownership")
    plans = [line for line in lines if line.startswith(PREFIX)]
    match = LINE.fullmatch(plans[0]) if len(plans) == 1 else None
    if not match or match.group(1, 2) != (tag, sha):
        raise ValueError("Missing exact frozen release plan")
    return replay_bundled_changelog(body, plans[0])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("sha")
    parser.add_argument("release", type=Path)
    parser.add_argument("changelog", type=Path)
    args = parser.parse_args()
    args.changelog.write_bytes(
        release_input(json.loads(args.release.read_text(encoding="utf-8")), args.tag, args.sha),
    )


if __name__ == "__main__":
    main()
