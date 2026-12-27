#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Strict candidate-only native prefix admission (not a publisher signature)."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path

EXPECTED = {
    "schema": 1,
    "status": "windows-projectm-candidate-only",
    "projectm": "4967dc003e5206d7df3ff447287f7609c47d2343",
    "evaluator": "e8c311e86f4d8c082e96e02b6a33525034eee6d4",
    "angle": "d9fc4a372074b1079c193c422fc4a180e79b6636",
    "registry": "7147ac1294ef9647e8679e1183ac440a5d0a63b7",
    "libarchive": "3.8.7",
    "arch": "x64",
}
REQUIRED_FLAGS = [
    "OCF_WINDOWS_PROJECTM_PROOF=true",
    "OCF_WINDOWS_PROJECTM_ANALYSIS_PROOF=true",
    "OCF_WINDOWS_PROJECTM_PACED_NULL_PROOF=true",
    "OCF_LABS_ORIGINAL_MOTION=true",
    "OCF_EXPERIMENTAL_VISUAL_SOURCES=true",
]
REQUIRED_FILES = [
    "bin/projectM-4.dll", "bin/libEGL.dll", "bin/libGLESv2.dll", "bin/archive.dll",
    "lib/projectM-4.lib", "lib/libEGL.lib", "lib/libGLESv2.lib", "lib/archive.lib",
    "include/projectM-4/projectM.h", "include/projectM-4/projectM_export.h",
    "include/EGL/egl.h", "include/EGL/eglext_angle.h", "include/GLES3/gl3.h",
    "include/archive.h", "include/archive_entry.h",
]
def identity(path):
    size = path.stat().st_size
    if not 0 < size <= 200 << 20:
        raise ValueError("Native prefix member exceeds bound")
    return {"bytes": size, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}

def manifest_files(root):
    files = {}
    for path in sorted(root.rglob("*")):
        if path.is_symlink() or (hasattr(os.path, "isjunction") and os.path.isjunction(path)):
            raise ValueError("Native prefix link/reparse point forbidden")
        if path.is_file():
            relative = path.relative_to(root).as_posix()
            if relative != "receipt.json":
                files[relative] = identity(path)
        elif not path.is_file() and not path.is_dir():
            raise ValueError("Unexpected native prefix member")
    return files

def verify(root, defines):
    root = Path(root)
    if not root.is_dir() or root.is_symlink() or (hasattr(os.path, "isjunction") and os.path.isjunction(root)):
        raise ValueError("Native proof prefix unavailable")
    receipt_file = root / "receipt.json"
    if receipt_file.is_symlink() or receipt_file.stat().st_size > 1 << 20:
        raise ValueError("Native receipt invalid")
    receipt = json.loads(receipt_file.read_text(encoding="utf-8"))
    if set(receipt) != set(EXPECTED) | {"portability_diff_sha256", "files"} or {key: receipt.get(key) for key in EXPECTED} != EXPECTED:
        raise ValueError("Native source identity mismatch")
    patch = receipt.get("portability_diff_sha256", "")
    if len(patch) != 64 or any(c not in "0123456789abcdef" for c in patch):
        raise ValueError("Native source diff identity missing")
    if receipt.get("files") != manifest_files(root):
        raise ValueError("Native proof prefix file set or hashes differ")
    if not all(path in receipt["files"] for path in REQUIRED_FILES):
        raise ValueError("Required native renderer/import/headers absent")
    decoded = [base64.b64decode(x, validate=True).decode() for x in defines.split(",") if x]
    for flag in REQUIRED_FLAGS:
        if decoded.count(flag) != 1 or len([x for x in decoded if x.split("=")[0] == flag.split("=")[0]]) != 1:
            raise ValueError("Exact proof Dart flags missing or duplicated")
    if "OCF_STORE_BUILD=true" in decoded or "OCF_APPLE_PRODUCTION=true" in decoded:
        raise ValueError("Production/store flags forbidden in native proof")
    return hashlib.sha256(receipt_file.read_bytes()).hexdigest()

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("prefix")
    parser.add_argument("--dart-defines", required=True)
    args = parser.parse_args()
    print(verify(args.prefix, args.dart_defines))
