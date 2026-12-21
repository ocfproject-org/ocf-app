"""Read-only, no-publish preflight for an exact Windows x64 locale ZIP."""

import argparse
import json
import re
import stat
import struct
from pathlib import Path
from zipfile import BadZipFile, ZipFile

from portable_locale_admission import (
    HEX64, MAX_ASSET, MAX_TOTAL_ASSETS, candidate_receipt,
    file_digest, hash_bytes, read_plan, require, verify_registry,
)

TARGET = {"platform": "windows", "architecture": "x64", "channel": "windows-direct"}
PREFIX = "data/flutter_assets/"
RECEIPT = PREFIX + "assets/locale-release/portable-receipt.json"
NATIVE = ("ocf_preview.exe", "ocf_engine.dll", "flutter_windows.dll",
          "file_selector_windows_plugin.dll")
WIN_RESERVED = re.compile(r"(?:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\..*)?", re.I)


def archive_members(archive):
    members = {}
    names = set()
    files = set()
    ancestors = set()
    for entry in archive.infolist():
        is_dir = entry.is_dir()
        name = entry.filename.removesuffix("/") if is_dir else entry.filename
        parts = name.split("/")
        require(all(piece and not piece.endswith((".", " "))
                    and not re.search(r'[<>:"\\|?*\x00-\x1f]', piece)
                    and not WIN_RESERVED.fullmatch(piece) for piece in parts),
                f"Unsupported Windows ZIP path: {name!r}")
        folded = name.casefold()
        require(folded not in names, f"Duplicate Windows ZIP path: {name}")
        names.add(folded)
        require(not stat.S_ISLNK(entry.external_attr >> 16)
                and not entry.external_attr & 0x400,
                f"Linked Windows ZIP entry: {name}")
        parents = {"/".join(parts[:index]).casefold() for index in range(1, len(parts))}
        require(not parents & files and (is_dir or folded not in ancestors),
                f"File/directory collision in Windows ZIP: {name}")
        ancestors.update(parents)
        if not is_dir:
            members[name] = entry
            files.add(folded)
    return members


def assert_x64(archive, member):
    with archive.open(member) as stream:
        dos = stream.read(64)
        require(len(dos) == 64 and dos[:2] == b"MZ", f"Not a PE image: {member}")
        offset = struct.unpack_from("<I", dos, 60)[0]
        require(64 <= offset <= 65536, f"Invalid PE offset: {member}")
        stream.seek(offset)
        pe = stream.read(26)
        require(len(pe) == 26 and pe[:6] == b"PE\0\0\x64\x86"
                and struct.unpack_from("<H", pe, 24)[0] == 0x20B,
                f"Not a Windows x64 PE32+ image: {member}")


def probe(plan, plan_sha, package, package_sha):
    require(plan["target"] == TARGET, "Expected an exact Windows x64 direct plan")
    require(bool(HEX64.fullmatch(package_sha)) and file_digest(package) == package_sha,
            "ZIP does not match the independently expected package SHA-256")
    with ZipFile(package) as archive:
        members = archive_members(archive)
        for name in (*NATIVE, "data/app.so", "data/icudtl.dat", RECEIPT):
            require(name in members and members[name].file_size > 0,
                    f"Missing Windows runtime or admission asset: {name}")
        for name in NATIVE:
            assert_x64(archive, name)
        receipt = candidate_receipt(plan, plan_sha)
        require(members[RECEIPT].file_size == len(receipt)
                and archive.read(RECEIPT) == receipt, "Windows packaged receipt differs")
        size = 0
        for relative, expected in plan["assets"].items():
            name = PREFIX + relative
            require(name in members, f"Missing packaged asset: {relative}")
            amount = members[name].file_size
            size += amount
            require(0 < amount <= MAX_ASSET and size <= MAX_TOTAL_ASSETS,
                    f"Packaged asset exceeds bounds: {relative}")
            require(hash_bytes(archive.read(name)) == expected, f"Packaged asset changed: {relative}")
    return {
        "status": "archive-preflight-only",
        "app_runtime_source_commit": plan["revisions"]["app"],
        "version": plan["version"],
        "locale_plan_sha256": plan_sha,
        "package_sha256": package_sha,
        "target": TARGET,
        "checked_asset_count": len(plan["assets"]),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("plan", "registry", "package"):
        parser.add_argument(f"--{name}", type=Path, required=True)
    for name in ("plan-sha256", "package-sha256"):
        parser.add_argument(f"--{name}", required=True)
    args = parser.parse_args()
    try:
        plan = read_plan(args.plan, args.plan_sha256)
        verify_registry(plan, args.registry)
        result = probe(plan, args.plan_sha256, args.package, args.package_sha256)
    except (ValueError, OSError, BadZipFile, RuntimeError, NotImplementedError) as exc:
        parser.exit(1, f"Windows locale ZIP preflight failed: {exc}\n")
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
