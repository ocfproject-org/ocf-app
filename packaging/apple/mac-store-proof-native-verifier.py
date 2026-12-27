#!/usr/bin/env python3
"""Proof-only native Mac Store package status validation; pinned verifier retained."""
import importlib.util
from pathlib import Path
import re
import sys

P = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("pinned_mac_release", P / "mac-app-store-release.py")
original = importlib.util.module_from_spec(spec)
spec.loader.exec_module(original)
INSTALLER_PREFIXES = original.INSTALLER_PREFIXES

def package_signature(raw, expected_name, expected_sha256):
    # Native pkgutil must first exit successfully in the calling shell.
    # Permit only the specific positive Store classification, never blanket
    # 'developer' text. Retain all original name/type/digest requirements.
    status = re.findall(r"(?m)^[ \t]*Status:[ \t]*([^\r\n]+?)[ \t]*$", raw)
    original.require(len(status) == 1, "Missing or ambiguous native signature status")
    if status[0] == "signed by a certificate trusted by macOS":
        return original.package_signature(raw, expected_name, expected_sha256)
    original.require(status[0] == "signed by a developer certificate issued by Apple (Development)",
                     "Native Mac Store signature not positively classified")
    original.require(re.fullmatch(r"[0-9A-Fa-f]{64}", expected_sha256),
                     "Unexpected installer cert fingerprint")
    original.require(expected_name.startswith(INSTALLER_PREFIXES),
                     "Missing exact Mac Installer Distribution type")
    first = re.search(r"(?ms)^\s*1\.\s+" + re.escape(expected_name) + r"\s*$"
                      r"(.*?)(?=^\s*[2-9]\.\s|\Z)", raw)
    original.require(first is not None, "Missing exact package leaf certificate")
    fingerprint = re.search(r"(?m)^\s*SHA256 Fingerprint:\s*([0-9A-Fa-f :]*(?:\n[ \t]+[0-9A-Fa-f :]+)*)", first[1])
    original.require(fingerprint is not None and
                     re.sub(r"[^0-9A-Fa-f]", "", fingerprint[1]).lower() == expected_sha256.lower(),
                     "Package leaf fingerprint differs from imported installer identity")

def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "package-signature":
        if len(sys.argv) != 5:
            sys.exit("Mac proof package signature argument count differs")
        try:
            package_signature(Path(sys.argv[2]).read_text(), sys.argv[3], sys.argv[4])
        except (ValueError, OSError, TypeError):
            sys.exit("Mac proof native package signature rejected; private diagnostic input withheld")
        return
    # All other actions are the exact pinned product verifier, not reimplemented.
    original.main()

if __name__ == "__main__":
    main()
