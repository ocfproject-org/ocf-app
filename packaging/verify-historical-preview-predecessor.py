#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reverify only the exact publicly released alpha.289 predecessor pair.

This historical readback-only tool cannot generate a receipt for a candidate.
The candidate checker/receipt generator always require the new scoped query.
"""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET

TAG = 'v0.1.0-alpha.289'
CODE = 2289
PACKAGE = 'org.ocfproject.ocf.preview'
SIGNER = '768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c'
RECEIPT_SHA = '68696405adbe19693957cb2a6bf54f28ceff76f126dd491b603a1f9dcc8771d4'
PINNED = {
    'ocf-preview_0.1.0-alpha.289_android_arm64.apk': ('arm64-v8a', 54603393, '7b044487df61092e5c592a18a574168c8b73cfd4f0634589172bd4a2436591f4'),
    'ocf-preview_0.1.0-alpha.289_android_x64.apk': ('x86_64', 56127087, 'ce68b46ecbcb96e12735cdb344609440132097358665f27c9078b6cbc28fed3a'),
}


def verify_pins(receipt, apks):
    raw = receipt.read_bytes()
    if hashlib.sha256(raw).hexdigest() != RECEIPT_SHA:
        raise ValueError('Not the exact historical alpha.289 public receipt')
    expected = {"schema": 1, "tag": TAG, "assets": [
        {"file": name, "package": PACKAGE, "abi": abi, "build": CODE,
         "minimumSdk": 24, "signerSha256": SIGNER, "bytes": size, "sha256": sha}
        for name, (abi, size, sha) in sorted(PINNED.items())]}
    if json.loads(raw) != expected:
        raise ValueError('Unexpected historical receipt identity')
    if len(apks) != len(PINNED) or {p.name for p in apks} != set(PINNED):
        raise ValueError('Expected exactly both pinned historical alpha.289 APKs')
    for apk in apks:
        _, size, sha = PINNED[apk.name]
        if apk.stat().st_size != size:
            raise ValueError('Historical predecessor size mismatch')
        digest = hashlib.sha256()
        with apk.open('rb') as f:
            for chunk in iter(lambda: f.read(1024 * 1024), b''):
                digest.update(chunk)
        if digest.hexdigest() != sha:
            raise ValueError('Historical predecessor hash mismatch')


def verify(receipt, apks, build_tools, analyzer):
    verify_pins(receipt, apks)
    here = Path(__file__).resolve().parent
    spec = importlib.util.spec_from_file_location('manifest_check', here / 'check-android-installer-manifest.py')
    checker = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(checker)
    for apk in apks:
        abi, _, _ = PINNED[apk.name]
        subprocess.run([sys.executable, str(here / 'check-android-delivery.py'),
                        '--build-tools', str(build_tools), '--package', PACKAGE,
                        '--version-code', str(CODE), '--version-name', TAG[1:],
                        '--cert-sha256', SIGNER, '--abi', abi, str(apk)], check=True)
        manifest = ET.fromstring(subprocess.check_output([analyzer, 'manifest', 'print', apk]))
        # Legacy contract is inaccessible from the candidate validator's CLI.
        # The exact two APK hashes, signer and native metadata were checked above.
        checker._check_root(manifest, 'github-preview', historical_preview=True)
        print(f'Exact historical predecessor admitted: {apk.name}')


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--receipt', type=Path, required=True)
    cli.add_argument('--build-tools', type=Path, required=True)
    cli.add_argument('--apkanalyzer', type=Path, required=True)
    cli.add_argument('apk', nargs=2, type=Path)
    args = cli.parse_args()
    try:
        verify(args.receipt, args.apk, args.build_tools, args.apkanalyzer)
    except (ValueError, OSError, ET.ParseError, subprocess.CalledProcessError) as exc:
        cli.error(str(exc))


if __name__ == '__main__':
    main()
