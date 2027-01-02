#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify the actual signed, disposable macOS Flutter debug app privileges."""

import argparse
import plistlib
from pathlib import Path
from xml.parsers.expat import ExpatError

# Exactly the existing Release privileges plus the Flutter Debug/Profile
# driver necessities. Xcode may additionally inject get-task-allow in Debug.
EXPECTED = {
    "com.apple.security.app-sandbox": True,
    "com.apple.security.network.client": True,
    "com.apple.security.network.server": True,
    "com.apple.security.cs.allow-jit": True,
    "com.apple.security.files.user-selected.read-write": True,
    "com.apple.security.device.microphone": True,
    "com.apple.security.device.audio-input": True,
}
OPTIONAL_DEBUG = "com.apple.security.get-task-allow"


def valid_entitlements(raw: bytes) -> bool:
    try:
        actual = plistlib.loads(raw)
    except (ValueError, TypeError, plistlib.InvalidFileException, OverflowError, ExpatError):
        return False
    if not isinstance(actual, dict):
        return False
    allowed = set(EXPECTED)
    if OPTIONAL_DEBUG in actual:
        allowed.add(OPTIONAL_DEBUG)
    return set(actual) == allowed and all(value is True for value in actual.values())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("entitlements", type=Path)
    args = parser.parse_args()
    try:
        accepted = valid_entitlements(args.entitlements.read_bytes())
    except OSError:
        accepted = False
    if not accepted:
        raise SystemExit("GUIDED_MACOS_HOST_ENTITLEMENTS_INVALID")
    print("GUIDED_MACOS_HOST_ENTITLEMENTS_PASS")


if __name__ == "__main__":
    main()
