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
PACKAGE_FLAGS = [flag for flag in REQUIRED_FLAGS if flag != "OCF_WINDOWS_PROJECTM_PACED_NULL_PROOF=true"] + [
    "OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL=true",
]
# Exact embedded-license source bytes observed in native ANGLE witness
# run 52322060780, then independently matched to the pinned upstream revisions.
EMBEDDED_ANGLE_NOTICES = {
    "licenses/ANGLE-embedded-source-notices/xxhash.c":
        "1f272cf1c2b5c5071204714da052b749993d0ba7328dee98694858ddc98e6902",
    "licenses/ANGLE-embedded-source-notices/xxhash.h":
        "b9dd4b48cd827d95e0ba1ce6d65b8cb986e2a1ae0fed51dcba59ced12a77c378",
    "licenses/ANGLE-embedded-source-notices/compression_utils_portable.cc":
        "5213dd083af3d7099251413e0fe8988ffe998b0dbee68722899910c480aea933",
    "licenses/ANGLE-embedded-source-notices/compression_utils_portable.h":
        "ad6e83438a781734e0b8873b846b3cafae5ca31e1bf2c56a3d8c7ea2d9dc0c19",
    "licenses/ANGLE-embedded-source-notices/wglext.h":
        "f6830dd670574c46dd58b119a21d857edc1dd161cba23e8644dffb6920999f68",
    "licenses/ANGLE-embedded-source-notices/wglext-MIT.txt":
        "1aac46284e9c59ac7118e523d6426a596b68c23047b872b278ef6797d6f610fe",
}
PACKAGE_NOTICES = [
    "licenses/projectM-LGPL-2.1.txt", "licenses/projectM-COPYING.txt", "licenses/projectM-AUTHORS.txt",
    "licenses/projectM-eval-MIT.md", "licenses/hlslparser-LICENSE.txt",
    "licenses/angle-copyright.txt", "licenses/libarchive-copyright.txt",
    "licenses/zlib-copyright.txt", "licenses/opengl-registry-copyright.txt",
    "licenses/egl-registry-copyright.txt", "licenses/projectM-portability.patch",
    "licenses/source-provenance.json", "licenses/glm-MIT.txt",
    "licenses/angle-chromium-zlib-LICENSE", "licenses/notice-inventory.json",
    "licenses/SOIL2-source-notices/SOIL2.c", "licenses/SOIL2-source-notices/image_helper.c",
    "licenses/SOIL2-source-notices/stb_image.h",
    *EMBEDDED_ANGLE_NOTICES,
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

def verify(root, defines, mode="paced"):
    if mode not in {"paced", "package"}:
        raise ValueError("Unknown held qualification mode")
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
    if mode == "package":
        if not all(path in receipt["files"] for path in PACKAGE_NOTICES):
            raise ValueError("Package rehearsal source/notice material incomplete")
        if receipt["files"]["licenses/projectM-portability.patch"]["sha256"] != patch:
            raise ValueError("Exact portability patch differs")
        inventory = json.loads((root / "licenses/notice-inventory.json").read_text(encoding="utf-8"))
        if (inventory.get("status") != "held-notice-inventory"
                or inventory.get("distribution_authorized") is not False
                or inventory.get("glm") != "fe7c7b5ac15ba8d5c9c45984831dc2e830726b33"
                or inventory.get("glm_headers_exact") != 264
                or inventory.get("glm_only_build_file_differs") is not True
                or inventory.get("chromium_zlib") != "4028ebf8710ee39d2286cb0f847f9b95c59f84d8"
                or not inventory.get("angle_notices")):
            raise ValueError("Expected exact source-bound third-party notice inventory")
        for name, item in inventory["angle_notices"].items():
            path = "licenses/ANGLE-source-notices/" + name
            if (path not in receipt["files"] or receipt["files"][path]["sha256"] != item.get("sha256")):
                raise ValueError("ANGLE third-party notice inventory differs")
        if inventory.get("embedded_angle_source_notices") != EMBEDDED_ANGLE_NOTICES:
            raise ValueError("Exact embedded ANGLE source-license evidence missing")
        for path, expected in EMBEDDED_ANGLE_NOTICES.items():
            if receipt["files"].get(path, {}).get("sha256") != expected:
                raise ValueError("Embedded ANGLE source-license bytes differ")
        provenance = json.loads((root / "licenses/source-provenance.json").read_text(encoding="utf-8"))
        if (provenance.get("schema") != 1 or provenance.get("status") != "held-source-provenance"
                or provenance.get("distribution_authorized") is not False
                or provenance.get("portability_diff_sha256") != patch
                or provenance.get("pins") != {key: EXPECTED[key] for key in
                    ("projectm", "evaluator", "angle", "registry", "libarchive")}):
            raise ValueError("Exact held source provenance missing")
        for name in ("projectm_tree", "evaluator_tree", "registry_tree"):
            digest = provenance.get(name, "")
            if len(digest) != 40 or any(c not in "0123456789abcdef" for c in digest):
                raise ValueError("Missing source tree identity")
        ports = provenance.get("ports", {})
        for port in ("angle", "libarchive", "zlib"):
            for member in ("portfile.cmake", "vcpkg.json"):
                digest = ports.get("ports/" + port + "/" + member, "")
                if len(digest) != 64 or any(c not in "0123456789abcdef" for c in digest):
                    raise ValueError("Missing exact dependency port provenance")
    opposite = ("OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL" if mode == "paced"
                else "OCF_WINDOWS_PROJECTM_PACED_NULL_PROOF")
    if any(flag.split("=")[0] == opposite for flag in decoded):
        raise ValueError("Mixed or disallowed native qualification mode")
    required_flags = REQUIRED_FLAGS if mode == "paced" else PACKAGE_FLAGS
    for flag in required_flags:
        if decoded.count(flag) != 1 or len([x for x in decoded if x.split("=")[0] == flag.split("=")[0]]) != 1:
            raise ValueError("Exact proof Dart flags missing or duplicated")
    if "OCF_STORE_BUILD=true" in decoded or "OCF_APPLE_PRODUCTION=true" in decoded:
        raise ValueError("Production/store flags forbidden in native proof")
    return hashlib.sha256(receipt_file.read_bytes()).hexdigest()

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("prefix")
    parser.add_argument("--dart-defines", required=True)
    parser.add_argument("--mode", choices=("paced", "package"), default="paced")
    args = parser.parse_args()
    print(verify(args.prefix, args.dart_defines, args.mode))
