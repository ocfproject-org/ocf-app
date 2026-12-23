#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bind one verified Apple locale payload to the compiled Swift runner.

Only runs against a disposable source archive. No signing, provisioning, plist
identity changes or publication. The app's native bundle metadata is checked
again at startup, independently of the Dart release marker.
"""
import argparse
import importlib.util
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("register", HERE / "register-regular-locale-payload.py")
registration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(registration)
gate = registration.gate

SOURCES = {
    "apple-ios-preview": "ios/Runner/AppDelegate.swift",
    "apple-macos-preview": "macos/Runner/MainFlutterWindow.swift",
}
SENTINEL = "private let regularLocaleBuild: (revision: String, version: String, build: String, digest: String)? = nil"


def prepare(root, payload, pins=None):
    pins = gate.load_pins() if pins is None else pins
    gate.require(root.is_dir() and not root.is_symlink() and not (root / ".git").exists(),
                 "Use a disposable source archive, never a checkout")
    raw = gate.read_regular(payload, gate.RECEIPT, gate.MAX_RECEIPT)
    actual = gate.decode(raw)
    channel = actual["channel"]
    gate.require(channel in SOURCES, "Expected an Apple locale payload")
    expected = gate.receipt(pins, channel, actual["app_revision"],
                            actual["version_name"], actual["version_code"])
    gate.require(raw == gate.encode(expected), "Noncanonical or incomplete receipt")
    source_path = SOURCES[channel]
    source = gate.read_regular(root, source_path).decode()
    gate.require(source.count(SENTINEL) == 1, "Missing or repeated native marker anchor")
    marker = SENTINEL.removesuffix("nil") + (
        f'(revision: "{expected["app_revision"]}", '
        f'version: "{expected["version_name"]}", '
        f'build: "{expected["version_code"]}", digest: "{gate.sha(raw)}")'
    )
    registration.register(root, payload, pins)
    (root / source_path).write_bytes(source.replace(SENTINEL, marker).encode())
    return expected


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("payload", type=Path)
    args = parser.parse_args()
    prepare(args.source, args.payload)
    print("Verified Apple locale payload and Swift build binding; no signer or release action.")
