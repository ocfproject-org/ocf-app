#!/usr/bin/env python3
"""Validate the exact pinned SDK ABI, privacy, symbols and artifact receipt."""
import hashlib
import json
import pathlib
import re
import subprocess
import sys

SDK = "c9b4bb1648595a27a566f0854694332bca58dd78"
VCPKG = "9e593bb18ea69cc5095e012465dcd675a822ed0d"
JNI = "46f079b2a95c9210c17e037472408b12c4d5194032bf5eb241f7c041ee637900"

def inspect(stage):
    binary = stage / "libs/arm64-v8a/libmega.so"
    assert {x.name for x in (stage / "libs").iterdir()} == {"arm64-v8a"}
    assert {x.name for x in binary.parent.iterdir()} == {"libmega.so"}
    assert binary.is_file() and not binary.is_symlink()
    data = binary.read_bytes()
    assert not re.search(rb"/(?:home|Users|root)/[^\x00\r\n]+", data), "Private build-path strings in SDK"
    elf = subprocess.check_output(["readelf", "-h", str(binary)], text=True)
    assert "ELF64" in elf and "AArch64" in elf
    segments = subprocess.check_output(["readelf", "-lW", str(binary)], text=True)
    assert all(int(s.split()[-1], 16) >= 16384 for s in segments.splitlines() if s.strip().startswith("LOAD"))
    notes = subprocess.check_output(["readelf", "-n", str(binary)], text=True)
    raw_note = re.search(r"description data: ([0-9a-f ]+)", notes)
    assert raw_note, "Missing Android ABI/NDK note"
    note = bytes.fromhex(raw_note[1])
    assert int.from_bytes(note[:4], "little") == 28
    assert note[4:68].rstrip(b"\0") == b"r27b" and note[68:132].rstrip(b"\0") == b"12297006"
    deps = subprocess.check_output(["readelf", "-d", str(binary)], text=True)
    assert set(re.findall(r"Shared library: \[(.*?)\]", deps)) <= {"libc.so", "libm.so", "libdl.so", "liblog.so"}
    syms = subprocess.check_output(["nm", "-D", "--defined-only", str(binary)], text=True)
    names = sorted({line.split()[-1] for line in syms.splitlines() if line.split() and line.split()[-1].startswith("Java_nz_mega_sdk_megaJNI_")})
    digest = hashlib.sha256(("\n".join(names) + "\n").encode()).hexdigest()
    assert digest == JNI, "SDK JNI wrapper mismatch"
    return dict(sdk_revision=SDK, vcpkg_revision=VCPKG, ndk="27.1.12297006", abi="arm64-v8a", min_api=28, sha256=hashlib.sha256(data).hexdigest(), jni_sha256=digest, elf_load_alignment_min=16384)

if __name__ == "__main__":
    stage = pathlib.Path(sys.argv[1]).resolve(strict=True)
    actual = inspect(stage)
    receipt = stage / "receipt.json"
    if len(sys.argv) == 3 and sys.argv[2] == "--write":
        receipt.write_text(json.dumps(actual, indent=2, sort_keys=True) + "\n")
    else:
        assert json.loads(receipt.read_text()) == actual, "SDK artifact receipt mismatch"
    print(actual["sha256"])
