#!/usr/bin/env python3
"""The Store lane needs independent reviewed admission, not a direct-download gate.

This source-only hold is intentionally not configurable by repository variables.
A separate reviewed change must record native Apple parity, actual production
identity and store-specific signing, packaging, privacy, migration and account
acceptance before Store credentials can be admitted on this route.
"""
import argparse

parser = argparse.ArgumentParser(description=__doc__)
parser.parse_args()
parser.exit(1, "Mac App Store signing held pending independent reviewed Store admission. No credentials admitted.\n")
