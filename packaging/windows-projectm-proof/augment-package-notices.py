#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Gather conservative pinned third-party license evidence; legal admission stays held."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import tarfile

from verify_prefix import EMBEDDED_ANGLE_NOTICES, manifest_files
from stage_prefix import git
collect = __import__("importlib").import_module("collect-source-witness")
GLM = "fe7c7b5ac15ba8d5c9c45984831dc2e830726b33"

# Exact wglext.h is SPDX MIT with the copyright below; carry the complete
# standard MIT grant as well as the byte-identical source notice.
WGL_MIT = b"""MIT License

Copyright 2013-2026 The Khronos Group Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
"""


def exact_archive_member(archive_path, relative):
    content = None
    with tarfile.open(archive_path, "r:gz") as archive:
        for row in archive:
            name = PurePosixPath(row.name)
            if "/".join(name.parts[1:]) != relative:
                continue
            if (content is not None or name.is_absolute() or ".." in name.parts
                    or not row.isfile() or not 0 < row.size <= 1 << 20):
                raise ValueError("Unexpected or duplicate exact source member")
            content = archive.extractfile(row).read(row.size + 1)
            if len(content) != row.size:
                raise ValueError("Incomplete exact source member")
    if content is None:
        raise ValueError("Missing exact source member")
    return content


def blobs(root, prefix):
    rows = git(root, "ls-tree", "-r", "HEAD", "--", prefix).decode().splitlines()
    return {line.split("\t", 1)[1].removeprefix(prefix + "/"): line.split()[2]
            for line in rows if line.split()[1] == "blob"}

def augment(source, registry, chromium, glm, prefix):
    receipt_file = prefix / "receipt.json"
    receipt = json.loads(receipt_file.read_text(encoding="utf-8"))
    if receipt.get("files") != manifest_files(prefix):
        raise ValueError("Native receipt changed before notice gathering")
    if git(glm, "rev-parse", "HEAD").decode().strip() != GLM:
        raise ValueError("Wrong GLM notice version")
    if git(chromium, "rev-parse", "HEAD").decode().strip() != collect.CHROMIUM_ZLIB:
        raise ValueError("Wrong ANGLE Chromium zlib notice source")
    vendor, upstream = blobs(source, "vendor/glm"), blobs(glm, "glm")
    modified = {path for path, sha in vendor.items() if upstream.get(path) != sha}
    if len(vendor) != 265 or modified != {"CMakeLists.txt"}:
        raise ValueError("Vendored GLM headers differ from exact notice source")
    directory = prefix / "licenses"
    manual = git(glm, "show", "HEAD:manual.md")
    start = manual.index(b"### The MIT License\n")
    end = manual.index(b"\n![]", start)
    (directory / "glm-MIT.txt").write_bytes(manual[start:end])
    # Preserve exact upstream source license-bearing files as conservative
    # evidence instead of paraphrasing any grant or dropping an attribution.
    soil = directory / "SOIL2-source-notices"
    soil.mkdir()
    for name in ("SOIL2.c", "SOIL2.h", "image_DXT.c", "image_helper.c",
                 "stb_image.h", "stb_image_write.h"):
        (soil / name).write_bytes(git(source, "show", "HEAD:vendor/SOIL2/" + name))
    (directory / "angle-chromium-zlib-LICENSE").write_bytes(git(chromium, "show", "HEAD:LICENSE"))
    angle_digest = collect.DOWNLOADS["angle-source.tar.gz"]
    files = [path for path in (registry / "downloads").iterdir()
             if path.is_file() and not path.is_symlink() and path.stat().st_size <= 512 << 20
             and collect.digest(path, "sha512") == angle_digest]
    if len(files) != 1:
        raise ValueError("Expected one exact ANGLE original source archive")
    notices = directory / "ANGLE-source-notices"
    notices.mkdir()
    embedded = directory / "ANGLE-embedded-source-notices"
    embedded.mkdir()
    embedded_seen = {}
    upstream_xxhash = {"src/common/third_party/xxhash/" + name: name
                       for name in ("xxhash.c", "xxhash.h")}

    def retain_embedded(name, content):
        key = "licenses/ANGLE-embedded-source-notices/" + name
        digest = hashlib.sha256(content).hexdigest()
        if key in embedded_seen or EMBEDDED_ANGLE_NOTICES.get(key) != digest:
            raise ValueError("Unexpected embedded ANGLE source-license bytes")
        (embedded / name).write_bytes(content)
        embedded_seen[key] = digest

    for name in ("compression_utils_portable.cc", "compression_utils_portable.h"):
        retain_embedded(name, git(chromium, "show", "HEAD:google/" + name))

    opengl_digest = collect.DOWNLOADS["opengl-registry-source.tar.gz"]
    opengl = [path for path in (registry / "downloads").iterdir()
              if path.is_file() and not path.is_symlink() and path.stat().st_size <= 512 << 20
              and collect.digest(path, "sha512") == opengl_digest]
    if len(opengl) != 1:
        raise ValueError("Expected one exact OpenGL registry source archive")
    header = exact_archive_member(opengl[0], "api/GL/wglext.h")
    if (b"Copyright 2013-2026 The Khronos Group Inc." not in header
            or b"SPDX-License-Identifier: MIT" not in header):
        raise ValueError("Unexpected Khronos header copyright or SPDX grant")
    retain_embedded("wglext.h", header)
    retain_embedded("wglext-MIT.txt", WGL_MIT)

    index = {}
    total = 0
    with tarfile.open(files[0], "r:gz") as archive:
        for row in archive:
            name = PurePosixPath(row.name)
            relative = "/".join(name.parts[1:])
            if relative in upstream_xxhash:
                if name.is_absolute() or ".." in name.parts or not row.isfile() or not 0 < row.size <= 1 << 20:
                    raise ValueError("Unexpected embedded ANGLE source member")
                content = archive.extractfile(row).read(row.size + 1)
                if len(content) != row.size:
                    raise ValueError("Incomplete embedded ANGLE source member")
                retain_embedded(upstream_xxhash[relative], content)
            if not re.fullmatch(r"(?i)(license|copying|notice|copyright)([-_.].*)?", name.name):
                continue
            if not row.isfile():
                continue
            if name.is_absolute() or ".." in name.parts or not 0 < row.size <= 1 << 20:
                raise ValueError("Unexpected source notice archive member")
            content = archive.extractfile(row).read(row.size + 1)
            if len(content) != row.size:
                raise ValueError("Incomplete source notice member")
            total += len(content)
            if total > 32 << 20 or len(index) >= 2000:
                raise ValueError("Unexpected source notice volume")
            key = hashlib.sha256(row.name.encode()).hexdigest() + ".txt"
            if key in index:
                raise ValueError("Duplicate source notice member")
            (notices / key).write_bytes(content)
            index[key] = {"source_path": row.name, "sha256": hashlib.sha256(content).hexdigest()}
    if not index:
        raise ValueError("ANGLE source notices absent")
    if embedded_seen != EMBEDDED_ANGLE_NOTICES:
        raise ValueError("Required embedded ANGLE source-license evidence absent")
    inventory = {
        "schema": 1, "status": "held-notice-inventory", "distribution_authorized": False,
        "glm": GLM, "glm_headers_exact": 264, "glm_only_build_file_differs": True,
        "chromium_zlib": collect.CHROMIUM_ZLIB, "angle_archive_sha512": angle_digest,
        "opengl_archive_sha512": opengl_digest,
        "angle_notices": index,
        "embedded_angle_source_notices": embedded_seen,
    }
    (directory / "notice-inventory.json").write_text(json.dumps(inventory, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    receipt["files"] = manifest_files(prefix)
    receipt_file.write_text(json.dumps(receipt, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": inventory["status"], "angle_notices": len(index),
                      "prefix_receipt_sha256": collect.digest(receipt_file, "sha256")}))
if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("source", "registry", "chromium", "glm", "prefix"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    augment(args.source, args.registry, args.chromium, args.glm, args.prefix)
