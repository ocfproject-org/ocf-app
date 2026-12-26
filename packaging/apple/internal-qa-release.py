#!/usr/bin/env python3
"""Reuse the original exact profile/signature checks; add non-promotable export guards."""
import os
from pathlib import Path
import plistlib
import sys
import release


def internal_options(options):
    if (options.get("method") != "app-store-connect" or options.get("destination") != "export"
            or options.get("signingStyle") != "manual" or options.get("manageAppVersionAndBuildNumber") is not False):
        raise ValueError("Unexpected production export options")
    result = dict(options)
    result["testFlightInternalTestingOnly"] = True
    return result


def check_internal_info(info):
    if info.get("TFInternalTestingOnly") is not True:
        raise ValueError("Xcode output lacks genuine signed internal-only marker; no upload")
    if info.get("CFBundleDisplayName") != "OCF" or info.get("CFBundleName") != "OCF":
        raise ValueError("Production app identity marker unavailable")
    if info.get("DTXcodeBuild") != "17F42":
        raise ValueError("Unexpected Xcode build recorded in signed app")


def main():
    operation = sys.argv[1]
    root = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    if operation == "inspect":
        check_internal_info(release.read_plist(root / "info.plist"))
    release.main()
    if operation == "prepare":
        path = root / "ExportOptions.plist"
        release.write_plist(path, internal_options(release.read_plist(path)))
    if operation == "profile":
        obj = release.read_plist(root / "expected-profile.plist")
        if obj.get("ApplicationIdentifierPrefix") != [os.environ["OCF_APPLE_TEAM_ID"]]:
            raise ValueError("Unexpected production App ID prefix")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, plistlib.InvalidFileException):
        sys.exit("Internal-only export or original signature/profile validation failed")
