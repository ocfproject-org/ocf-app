#!/usr/bin/env python3
"""Inspect pinned Xcode public help. Not an admission or distribution test."""
import argparse
import pathlib
import re


def inspect(xcode, altool, altool_status):
    # Match the exact option declaration, not prose quoting an option elsewhere.
    options = re.findall(r"(?mi)^\s*testFlightInternalTestingOnly\s*:\s*Bool(?:ean)?\b[^\n]*(?:\n(?:(?!\s*\w+\s*:)[^\n]+))*", xcode)
    if not options:
        # A toolchain may omit the option; record capability absence explicitly.
        print("XCODE_INTERNAL_ONLY_OPTION_NOT_ADVERTISED")
    else:
        print("XCODE_INTERNAL_ONLY_OPTION_ADVERTISED_NOT_UPLOAD_PROOF")
        for option in options:
            print(option.strip()[:1500])
    # No guessing an altool flag; only report literal help lines for review.
    evidence = [line.strip() for line in altool.splitlines()
                if re.search(r"internal[- ](?:only|testing)|testflight.*internal", line, re.I)]
    print(f"ALTOOL_HELP_EXIT={altool_status}")
    if evidence:
        print("ALTOOL_INTERNAL_ONLY_TEXT_REQUIRES_REVIEW")
        for line in evidence:
            print(line[:500])
    else:
        print("ALTOOL_INTERNAL_ONLY_OPTION_NOT_ADVERTISED")
    print("INTERNAL_ONLY_HELP_INSPECTED_NO_SIGNING_OR_UPLOAD")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("xcode_help", type=pathlib.Path)
    parser.add_argument("altool_help", type=pathlib.Path)
    parser.add_argument("altool_status", type=int)
    args = parser.parse_args()
    xcode = args.xcode_help.read_text(errors="replace")
    altool = args.altool_help.read_text(errors="replace")
    if not xcode.strip() or not altool.strip():
        parser.error("Both public help captures are required")
    inspect(xcode, altool, args.altool_status)


if __name__ == "__main__":
    main()
