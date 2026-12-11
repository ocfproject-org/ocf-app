#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify a nonempty, unique entry for the installed app version."""
import argparse
from pathlib import Path
import re
import zipfile

ASSET = "assets/flutter_assets/CHANGELOG.md"
LIMIT = 1024 * 1024
VERSION = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.]+)?")


def verify_notes(data, version):
    if not VERSION.fullmatch(version) or len(data) > LIMIT:
        raise ValueError("Invalid app version or oversized changelog")
    bodies = []
    for entry in re.split(r"(?m)^## ", data.decode("utf-8"))[1:]:
        heading, _, body = entry.partition("\n")
        if heading.split()[:1] == [version]:
            bodies.append(body)
    if len(bodies) != 1 or not re.search(r"(?m)^- \S", bodies[0]):
        raise ValueError(f"Changelog needs one entry with release notes for {version}")


def verify_archive(archive, version, member=ASSET):
    entries = [item for item in archive.infolist() if item.filename == member]
    if len(entries) != 1 or entries[0].file_size > LIMIT:
        raise ValueError("Missing, duplicated or oversized bundled changelog")
    verify_notes(archive.read(entries[0]), version)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("version")
    cli.add_argument("file", type=Path)
    cli.add_argument("--member", help="exact changelog path inside a ZIP package")
    args = cli.parse_args()
    try:
        if args.member:
            with zipfile.ZipFile(args.file) as archive:
                verify_archive(archive, args.version, args.member)
        else:
            with args.file.open("rb") as handle:
                verify_notes(handle.read(LIMIT + 1), args.version)
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        cli.error(str(error))
    print(f"Verified bundled changelog for {args.version}")
