#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Pair two independently post-sign-verified Android Preview APK receipts."""

import argparse
import hashlib
import json
from pathlib import Path
import re

PACKAGE = "org.ocfproject.ocf.preview"
SIGNER = "768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c"
ABIS = {"arm64": "arm64-v8a", "x64": "x86_64"}
MAX_APK_BYTES = 512 * 1024 * 1024
MAX_RECEIPT_BYTES = 8192


def unique_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate receipt key: {key}")
        result[key] = value
    return result


def read_entry(receipt, apk, tag, architecture, build):
    with receipt.open("rb") as stream:
        data = stream.read(MAX_RECEIPT_BYTES + 1)
    if len(data) > MAX_RECEIPT_BYTES:
        raise ValueError("Per-ABI receipt is oversized")
    doc = json.loads(data, object_pairs_hook=unique_keys)
    if (
        not isinstance(doc, dict) or set(doc) != {"schema", "tag", "assets"}
        or type(doc["schema"]) is not int or doc["schema"] != 1 or doc["tag"] != tag
        or not isinstance(doc["assets"], list) or len(doc["assets"]) != 1
        or not isinstance(doc["assets"][0], dict)
    ):
        raise ValueError(f"{architecture}: expected a schema-1 receipt for exactly one APK of {tag}")
    entry = doc["assets"][0]
    expected_file = f"ocf-preview_{tag[1:]}_android_{architecture}.apk"
    if (
        set(entry) != {"file", "package", "abi", "build", "minimumSdk",
                       "signerSha256", "bytes", "sha256"}
        or apk.name != expected_file or entry["file"] != expected_file
        or entry["package"] != PACKAGE or entry["abi"] != ABIS[architecture]
        or type(entry["build"]) is not int or entry["build"] != build
        or type(entry["minimumSdk"]) is not int or not 1 <= entry["minimumSdk"] <= 1000
        or entry["signerSha256"] != SIGNER
        or type(entry["bytes"]) is not int or not 0 < entry["bytes"] <= MAX_APK_BYTES
        or not isinstance(entry["sha256"], str) or not re.fullmatch(r"[0-9a-f]{64}", entry["sha256"])
    ):
        raise ValueError(f"{architecture}: invalid APK identity or receipt fields")
    digest = hashlib.sha256()
    total = 0
    with apk.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            total += len(chunk)
            if total > entry["bytes"]:
                raise ValueError(f"{architecture}: APK exceeds receipt size")
            digest.update(chunk)
    if total != entry["bytes"] or digest.hexdigest() != entry["sha256"]:
        raise ValueError(f"{architecture}: APK bytes do not match receipt")
    return entry


def pair(tag, arm64_receipt, arm64_apk, x64_receipt, x64_apk):
    ordinal = re.fullmatch(r"v0\.1\.0-alpha\.([1-9][0-9]{0,7})", tag)
    if not ordinal:
        raise ValueError("Expected exact Android Preview tag v0.1.0-alpha.N")
    build = 2000 + int(ordinal[1])
    arm64 = read_entry(arm64_receipt, arm64_apk, tag, "arm64", build)
    x64 = read_entry(x64_receipt, x64_apk, tag, "x64", build)
    if arm64["sha256"] == x64["sha256"]:
        raise ValueError("Per-ABI APK payloads must be distinct")
    return {"schema": 1, "tag": tag, "assets": [arm64, x64]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    for name in ("arm64_receipt", "arm64_apk", "x64_receipt", "x64_apk"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    try:
        paired = pair(**vars(args))
    except (OSError, ValueError) as error:
        parser.exit(1, f"Pairing failed: {error}\n")
    print(json.dumps(paired, indent=2))


if __name__ == "__main__":
    main()
