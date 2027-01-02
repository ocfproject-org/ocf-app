#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Resolve only the actual CMake-generated probe for the expected Apple slice."""
import argparse
from pathlib import Path
import stat
import sys

NAME = "ocf_apple_source_link_probe"
LAYOUTS = {
    "iphoneos": Path(f"{NAME}.app/{NAME}"),
    "iphonesimulator": Path(f"{NAME}.app/{NAME}"),
    "macosx": Path(NAME),
}


def resolve(build, platform):
    supplied_build = build.absolute()
    build = supplied_build.resolve(strict=True)
    manifest = build / "ocf-link-probe-path.txt"
    if manifest.is_symlink() or not manifest.is_file() or manifest.stat().st_size > 4096:
        raise ValueError("Missing or invalid CMake target path")
    lines = manifest.read_text().splitlines()
    if len(lines) != 1 or not lines[0]:
        raise ValueError("Expected exactly one CMake target path")
    target = Path(lines[0])
    expected = build / LAYOUTS[platform]
    if not target.is_absolute() or target not in (expected, supplied_build / LAYOUTS[platform]):
        raise ValueError("CMake probe layout differs from the requested Apple platform")
    for relative in (LAYOUTS[platform], *LAYOUTS[platform].parents):
        if relative == Path("."):
            continue
        if (build / relative).is_symlink():
            raise ValueError("Symlinked CMake probe output")
    if not expected.is_file() or expected.stat().st_size == 0:
        raise ValueError("CMake link probe executable is missing or empty")
    if not expected.stat().st_mode & (stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH):
        raise ValueError("CMake link probe is not executable")
    print(f"Resolved {platform} CMake target: {LAYOUTS[platform]}", file=sys.stderr)
    return expected


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("build", type=Path)
    p.add_argument("platform", choices=LAYOUTS)
    a = p.parse_args()
    try:
        print(resolve(a.build, a.platform))
    except (OSError, ValueError) as exc:
        p.exit(1, f"Apple link probe path verification failed: {exc}\n")
