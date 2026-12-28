#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import json
import sys

EXPECTED = {
    "first": {"stage": "first", "nativeUI": True, "consent": True, "sources": 5,
              "presetsRendered": 552, "preservedPlayback": True, "removeRedownload": True,
              "pacedNullEndpoint": True, "fullscreenRestored": True},
    "cold": {"stage": "cold", "presets": 552, "textures": 67, "downloadStarts": 0,
             "settingsPreserved": True},
    "corrupt": {"stage": "corrupt", "rejected": True, "downloadStarts": 0, "consentRetained": True},
}
if __name__ == "__main__":
    phase, path = sys.argv[1:]
    with open(path, encoding="utf-8") as file:
        actual = json.load(file)
    if actual != EXPECTED[phase]:
        raise SystemExit("Exact Windows route receipt differs")
    print("Exact Windows", phase, "route receipt passed.")
