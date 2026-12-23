# SPDX-License-Identifier: Apache-2.0
"""Inventory local projectM ZIPs without extracting, executing or approving presets."""

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import stat
import zipfile

MAX_ARCHIVE = 256 * 1024 * 1024
MAX_ENTRIES = 20_000
MAX_PRESET = 128 * 1024
MAX_INSPECTED = 256 * 1024 * 1024
PRESET_EXTENSIONS = {".milk", ".prjm"}
TEXTURE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".tga", ".dds", ".webp"}
HEADER = re.compile(rb"^\[preset[0-9]+\]\s*$", re.IGNORECASE)
SHADER_KEY = re.compile(rb"^(?:comp|warp)_[0-9]+$", re.IGNORECASE)
SHADER_VERSION = re.compile(rb"^psversion(?:_(?:warp|comp))?$", re.IGNORECASE)
EQUATION = re.compile(rb"(?:^|_)(?:per_frame|per_pixel|per_point|init)_[0-9]+$", re.IGNORECASE)
TEXTURE = re.compile(rb"\bsampler_(?:[a-z]{2}_)?([a-z0-9_]+)\b", re.IGNORECASE)
BUILT_IN_SAMPLERS = {
    b"main", b"blur1", b"blur2", b"blur3",
    b"noise_lq", b"noise_mq", b"noise_hq", b"noisevol_lq", b"noisevol_hq",
}

def safe_name(name):
    parts = name.rstrip("/").split("/")
    return (
        bool(parts) and len(name) <= 1024
        and not any(ord(c) < 32 or ord(c) == 127 or c in "\\:" for c in name)
        and all(part not in ("", ".", "..") for part in parts)
    )


def inspect_preset(data):
    # Legacy presets can contain cp1252 comments. Parse only ASCII structure.
    data = data.removeprefix(b"\xef\xbb\xbf")
    if not data or b"\0" in data:
        return None
    lines = data.splitlines()
    if not any(HEADER.fullmatch(line.strip()) for line in lines[:64]):
        return None
    flags = set()
    for line in lines:
        key, sep, value = line.partition(b"=")
        if not sep:
            continue
        key, value = key.strip().lower(), value.strip()
        if SHADER_KEY.fullmatch(key) or (SHADER_VERSION.fullmatch(key) and value not in (b"", b"0")):
            flags.add("shader")
        if EQUATION.search(key):
            flags.add("equations")
    if flags and any(match.lower() not in BUILT_IN_SAMPLERS for match in TEXTURE.findall(data)):
        flags.add("possible_external_texture")
    return flags


def inventory(path, detailed=False):
    path = Path(path)
    if path.stat().st_size > MAX_ARCHIVE:
        raise ValueError("Archive exceeds size limit")
    counts, records = Counter(), []
    names, digests = set(), set()
    inspected = 0
    with zipfile.ZipFile(path) as archive:
        entries = archive.infolist()
        if len(entries) > MAX_ENTRIES:
            raise ValueError("Archive exceeds entry count limit")
        for entry in entries:
            name = entry.orig_filename
            if not safe_name(name) or stat.S_ISLNK(entry.external_attr >> 16):
                counts["unsafe_entry"] += 1
                continue
            extension = PurePosixPath(name).suffix.lower()
            if extension in TEXTURE_EXTENSIONS and not entry.is_dir():
                counts["textures"] += 1
            if entry.is_dir() or extension not in PRESET_EXTENSIONS:
                continue
            counts["preset_entries"] += 1
            if name.casefold() in names:
                counts["duplicate_name"] += 1
                continue
            names.add(name.casefold())
            if entry.flag_bits & 1 or not 0 < entry.file_size <= MAX_PRESET:
                counts["unsupported_preset"] += 1
                continue
            if inspected + entry.file_size > MAX_INSPECTED:
                raise ValueError("Expanded preset read budget exceeded")
            inspected += entry.file_size
            try:
                with archive.open(entry) as stream:
                    data = stream.read(MAX_PRESET + 1)
            except (ValueError, RuntimeError, NotImplementedError, OSError, zipfile.BadZipFile):
                counts["unreadable_preset"] += 1
                continue
            if len(data) != entry.file_size or len(data) > MAX_PRESET:
                counts["unreadable_preset"] += 1
                continue
            flags = inspect_preset(data)
            if flags is None:
                counts["unrecognized_preset"] += 1
                continue
            digest = hashlib.sha256(data).hexdigest()
            if digest in digests:
                counts["duplicate_content"] += 1
                continue
            digests.add(digest)
            counts["recognized_unique"] += 1
            if not flags:
                flags = {"parameters_only"}
            counts.update(flags)
            if detailed:
                records.append({"name": name, "sha256": digest, "flags": sorted(flags)})
    result = {
        "archive": path.name,
        "counts": dict(sorted(counts.items())),
        "expanded_preset_bytes_read": inspected,
        "verdict": "inventory only; nothing approved for playback or redistribution",
    }
    if detailed:
        result["presets"] = sorted(records, key=lambda item: item["name"].casefold())
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archives", nargs="+", type=Path)
    parser.add_argument("--detailed", action="store_true", help="Include names and content digests")
    args = parser.parse_args()
    try:
        result = [inventory(path, args.detailed) for path in args.archives]
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        parser.exit(2, f"{error}\n")
    print(json.dumps(result, indent=2, ensure_ascii=True))


if __name__ == "__main__":
    main()
