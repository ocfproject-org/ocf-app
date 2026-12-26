#!/usr/bin/env python3
"""Verify actual thin Apple executable dynamic dyld exports, not debug nlist."""
import argparse
import importlib.util
from pathlib import Path
import re
import struct
import sys

P = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("ordinary_contract", P / "verify-ordinary-native-exports.py")
ordinary = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ordinary)


def require(value, message):
    if not value:
        raise ValueError(message)


def export_trie(binary, arch="arm64"):
    # dyld_info -exports falls back to nlist if there is no exports trie.
    # Require a bounded, nonempty modern Mach-O export trie before accepting
    # its output. Restrict to the already expected thin target architecture.
    cpu_types = {"arm64": 0x0100000C, "x86_64": 0x01000007}
    require(arch in cpu_types, "Unexpected Apple architecture")
    with binary.open("rb") as stream:
        header = stream.read(32)
        require(len(header) == 32, "Truncated physical executable")
        magic, cpu, _, filetype, count, size, _, _ = struct.unpack("<8I", header)
        require((magic, cpu, filetype) == (0xFEEDFACF, cpu_types[arch], 2),
                "Expected thin Mach-O executable for exact architecture")
        length = binary.stat().st_size
        require(0 < count <= 4096 and 8 * count <= size <= min(length - 32, 16 * 1024 * 1024),
                "Malformed physical executable load commands")
        commands = stream.read(size)
        require(len(commands) == size, "Truncated load commands")
        cursor, ranges = 0, set()
        for _ in range(count):
            require(cursor + 8 <= size, "Truncated load command")
            cmd, cmdsize = struct.unpack_from("<2I", commands, cursor)
            require(cmdsize >= 8 and cmdsize % 8 == 0 and cursor + cmdsize <= size,
                    "Malformed load command")
            if cmd == 0x80000033:
                require(cmdsize == 16, "Malformed LC_DYLD_EXPORTS_TRIE")
                offset, amount = struct.unpack_from("<2I", commands, cursor + 8)
                require(amount > 0, "Empty LC_DYLD_EXPORTS_TRIE")
                ranges.add((offset, amount))
            elif cmd in (0x22, 0x80000022):
                require(cmdsize == 48, "Malformed LC_DYLD_INFO")
                offset, amount = struct.unpack_from("<2I", commands, cursor + 40)
                if amount:
                    ranges.add((offset, amount))
            cursor += cmdsize
        require(cursor == size and len(ranges) == 1, "Missing or ambiguous dynamic export trie")
        offset, amount = ranges.pop()
        require(offset >= 32 + size and offset + amount <= length,
                "Dynamic export trie outside actual executable")
        stream.seek(offset)
        require(any(stream.read(min(amount, 32))), "Empty dynamic export trie content")
        return offset, amount


def verify_output(expected, text):
    # Official Apple dyld_info prints regular local exports as address then
    # name. Re-exports, absolute, thread-local, resolver, or weak rows are
    # deliberately not valid substitutes for a real ordinary local function.
    markers = list(re.finditer(r"(?m)^\s*-exports:\s*$", text))
    require(len(markers) == 1, "Missing or ambiguous dyld export listing")
    body = text[markers[0].end():]
    require(re.search(r"(?m)^\s*offset\s+symbol\s*$", body), "Malformed dyld export listing")
    names = re.findall(r"(?<![A-Za-z0-9_])_(ocf_[A-Za-z0-9_]+)(?![A-Za-z0-9_])", body)
    forbidden = {n for n in names if n.startswith("ocf_labs_") or n in ordinary.ANDROID}
    require(not forbidden, "Unadmitted Labs/Android runtime exports: " + ",".join(sorted(forbidden)))
    rows = re.findall(r"(?m)^\s*0x([0-9A-Fa-f]+)\s+_(ocf_[A-Za-z0-9_]+)\s*$", body)
    valid = {n for address, n in rows if int(address, 16) > 0}
    require(all(names.count(n) == 1 for n in expected if n in names),
            "Duplicate or ambiguous ordinary runtime export")
    missing = expected - valid
    require(not missing, "Missing ordinary Apple runtime exports: " + ",".join(sorted(missing)))
    return len(expected)


def verify(root, binary, listing, arch="arm64"):
    export_trie(binary, arch)
    return verify_output(ordinary.ordinary_contract(root), listing)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("source", type=Path)
    p.add_argument("executable", type=Path)
    p.add_argument("dyld_exports", type=Path)
    p.add_argument("--arch", choices=("arm64", "x86_64"), default="arm64")
    a = p.parse_args()
    count = verify(a.source, a.executable, a.dyld_exports.read_text(), a.arch)
    print(f"ORDINARY_APPLE_RUNTIME_EXPORTS_PASS {count} real dyld exports; Labs/Android absent")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, struct.error) as exc:
        sys.exit(str(exc))
