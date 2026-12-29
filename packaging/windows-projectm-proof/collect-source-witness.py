#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Collect exact source material in an owned scratch dir. No redistribution claim."""
import argparse
import hashlib
from importlib import import_module
import json
from pathlib import Path
import shutil
import subprocess

from verify_prefix import EXPECTED, manifest_files

DOWNLOADS = {
    "angle-source.tar.gz": "483f29b6eaac5c657a3aeb238e5da48b9dd92aaa0b5eb3b4f95ebd771360cea84249ef6870dac9e1fc3b6f6c8686fa46a7a45a89a912f9b4fc258575065a28c7",
    "libarchive-source.tar.gz": "de485dbca636803fce6720dede7d0a6c3315cb209489c94167dd9388ebe56ba8819d3118045308f05b935c954950202d0adb0485bc074bc04ca8c47877f1fe60",
    "zlib-source.tar.gz": "16fea4df307a68cf0035858abe2fd550250618a97590e202037acd18a666f57afc10f8836cbbd472d54a0e76539d0e558cb26f059d53de52ff90634bbf4f47d4",
    "egl-registry-source.tar.gz": "c7b09ded4964fa427546bd345a29325105b79079b59642214dc8f04de113f42de2bc4272dbbbd4a801d92afc20297442fdfa12043a0900cf1e2b1cd83f260883",
    "opengl-registry-source.tar.gz": "148e1bfe4cc199bcc2c23b22d0b3e4988a29389d7f510ba4a6340672dbb7ab99bb836d2c08587499484df704d51a1adf4f0dc3a30d5ad8977ee0ad339163b17e",
    "gni-to-cmake.py": "cf9dab1b59cd44b9ce05a2dc4636115e770dfe7d5cfbd90c3fef659628ac8155c57b866480f7cfe9a0afeb31ff5ce5eed74473f386120a7fc5910e8b032bd61d",
    "include_CMakeLists.txt": "a7ddf3c6df7565e232f87ec651cc4fd84240b8866609e23e3e6e41d22532fd34c70e0f3b06120fd3d6d930ca29c1d0d470d4c8cb7003a66f8c1a840a42f32949",
}
CHROMIUM_ZLIB = "4028ebf8710ee39d2286cb0f847f9b95c59f84d8"

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])

def digest(path, algorithm):
    with path.open("rb") as data:
        return hashlib.file_digest(data, algorithm).hexdigest()

def archive(root, rev, output, *paths):
    if git(root, "rev-parse", "HEAD").decode().strip() != rev:
        raise ValueError("Wrong source revision: " + output.name)
    subprocess.run(["git", "-C", str(root), "archive", "--format=tar",
                    "--output=" + str(output.resolve()), rev, *paths], check=True)

def collect(source, registry, chromium, prefix, app, output, *, offline_evidence=None, wheelhouse=None):
    for value in (source, registry, chromium, prefix, app):
        if not value.is_dir() or value.is_symlink():
            raise ValueError("Expected exact owned source/material directories")
    output.mkdir(parents=False, exist_ok=False)
    proof = app / "packaging/windows-projectm-proof"
    archive(source, EXPECTED["projectm"], output / "projectm-original.tar")
    archive(source / "vendor/projectm-eval", EXPECTED["evaluator"], output / "projectm-eval.tar")
    archive(chromium, CHROMIUM_ZLIB, output / "angle-chromium-zlib.tar")
    archive(registry, EXPECTED["registry"], output / "registry-ports-and-build-scripts.tar",
            "ports/angle", "ports/libarchive", "ports/zlib", "ports/vcpkg-cmake",
            "ports/vcpkg-cmake-config", "ports/vcpkg-get-python-packages", "ports/egl-registry",
            "ports/opengl-registry", "scripts", "triplets", "versions/baseline.json", "LICENSE.txt")
    patch = git(source, "diff", "--binary")
    if patch != (prefix / "licenses/projectM-portability.patch").read_bytes():
        raise ValueError("Reviewed portability patch changed")
    (output / "projectm-portability.patch").write_bytes(patch)
    shutil.copytree(prefix / "licenses", output / "notices")
    for name in ("CMakeLists.txt", "prepare-pinned-source.py", "vcpkg.json", "stage_prefix.py",
                 "verify_prefix.py", "triplets/x64-windows-projectm-release.cmake"):
        target = output / "recipe" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(proof / name, target)
    # vcpkg's exact port hashes identify original downloaded source files;
    # do not accept a similarly named but different archive.
    candidates = {}
    for file in (registry / "downloads").iterdir():
        if file.is_file() and not file.is_symlink() and file.stat().st_size <= 512 << 20:
            value = digest(file, "sha512")
            if value in DOWNLOADS.values():
                if value in candidates:
                    raise ValueError("Ambiguous exact source download")
                candidates[value] = file
    for name, expected in DOWNLOADS.items():
        if expected not in candidates:
            raise ValueError("Missing exact pinned original: " + name)
        shutil.copyfile(candidates[expected], output / name)
    if (offline_evidence is None) != (wheelhouse is None):
        raise ValueError("Require both offline evidence and held wheelhouse")
    offline_sha = None
    if offline_evidence is not None:
        offline_sha = import_module("offline-package-witness").collect_offline(
            offline_evidence, wheelhouse, registry, prefix,
            git(app, "rev-parse", "HEAD").decode().strip(), output / "offline-codegen")
    manifest = {
        "schema": 1, "status": "held-source-witness-only", "distribution_authorized": False,
        "app_revision": git(app, "rev-parse", "HEAD").decode().strip(),
        "projectm": EXPECTED["projectm"], "evaluator": EXPECTED["evaluator"],
        "registry": EXPECTED["registry"], "chromium_zlib": CHROMIUM_ZLIB,
        "prefix_receipt_sha256": digest(prefix / "receipt.json", "sha256"),
        "download_sha512": DOWNLOADS,
        "files": manifest_files(output),
    }
    if offline_sha is not None:
        manifest["offline_codegen_receipt_sha256"] = offline_sha
    (output / "receipt.json").write_text(json.dumps(manifest, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": manifest["status"], "files": len(manifest["files"]),
                      "receipt_sha256": digest(output / "receipt.json", "sha256")}))
if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("source", "registry", "chromium", "prefix", "app", "output"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--offline-evidence", type=Path)
    parser.add_argument("--wheelhouse", type=Path)
    args = parser.parse_args()
    collect(args.source, args.registry, args.chromium, args.prefix, args.app, args.output,
            offline_evidence=args.offline_evidence, wheelhouse=args.wheelhouse)
