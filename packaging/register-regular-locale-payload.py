#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Register one fully verified payload in a disposable ordinary app archive."""
import argparse
import importlib.util
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("regular_payload", HERE / "regular-locale-payload.py")
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)


def register(root, payload, pins=None, *, identity=None):
    pins = gate.load_pins() if pins is None else pins
    gate.require(root.is_dir() and not root.is_symlink() and not (root / ".git").exists(),
                 "Use a disposable source archive, never a checkout")
    raw = gate.read_regular(payload, gate.RECEIPT, gate.MAX_RECEIPT)
    actual = gate.decode(raw)
    if identity is None:
        identity = (actual["channel"], actual["app_revision"],
                    actual["version_name"], actual["version_code"])
    expected = gate.receipt(pins, *identity)
    gate.require(raw == gate.encode(expected), "Noncanonical or incomplete receipt")
    gate.verified_bytes(root, expected["english"])
    assets = gate.verified_bytes(payload, expected["localized"])
    assets[gate.RECEIPT] = raw
    pubspec = root / "pubspec.yaml"
    source = gate.read_regular(root, "pubspec.yaml").decode()
    declared = re.findall(r"(?m)^    - (assets/[^\r\n]+)$", source)
    gate.require(not any(gate.LOCALE_MEMBER.fullmatch(path) for path in declared),
                 "Ordinary pubspec already declares a locale pack")
    anchor = "    - assets/personal/en-US.json\n"
    gate.require(source.count(anchor) == 1, "Missing or ambiguous asset anchor")
    for path, contents in assets.items():
        target = root / path
        cursor = root
        for part in path.split("/"):
            cursor = cursor / part
            gate.require(not cursor.is_symlink(), "Refusing symlinked target: " + path)
        if target.exists():
            gate.require(gate.read_regular(root, path, gate.MAX_ASSET) == contents,
                         "Existing tracked input differs from payload: " + path)
    for path, contents in assets.items():
        target = root / path
        if not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("xb") as handle:
                handle.write(contents)
    pubspec.write_bytes(source.replace(anchor, anchor + "".join(
        "    - " + path + "\n" for path in sorted(assets))).encode())
    return expected


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("payload", type=Path)
    parser.add_argument("--channel", choices=gate.PACKAGES, required=True)
    parser.add_argument("--app-revision", required=True)
    parser.add_argument("--version-name", required=True)
    parser.add_argument("--version-code", required=True, type=int)
    args = parser.parse_args()
    identity = (args.channel, args.app_revision, args.version_name, args.version_code)
    expected = register(args.source, args.payload, identity=identity)
    # Only the digest is consumed by build entrypoints; never accept a
    # caller-supplied digest in place of the checked canonical bytes.
    print(gate.sha(gate.encode(expected)))
