#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify a delivered universal APK or the selected APK set for one device."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sys
import subprocess
import tempfile
import zipfile

from bundled_changelog import verify_archive

REQUIRED = {"libapp.so", "libflutter.so", "libocf_engine.so"}
UNIVERSAL_ABI_MACHINES = {"arm64-v8a": "AArch64", "x86_64": "Advanced Micro Devices X86-64"}
ABI_MACHINES = {**UNIVERSAL_ABI_MACHINES, "armeabi-v7a": "ARM"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def run(*args):
    return subprocess.run(
        [str(arg) for arg in args], check=True,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        env={**os.environ, "LC_ALL": "C"},
    ).stdout


def verified_armv7_sources(receipt_path, payload):
    if not receipt_path:
        return False
    receipt = json.loads(Path(receipt_path).read_text())
    if "artifacts" in receipt:
        require(receipt.get("schema") == 1, "Invalid Sources SDK artifact-set receipt")
        receipt = receipt["artifacts"].get("armeabi-v7a", {})
    return (receipt.get("abi") == "armeabi-v7a"
            and receipt.get("sdk_revision") == "c9b4bb1648595a27a566f0854694332bca58dd78"
            and receipt.get("vcpkg_revision") == "9e593bb18ea69cc5095e012465dcd675a822ed0d"
            and receipt.get("ndk") == "27.1.12297006"
            and receipt.get("min_api") == 28
            and receipt.get("jni_sha256") == "46f079b2a95c9210c17e037472408b12c4d5194032bf5eb241f7c041ee637900"
            and receipt.get("elf_load_alignment_min") == 4096
            and receipt.get("sha256") == hashlib.sha256(payload.read_bytes()).hexdigest())


def check(args):
    version_name = getattr(args, "version_name", None)
    expected = args.cert_sha256.replace(":", "").lower()
    require(re.fullmatch(r"[0-9a-f]{64}", expected), "Invalid SHA-256 certificate fingerprint")
    inputs = [Path(path).resolve(strict=True) for path in args.apk]
    require(len(set(inputs)) == len(inputs), "APK paths must be unique")
    require(not args.universal or len(inputs) == 1, "Supply exactly one universal APK")
    expected_abis = set(UNIVERSAL_ABI_MACHINES) if args.universal else {args.abi}
    play_armv7 = getattr(args, "play_armv7_rehearsal", False)
    require(not play_armv7 or (args.package == "org.ocfproject.ocf" and args.abi == "armeabi-v7a" and not args.universal),
            "ARMv7 Play rehearsal requires the exact ordinary package and selected ABI")
    require(args.abi != "armeabi-v7a" or args.package == "org.ocfproject.ocf.preview" or play_armv7,
            "ARMv7 is currently admitted only for Preview or explicit Play rehearsal")
    require(args.abi != "armeabi-v7a" or play_armv7 or len(inputs) == 1,
            "ARMv7 Preview requires one standalone APK")
    libs = {abi: set() for abi in expected_abis}
    split_names = set()
    base_count = 0
    enumerated = re.compile(r"lib/([^/]+)/([^/]+\.so)\Z")
    with tempfile.TemporaryDirectory(prefix="ocf-delivery-") as temp:
        payload = Path(temp) / "payload.so"
        for apk in inputs:
            certs = run(args.build_tools / "apksigner", "verify", "--print-certs", apk)
            found = re.findall(
                r"^Signer #\d+ certificate SHA-256 digest: ([0-9a-fA-F]+)$",
                certs, re.MULTILINE,
            )
            require([entry.lower() for entry in found] == [expected],
                    f"{apk.name}: unexpected current signer(s): {', '.join(found)}")
            meta = run(args.build_tools / "aapt2", "dump", "badging", apk)
            row = next((line for line in meta.splitlines() if line.startswith("package: ")), "")
            fields = dict(re.findall(r"(\w+)='([^']*)'", row))
            require(fields.get("name") == args.package, f"{apk.name}: unexpected package")
            require(fields.get("versionCode") == args.version_code,
                    f"{apk.name}: unexpected version code")
            split = fields.get("split")
            if split:
                require(not args.universal, f"{apk.name}: a split is not a universal APK")
                require(split not in split_names, f"{apk.name}: duplicate split: {split}")
                split_names.add(split)
            else:
                base_count += 1
                # The English-only baseline deliberately does not expose an
                # Android Settings language picker. Dependency translations
                # must not turn on a merged/generated locale policy silently.
                manifest = run(
                    args.build_tools / "aapt2", "dump", "xmltree",
                    "--file", "AndroidManifest.xml", apk,
                )
                require(re.search(r"(?m)^\s*E: application\b", manifest),
                        f"{apk.name}: invalid base Android manifest output")
                require(not re.search(r"(?m)^\s*A: (?:android:)?localeConfig\b", manifest),
                        f"{apk.name}: Android app-language settings are not approved")
            run(args.build_tools / "zipalign", "-c", "-P", "16", "4", apk)
            with zipfile.ZipFile(apk) as archive:
                require("assets/ocf-sources-local-qualification.txt" not in archive.namelist(),
                        f"{apk.name}: local Sources qualification is not a signing input")
                if not split and (args.package == "org.ocfproject.ocf.preview" or version_name):
                    version = fields.get("versionName", "")
                    require(not version_name or version_name == version,
                            f"{apk.name}: unexpected version name")
                    verify_archive(archive, version)
                    print(f"Verified {apk.name}: bundled changelog for {version}")
                for item in archive.infolist():
                    found = enumerated.fullmatch(item.filename)
                    if not found:
                        continue
                    abi, name = found.groups()
                    require(abi in expected_abis, f"{apk.name}: unexpected ABI: {abi}")
                    require(name not in libs[abi], f"{apk.name}: duplicate library: {abi}/{name}")
                    require(item.compress_type == zipfile.ZIP_STORED,
                            f"{apk.name}: compressed native library: {name}")
                    with archive.open(item) as source, payload.open("wb") as dest:
                        shutil.copyfileobj(source, dest)
                    headers = run("readelf", "-hW", payload)
                    require(re.search(r"Machine:\s*" + ABI_MACHINES[abi] + r"\s*$",
                                      headers, re.MULTILINE), f"{apk.name}: wrong ELF machine")
                    segments = [int(s.split()[-1], 16) for s in run("readelf", "-lW", payload).splitlines()
                                if s.strip().startswith("LOAD ")]
                    minimum_alignment = 0x4000
                    if abi == "armeabi-v7a":
                        if name == "libc++_shared.so":
                            minimum_alignment = 0x1000
                        elif name == "libmega.so" and verified_armv7_sources(getattr(args, "sources_sdk_receipt", None), payload):
                            minimum_alignment = 0x1000
                    require(segments and min(segments) >= minimum_alignment,
                            f"{apk.name}: {name} fails ELF {minimum_alignment // 1024} KiB alignment")
                    libs[abi].add(name)
            print(f"Verified {apk.name}: {split or 'base'}, signer, package, version and ZIP alignment")
    require(base_count == 1, "Supply exactly one base APK")
    for abi, names in sorted(libs.items()):
        required = REQUIRED | ({"libc++_shared.so", "libocf_labs_projectm.so", "libprojectM-4.so"} if abi == "armeabi-v7a" else set())
        require(required <= names, f"{abi}: missing native libraries: {', '.join(sorted(required - names))}")
        print(f"Verified {abi} native inventory and ELF alignment:", ", ".join(sorted(names)))
    print("Static verification only; install, update availability and data retention are untested.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-tools", required=True, type=Path)
    parser.add_argument("--package", required=True)
    parser.add_argument("--version-code", required=True)
    parser.add_argument("--version-name", help="Require this version and bundled notes")
    parser.add_argument("--cert-sha256", required=True, help="Expected distribution signer")
    parser.add_argument("--sources-sdk-receipt", type=Path, help="Exact independently verified SDK receipt from same admitted package")
    parser.add_argument("--play-armv7-rehearsal", action="store_true", help="Verify ordinary ARMv7 device-spec split set only")
    abi_mode = parser.add_mutually_exclusive_group(required=True)
    abi_mode.add_argument("--abi", choices=sorted(ABI_MACHINES))
    abi_mode.add_argument("--universal", action="store_true", help="Require both OCF ABIs in one APK")
    parser.add_argument("apk", nargs="+", help="Base and any selected split APKs (one device ABI)")
    try:
        check(parser.parse_args())
    except (ValueError, OSError, zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print(f"Verification failed: {error}", file=sys.stderr)
        raise SystemExit(1) from None
