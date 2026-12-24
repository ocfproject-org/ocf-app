#!/usr/bin/env python3
"""Independently inspect exact native desktop locale package bytes; never publish."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import runpy

here = Path(__file__).resolve().parent
gate = runpy.run_path(str(here / "regular-locale-payload.py"))
verifier = runpy.run_path(str(here / "verify-release-candidate.py"))

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("package", type=Path)
parser.add_argument("platform", choices=("linux", "windows"))
parser.add_argument("source")
parser.add_argument("version")
parser.add_argument("build", type=int)
parser.add_argument("notes", type=Path)
args = parser.parse_args()
notes_hash = hashlib.sha256(args.notes.read_bytes()).hexdigest()
os.environ["OCF_REQUIRE_BUNDLED_SNAPSHOT"] = "true"
os.environ["OCF_BUNDLED_SHA256"] = notes_hash
channel = {"linux": "github-linux-deb", "windows": "github-windows-preview"}[args.platform]
expected = gate["receipt"](gate["load_pins"](), channel, args.source, args.version, args.build)
verifier["inspect_deb" if args.platform == "linux" else "inspect_zip"](
    args.package, args.version, (here.parent / "CHANGELOG.md").read_text(encoding="utf-8"), expected,
)
print(json.dumps({
    "source": args.source,
    "channel": channel,
    "version": args.version,
    "build": args.build,
    "package_sha256": verifier["sha256"](args.package),
    "frozen_history_sha256": notes_hash,
    "receipt_sha256": gate["sha"](gate["encode"](expected)),
    "localized_files": len(expected["localized"]),
    "unchanged_english_files": len(expected["english"]),
    "package_bytes_verified": True,
    "installed_locale_ui_verified": False,
    "published": False,
}, sort_keys=True))
