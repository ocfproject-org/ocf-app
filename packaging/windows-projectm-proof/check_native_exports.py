#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import re
import sys

EXTRA = {
    "ocf_labs_visual_enable", "ocf_labs_visual_read",
    "ocf_labs_analysis_enable", "ocf_labs_analysis_latest", "ocf_labs_analysis_spectrum",
    "ocf_test_resume_output", "ocf_temporary_duck",
}
def exports(path):
    with open(path, encoding="utf-8-sig") as file:
        return set(re.findall(r"^\s+\d+\s+[0-9A-Fa-f]+\s+[0-9A-Fa-f]+\s+(ocf_[A-Za-z0-9_]+)\b", file.read(), re.M))
if __name__ == "__main__":
    ordinary, proof = map(exports, sys.argv[1:])
    if not ordinary or ordinary & EXTRA or proof != ordinary | EXTRA:
        raise SystemExit("Ordinary native exports or exact candidate-only mixer/analysis delta differ")
    print("Exact previous ordinary exports retained + five optional visual/analysis and two explicit paced test exports.")
