#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Validate real host receipts; no provider dispatch or release action."""
import json
import sys
from pathlib import Path

def expected(phase):
    if phase == "first":
        return {"stage":"first", "nativeUI":True, "consent":True, "sources":5,
                "presetsRendered":552, "catalogScope":"exhaustive",
                "catalogOrdinals":list(range(552)), "allPresetsRendered":True,
                "presetsAvailable":552, "texturesAvailable":67,
                "preservedPlayback":True, "removeRedownload":True}
    if phase == "cold":
        return {"stage":"cold", "presets":552, "textures":67,
                "downloadStarts":0, "settingsPreserved":True}
    if phase == "corrupt":
        return {"stage":"corrupt", "rejected":True, "downloadStarts":0,
                "consentRetained":True}
    raise ValueError("invalid phase")

def verify(phase, data):
    if data != expected(phase):
        raise ValueError(f"Incomplete {phase} actual host receipt")
    return data

if __name__ == "__main__":
    assert len(sys.argv) == 3
    phase, path = sys.argv[1:]
    print(json.dumps(verify(phase, json.loads(Path(path).read_text())), sort_keys=True))
