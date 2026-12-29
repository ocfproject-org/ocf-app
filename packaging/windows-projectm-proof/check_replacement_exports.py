#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Same ProjectM ABI plus one deliberate witness export, not a shipping binary."""
import re
import sys

def exports(path):
    with open(path, encoding="utf-8-sig") as handle:
        return set(re.findall(r"^\s+\d+\s+[0-9A-Fa-f]+\s+[0-9A-Fa-f]+\s+(\S+)", handle.read(), re.M))

def verify(original, modified):
    old, new = exports(original), exports(modified)
    marker = "ocf_projectm_relink_witness"
    if (marker in old or new != old | {marker} or
            not {"projectm_create", "projectm_destroy", "projectm_get_version_components"} <= old):
        raise ValueError("Compatible replacement failed exact ABI comparison")
    return len(old)

if __name__ == "__main__":
    print("Compatible replacement retains", verify(*sys.argv[1:]), "original exports plus one witness marker.")
