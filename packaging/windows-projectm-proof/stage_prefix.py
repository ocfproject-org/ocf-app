#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

from verify_prefix import EXPECTED, REQUIRED_FILES, manifest_files

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])

def stage(source, build, vcpkg, out):
    source, build, vcpkg, out = map(Path, (source, build, vcpkg, out))
    assert git(source, "rev-parse", "HEAD").decode().strip() == EXPECTED["projectm"]
    assert git(source / "vendor/projectm-eval", "rev-parse", "HEAD").decode().strip() == EXPECTED["evaluator"]
    assert not git(source / "vendor/projectm-eval", "diff", "--name-only")
    assert git(vcpkg, "rev-parse", "HEAD").decode().strip() == EXPECTED["registry"]
    actual_changes = set(git(source, "diff", "--name-only").decode().splitlines())
    assert actual_changes == {"CMakeLists.txt", "src/libprojectM/projectM-opengl.h", "vendor/SOIL2/SOIL2.c",
                              "src/libprojectM/Renderer/FileScanner.cpp", "src/libprojectM/Renderer/TextureManager.cpp"}
    diff = git(source, "diff", "--binary")
    installed = build / "vcpkg_installed/x64-windows-projectm-release"
    out.mkdir(parents=False, exist_ok=False)
    for name in ("bin", "lib", "include", "licenses"):
        (out / name).mkdir()

    def copy(src, dst):
        if not src.is_file() or src.is_symlink() or dst.exists():
            raise ValueError(f"Invalid or colliding staged dependency: {src.name}")
        shutil.copyfile(src, dst)

    for dll in sorted((installed / "bin").glob("*.dll")):
        copy(dll, out / "bin" / dll.name)
    for name in ("libEGL.lib", "libGLESv2.lib", "archive.lib"):
        copy(installed / "lib" / name, out / "lib" / name)
    for name in ("projectM-4.dll", "projectM-4.lib"):
        matches = list((build / "projectm").rglob(name))
        if len(matches) != 1:
            raise ValueError(f"Ambiguous renderer build output: {name}")
        copy(matches[0], out / ("bin" if name.endswith(".dll") else "lib") / name)

    for folder in ("EGL", "GLES2", "GLES3", "KHR"):
        shutil.copytree(installed / "include" / folder, out / "include" / folder)
    for name in ("archive.h", "archive_entry.h"):
        copy(installed / "include" / name, out / "include" / name)
    shutil.copytree(source / "src/api/include/projectM-4", out / "include/projectM-4")
    for generated in (build / "projectm/src/api/include/projectM-4").glob("*.h"):
        copy(generated, out / "include/projectM-4" / generated.name)

    copy(source / "LICENSE.txt", out / "licenses/projectM-LGPL-2.1.txt")
    copy(source / "AUTHORS.txt", out / "licenses/projectM-AUTHORS.txt")
    copy(source / "COPYING", out / "licenses/projectM-COPYING.txt")
    copy(source / "vendor/projectm-eval/LICENSE.md", out / "licenses/projectM-eval-MIT.md")
    copy(source / "vendor/hlslparser/LICENSE", out / "licenses/hlslparser-LICENSE.txt")
    for notice in sorted((installed / "share").glob("*/copyright")):
        copy(notice, out / "licenses" / (notice.parent.name + "-copyright.txt"))
    # Exact source/patch receipts are prepared, not a distribution license
    # assertion. Any future release requires independently complete notices.
    (out / "licenses" / "projectM-portability.patch").write_bytes(diff)
    # Exact source provenance is audit evidence, not a rights-complete claim.
    # Preserve the tracked source, evaluator, dependency ports and patch
    # identities; full corresponding-source archive is an independent gate.
    provenance = {
        "schema": 1, "status": "held-source-provenance",
        "projectm_tree": git(source, "rev-parse", "HEAD^{tree}").decode().strip(),
        "evaluator_tree": git(source / "vendor/projectm-eval", "rev-parse", "HEAD^{tree}").decode().strip(),
        "registry_tree": git(vcpkg, "rev-parse", "HEAD^{tree}").decode().strip(),
        "pins": {key: EXPECTED[key] for key in ("projectm", "evaluator", "angle", "registry", "libarchive")},
        "portability_diff_sha256": hashlib.sha256(diff).hexdigest(),
        "ports": {
            path.relative_to(vcpkg).as_posix(): hashlib.sha256(path.read_bytes()).hexdigest()
            for name in ("angle", "libarchive", "zlib")
            for path in sorted((vcpkg / "ports" / name).rglob("*")) if path.is_file()
        },
        "distribution_authorized": False,
    }
    (out / "licenses/source-provenance.json").write_text(json.dumps(provenance, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    receipt = {**EXPECTED, "portability_diff_sha256": hashlib.sha256(diff).hexdigest(),
               "files": manifest_files(out)}
    if not all(name in receipt["files"] for name in REQUIRED_FILES):
        raise ValueError("Native staging incomplete")
    (out / "receipt.json").write_text(json.dumps(receipt, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": receipt["status"], "files": len(receipt["files"]),
                      "receipt_sha256": hashlib.sha256((out / "receipt.json").read_bytes()).hexdigest()}))

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("source", "build", "vcpkg", "out"):
        parser.add_argument(name)
    args = parser.parse_args()
    stage(args.source, args.build, args.vcpkg, args.out)
