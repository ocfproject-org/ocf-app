#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify unsigned Play archive ABI inventory and forbid private material."""
from pathlib import PurePosixPath
import re
import sys
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as bundle:
    paths = bundle.namelist()
    assert len(paths) == len(set(paths)), "Duplicate bundle paths"
    assert "base/manifest/AndroidManifest.xml" in paths, "Missing packaged manifest"
    assert not any(re.fullmatch(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)", p, re.I) for p in paths), "Unexpected signature"
    assert not any(PurePosixPath(p).suffix.lower() in {".p12", ".jks", ".keystore", ".pass", ".pem", ".ocfbackup"} for p in paths), "Unexpected private-file type"
    required = {"libapp.so", "libflutter.so", "libocf_engine.so"}
    libraries = set(p for p in paths if re.fullmatch(r"base/lib/[^/]+/[^/]+\.so", p))
    abis = {p.split("/")[2] for p in libraries}
    assert abis == {"arm64-v8a", "x86_64"}, f"Unexpected ABI set: {abis}"
    for abi in abis:
        present = {p.rsplit("/", 1)[-1] for p in libraries if p.split("/")[2] == abi}
        assert required <= present, f"{abi} missing {required - present}"
    assert bundle.testzip() is None, "Corrupt bundle ZIP entry"
