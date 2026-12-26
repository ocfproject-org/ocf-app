#!/usr/bin/env python3
"""Explicit reviewed production hold: never confuse source staging with Apple readiness.

This file deliberately requires a new reviewed PR with actual native acceptance
evidence before production signing is possible. Repository variables cannot
override it. See docs/milestones/APPLE_PRODUCTION_PREPARATION.md.
"""
import argparse

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("platform", choices=("ios", "macos"))
args = parser.parse_args()
parser.exit(1, f"{args.platform} production is held pending actual import/playback/recording, four-language native identity and privacy review. No signing credentials are needed yet.\n")
