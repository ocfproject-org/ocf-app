#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Emit the Android Preview update receipt only from verified signed APKs."""

import argparse
import hashlib
import json
import os
import tempfile
import zipfile
from pathlib import Path
import re
import subprocess
import sys

PACKAGE = "org.ocfproject.ocf.preview"
ARCH = {"arm64": "arm64-v8a", "x64": "x86_64"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-tools", type=Path, required=True)
    parser.add_argument("--apkanalyzer", type=Path,
                        help="APK Analyzer for strict current installer manifest verification")
    parser.add_argument("--armv7-only", action="store_true",
                        help="Emit a separate one-ABI ARMv7 Preview receipt; never pair with legacy ABIs")
    parser.add_argument("--tag", required=True)
    parser.add_argument("--build", type=int, required=True)
    parser.add_argument("--cert-sha256", required=True)
    parser.add_argument("apk", nargs="+", type=Path)
    args = parser.parse_args()

    if not re.fullmatch(r"v\d{1,8}\.\d{1,8}\.\d{1,8}-alpha\.\d{1,8}", args.tag):
        parser.error("Android Preview requires an exact alpha tag")
    if not 0 < args.build <= 2100000000:
        parser.error("Invalid Android build code")
    signer = args.cert_sha256.replace(":", "").lower()
    if not re.fullmatch(r"[0-9a-f]{64}", signer):
        parser.error("Expected Preview signer must be SHA-256")

    arch_map = {"armv7": "armeabi-v7a"} if args.armv7_only else ARCH
    if args.armv7_only and len(args.apk) != 1:
        parser.error("ARMv7 receipt requires exactly one APK")
    assets = {}
    for path in args.apk:
        path = path.resolve(strict=True)
        architecture = next(
            (
                arch for arch in arch_map
                if path.name == f"ocf-preview_{args.tag[1:]}_android_{arch}.apk"
            ),
            None,
        )
        if architecture is None or architecture in assets:
            parser.error(f"Invalid or repeated APK filename: {path.name}")
        size = path.stat().st_size
        if not 0 < size <= 512 * 1024 * 1024:
            parser.error(f"Invalid APK size: {path.name}")
        abi = arch_map[architecture]
        # Receipt generation is a current-candidate gate even when invoked
        # directly, not only through the signed-delivery wrapper.
        analyzer = args.apkanalyzer or Path(os.environ.get("APKANALYZER",
            str(args.build_tools.parent.parent / "cmdline-tools/latest/bin/apkanalyzer")))
        with tempfile.TemporaryDirectory(prefix="ocf-preview-receipt-") as root:
            manifest = Path(root) / "manifest.xml"
            manifest.write_bytes(subprocess.check_output([analyzer, "manifest", "print", path]))
            subprocess.run([sys.executable, str(Path(__file__).with_name("check-android-installer-manifest.py")),
                            "--channel", "github-preview", str(manifest)], check=True, stdout=sys.stderr)
            sources_args=[]
            # Signed updater receipts independently bind the actual ARMv7 SDK
            # bytes to the protected package's exact reviewed Sources scope.
            # The local-only qualification marker is always rejected by the
            # signed delivery verifier.
            if architecture=="armv7":
                import guided_android_release_policy as guided
                with zipfile.ZipFile(path) as archive:
                    marker="assets/"+guided.PACKAGE_SOURCES
                    if marker in archive.namelist():
                        item=archive.getinfo(marker)
                        if item.file_size>16384:parser.error("Unsafe Sources review marker")
                        review=json.loads(archive.read(item))
                        scope=review["expected_platforms"]
                        if scope==guided.SOURCES_ALL:
                            receipt=guided.verify_sources_package(Path(__file__).resolve().parents[1],path,scope,"github-preview","armv7")
                            receipt_path=Path(root)/"sources-sdk-receipt.json"
                            receipt_path.write_text(json.dumps(receipt))
                            sources_args=["--sources-sdk-receipt",str(receipt_path)]
            subprocess.run(
                [
                    "python3", str(Path(__file__).with_name("check-android-delivery.py")),
                    "--build-tools", str(args.build_tools), "--package", PACKAGE,
                    "--version-code", str(args.build), "--cert-sha256", signer,
                    "--abi", abi, *sources_args, str(path),
                ],
                check=True, stdout=sys.stderr,
            )
        badging = subprocess.check_output(
            [args.build_tools / "aapt2", "dump", "badging", path], text=True,
        )
        version = re.search(r"^package: .* versionName='([^']+)'", badging, re.M)
        sdk = re.search(r"^(?:minSdkVersion|sdkVersion):'([0-9]+)'$", badging, re.M)
        if not version or version[1] != args.tag[1:]:
            parser.error(f"APK version name does not match tag: {path.name}")
        if not sdk or not 0 < int(sdk[1]) <= 1000:
            parser.error(f"Missing or invalid minimum SDK: {path.name}")
        digest = hashlib.sha256()
        with path.open("rb") as data:
            for chunk in iter(lambda: data.read(1024 * 1024), b""):
                digest.update(chunk)
        assets[architecture] = {
            "file": path.name, "package": PACKAGE, "abi": abi,
            "build": args.build, "minimumSdk": int(sdk[1]), "signerSha256": signer,
            "bytes": size, "sha256": digest.hexdigest(),
        }
    print(json.dumps({
        "schema": 1, "tag": args.tag,
        "assets": [assets[key] for key in sorted(assets)],
    }, indent=2))


if __name__ == "__main__":
    main()
