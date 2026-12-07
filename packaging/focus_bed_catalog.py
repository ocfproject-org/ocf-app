#!/usr/bin/env python3
"""Bind a reviewed canonical Focus bed release manifest to the bundled app catalog."""
import argparse
import hashlib
import json
from pathlib import Path
import re


def convert(manifest, assets=None):
    if (not isinstance(manifest, dict) or manifest.get("schema") != 1
            or not isinstance(manifest.get("tag"), str)
            or not re.fullmatch(r"focus-beds-\d+\.\d+\.\d+", manifest["tag"])
            or not isinstance(manifest.get("beds"), list) or not manifest["beds"]):
        raise ValueError("expected a versioned, nonempty Focus bed manifest")
    result = []
    levels = set()
    for row in manifest["beds"]:
        if not isinstance(row, dict):
            raise ValueError("invalid Focus bed")
        level, seconds, size, digest = (row.get(key) for key in
                                        ("focus", "seconds", "bytes", "sha256"))
        if (type(level) is not int or not 1 <= level <= 99 or level in levels
                or type(seconds) is not int or not 1 <= seconds <= 3600
                or type(size) is not int or not 1 <= size <= 1073741824
                or not isinstance(digest, str) or not re.fullmatch(r"[a-f0-9]{64}", digest)
                or row.get("file") != f"ocf-focus-{level}-farfield.flac"
                or row.get("channels") != 2 or row.get("sample_rate") != 48000
                or row.get("frames") != 48000 * seconds):
            raise ValueError(f"invalid asset metadata for Focus {level}")
        if assets is not None:
            path = assets / row["file"]
            if path.is_symlink() or not path.is_file() or path.stat().st_size != size:
                raise ValueError(f"asset size or path differs: {path}")
            hasher = hashlib.sha256()
            with path.open("rb") as audio:
                for block in iter(lambda: audio.read(1024 * 1024), b""):
                    hasher.update(block)
            if hasher.hexdigest() != digest:
                raise ValueError(f"asset digest differs: {path}")
        levels.add(level)
        result.append({"level": level, "tag": manifest["tag"], "bytes": size,
                       "sha256": digest, "seconds": seconds})
    return {"schema": 1, "beds": sorted(result, key=lambda bed: bed["level"])}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--assets", type=Path, required=True,
                        help="directory containing the verified release files")
    args = parser.parse_args()
    print(json.dumps(convert(json.loads(args.manifest.read_text()), args.assets),
                     indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
