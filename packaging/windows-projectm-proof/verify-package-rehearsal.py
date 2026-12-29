#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify the real held portable package and exact renderer payload, not a release."""
import argparse
import hashlib
from importlib import import_module
import json
from pathlib import Path
import stat
import subprocess
from zipfile import ZipFile

from verify_prefix import EXPECTED, PACKAGE_NOTICES, manifest_files

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def verify(package, prefix, witness, source, out, version="0.1.0-alpha.350+60001"):
    if version not in {"0.1.0-alpha.350+60001", "0.1.0-alpha.355+60002"}:
        raise ValueError("Unreviewed held package identity")
    version_name, version_code = version.split("+")
    receipt_bytes = (prefix / "receipt.json").read_bytes()
    receipt = json.loads(receipt_bytes)
    if ({key: receipt.get(key) for key in EXPECTED} != EXPECTED or
            receipt.get("files") != manifest_files(prefix)):
        raise ValueError("Exact renderer prefix changed")
    witness_bytes = (witness / "receipt.json").read_bytes()
    evidence = json.loads(witness_bytes)
    if (evidence.get("status") != "held-source-witness-only" or
            evidence.get("distribution_authorized") is not False or
            evidence.get("app_revision") != source or
            evidence.get("prefix_receipt_sha256") != sha(receipt_bytes) or
            evidence.get("files") != manifest_files(witness)):
        raise ValueError("Source evidence differs from exact held package")
    if version == "0.1.0-alpha.355+60002":
        offline = import_module("offline-package-witness")
        offline_receipt = offline.verify_receipt(witness / "offline-codegen", source,
                                                 receipt["files"]["bin/projectM-4.dll"]["sha256"])
        if evidence.get("offline_codegen_receipt_sha256") != offline_receipt:
            raise ValueError("Held package missing exact offline native receipt")
    with ZipFile(package) as archive:
        names = {}
        for row in archive.infolist():
            name = row.filename.rstrip("/")
            if (not name or name.startswith("/") or "\\" in name or
                    any(part in ("", ".", "..") for part in name.split("/")) or
                    ":" in name or stat.S_ISLNK(row.external_attr >> 16) or
                    name.casefold() in names):
                raise ValueError("Unsafe or colliding package entry: " + name)
            names[name.casefold()] = row
        def member(name, limit=200 << 20):
            row = names[name.casefold()]
            if row.filename != name or row.is_dir() or not 0 < row.file_size <= limit:
                raise ValueError("Wrong bundle file: " + name)
            return archive.read(row)
        if "ocf-install-channel.json" in names:
            raise ValueError("Portable package gained Setup marker")
        for path, identity in receipt["files"].items():
            if path.startswith("bin/") and path.endswith(".dll"):
                target = path.removeprefix("bin/")
            elif path.startswith("licenses/"):
                target = "licenses/OCF-ProjectM/" + path.removeprefix("licenses/")
            else:
                continue
            raw = member(target)
            if len(raw) != identity["bytes"] or sha(raw) != identity["sha256"]:
                raise ValueError("Runtime or notice differs: " + target)
        if member("licenses/OCF-ProjectM/receipt.json") != receipt_bytes:
            raise ValueError("Installed exact prefix receipt missing")
        if not all("licenses/ocf-projectm/" + path.removeprefix("licenses/").casefold() in names
                   for path in PACKAGE_NOTICES):
            raise ValueError("Held package notice inventory incomplete")
        runner = member("ocf_preview.exe")
        if any(name in runner for name in
               (b"proofFrame", b"proofSetPackPreset", b"proofDownloadsStarted")):
            raise ValueError("Paced integration channel leaked into real package")
        locale = member("data/flutter_assets/assets/locale-package/receipt.json")
        language_receipt = json.loads(locale)
        if (language_receipt.get("app_revision") != source or
                language_receipt.get("channel") != "github-windows-preview" or
                language_receipt.get("version_name") != version_name or
                language_receipt.get("version_code") != int(version_code) or
                language_receipt.get("locales") != ["es", "pt-BR", "fr", "zh-Hans"] or
                language_receipt.get("official_localized_audio_available") is not False):
            raise ValueError("Exact ordinary locale payload fixture missing")
        manifest = {
            "schema": 1, "status": "held-package-rehearsal-only",
            "distribution_authorized": False, "source": source,
            "version": version, "zip_sha256": sha(package.read_bytes()),
            "prefix_receipt": sha(receipt_bytes), "source_witness": sha(witness_bytes),
            "locale_receipt": sha(locale), "runner_sha256": sha(runner),
            "engine_sha256": sha(member("ocf_engine.dll")),
            "files": sum(not row.is_dir() for row in archive.infolist()),
        }
    if version == "0.1.0-alpha.355+60002":
        manifest["offline_codegen_receipt_sha256"] = offline_receipt
    out.write_text(json.dumps(manifest, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest, sort_keys=True))

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("package", "prefix", "witness"):
        parser.add_argument(name, type=Path)
    parser.add_argument("source")
    parser.add_argument("output", type=Path)
    parser.add_argument("--version", default="0.1.0-alpha.350+60001")
    args = parser.parse_args()
    verify(args.package, args.prefix, args.witness, args.source, args.output, args.version)
