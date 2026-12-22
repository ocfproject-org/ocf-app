#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Inspect the actual unsigned Play intermediary's measured ProjectM inventory."""
from pathlib import Path, PurePosixPath
import re
import sys
from zipfile import ZipFile

ABIS = {"arm64-v8a", "x86_64"}
LIBS = {
    "libapp.so", "libflutter.so", "libocf_engine.so",
    "libocf_labs_projectm.so", "libprojectM-4.so", "libc++_shared.so",
}
PREFIX = "assets/ocf-eyes-open-notices/"
LIB = re.compile(r"base/lib/([^/]+)/(lib[-+._\w]+\.so)")
SIGNATURE = re.compile(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)", re.I)
PRIVATE = {".milk", ".zip", ".p12", ".jks", ".keystore", ".pass", ".pem", ".ocfbackup"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def verify(bundle_path, stage, output):
    notices = stage / PREFIX
    require(notices.is_dir() and not notices.is_symlink(), "Missing notices")
    expected = {p.name: p.read_bytes() for p in notices.iterdir()
                if p.is_file() and not p.is_symlink()}
    require(expected and len(expected) == len(list(notices.iterdir())), "Invalid staged notices")
    with ZipFile(bundle_path) as archive:
        names = archive.namelist()
        require(len(names) == len(set(names)), "Duplicate package member")
        require(not any(PurePosixPath(p).suffix.lower() in PRIVATE or SIGNATURE.fullmatch(p) for p in names),
                "Unexpected preset archive, private material or signature")
        actual = {p.removeprefix("base/" + PREFIX) for p in names
                  if p.startswith("base/" + PREFIX) and not p.endswith("/")}
        require(actual == set(expected), "Notice inventory mismatch")
        for name, data in expected.items():
            require(archive.read("base/" + PREFIX + name) == data,
                    "Notice bytes mismatch: " + name)
        libs = {}
        for name in names:
            match = LIB.fullmatch(name)
            if match:
                abi, library = match.groups()
                libs.setdefault(abi, set()).add(library)
        require(set(libs) == ABIS, "Unexpected ABI set")
        for abi, present in libs.items():
            require(LIBS <= present, "Missing measured renderer in " + abi)
        require(archive.testzip() is None, "Corrupt package member")
        output.mkdir()  # Fail closed; must be a fresh private scratch directory.
        for abi, present in libs.items():
            target = output / abi
            target.mkdir()
            for library in sorted(present):
                (target / library).write_bytes(archive.read(f"base/lib/{abi}/{library}"))
    print("Verified both Play ABI inventories, renderer notices and unsigned archive bytes.")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: check-joint-play-visualizer.py ARCHIVE STAGE FRESH_OUT")
    verify(*(Path(p) for p in sys.argv[1:]))
