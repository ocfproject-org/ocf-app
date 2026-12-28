#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import re
import sys

EXTRA = {
    "ocf_labs_visual_enable", "ocf_labs_visual_read",
    "ocf_labs_analysis_enable", "ocf_labs_analysis_latest", "ocf_labs_analysis_spectrum",
}
TEST_ONLY = {"ocf_test_resume_output", "ocf_temporary_duck"}
def exports(path):
    with open(path, encoding="utf-8-sig") as file:
        return set(re.findall(r"^\s+\d+\s+[0-9A-Fa-f]+\s+[0-9A-Fa-f]+\s+(ocf_[A-Za-z0-9_]+)\b", file.read(), re.M))
if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("ordinary")
    parser.add_argument("candidate")
    parser.add_argument("--mode", choices=("paced", "package"), default="paced")
    args = parser.parse_args()
    ordinary, proof = map(exports, (args.ordinary, args.candidate))
    expected = ordinary | EXTRA | (TEST_ONLY if args.mode == "paced" else set())
    if not ordinary or ordinary & (EXTRA | TEST_ONLY) or proof != expected:
        raise SystemExit("Ordinary native exports or exact candidate-only mixer/analysis delta differ")
    print("Exact ordinary exports retained + five optional visual/analysis exports;"
          + (" two explicit paced test exports." if args.mode == "paced" else " no paced/test exports."))
