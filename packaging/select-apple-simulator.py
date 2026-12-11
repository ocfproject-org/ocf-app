#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Choose the latest available iOS 26+ standard iPhone 17 simulator."""
from __future__ import annotations

import json
import re
import sys
import uuid


def select(data: dict) -> str:
    candidates = []
    for runtime, devices in data["devices"].items():
        match = re.fullmatch(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+)((?:-\d+)*)", runtime)
        if not match or int(match[1]) < 26:
            continue
        version = tuple(int(item) for item in (match[1] + match[2]).split("-"))
        for device in devices:
            if device.get("isAvailable") and device.get("name") == "iPhone 17" and device.get("state") == "Shutdown":
                udid = str(uuid.UUID(device["udid"])).upper()
                candidates.append((version, udid))
    if not candidates:
        raise ValueError("No available shutdown iPhone 17 with iOS 26+")
    return max(candidates)[1]


if __name__ == "__main__":
    try:
        print(select(json.load(sys.stdin)))
    except (ValueError, KeyError, TypeError) as exc:
        sys.exit(str(exc))
