#!/usr/bin/env python3
"""Verify one exact registered-device distribution profile and IPA."""
import argparse
import datetime as dt
import hashlib
import os
from pathlib import Path
import plistlib
import re
import sys
import release

def require(ok, message):
    if not ok:
        raise ValueError(message)

def sha(data):
    return hashlib.sha256(data).hexdigest()

def profile_for_legacy(profile, device_hash, cert_hash, bundle, team, now):
    # Reuse existing distribution-profile validator only on a scoped copy.
    require(isinstance(profile, dict) and not profile.get("ProvisionsAllDevices"), "Enterprise profile prohibited")
    require(profile.get("ApplicationIdentifierPrefix") == [team], "App ID prefix mismatch")
    devices = profile.get("ProvisionedDevices")
    require(isinstance(devices, list) and len(devices) == 1 and isinstance(devices[0], str), "Exactly one device required")
    device = devices[0]
    require(re.fullmatch(r"(?:[0-9A-Fa-f]{40}|[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16})", device)
            and sha(device.lower().encode("ascii")) == device_hash, "Wrong registered device")
    require(profile.get("Entitlements", {}).get("get-task-allow") is False
            and profile.get("Entitlements", {}).get("beta-reports-active", False) is False,
            "Development or TestFlight prohibited")
    copy = dict(profile)
    del copy["ProvisionedDevices"]
    uuid = release.profile_uuid(copy, bundle, team, now)
    require(sha(profile["DeveloperCertificates"][0]) == cert_hash, "Wrong distribution certificate")
    return uuid, copy

def export_options(bundle, team, uuid):
    return {"method": "release-testing", "destination": "export", "signingStyle": "manual",
            "teamID": team, "provisioningProfiles": {bundle: uuid}, "signingCertificate": "Apple Distribution",
            "manageAppVersionAndBuildNumber": False}

def validate_signed(info, profile, expected, entitlements, leaf, fields, now, device_hash, cert_hash):
    bundle, team, version, build = fields
    require(profile == expected, "Embedded registered-device profile differs")
    _, p = profile_for_legacy(profile, device_hash, cert_hash, bundle, team, now)
    _, e = profile_for_legacy(expected, device_hash, cert_hash, bundle, team, now)
    release.validate_signed(info, p, e, entitlements, leaf, fields, now)
    require(info.get("TFInternalTestingOnly", False) is False
            and info.get("CFBundleDisplayName") == info.get("CFBundleName") == "OCF"
            and info.get("DTXcodeBuild") == "17F42" and info.get("DTSDKName", "").startswith("iphoneos26.")
            and entitlements.get("beta-reports-active", False) is False, "IPA export contract differs")
    require(sha(leaf) == cert_hash, "Wrong certificate")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("operation", choices=["profile", "prepare", "inspect"])
    parser.add_argument("root", type=Path)
    a = parser.parse_args()
    root = a.root
    fields = release.config(os.environ)
    bundle, team, _, _ = fields
    require(fields == ("org.ocfproject.ocf", "B4N594FPL6", "0.1.0", "350"), "Wrong product")
    pins = (root / "profile-pins").read_text().splitlines()
    require(len(pins) == 3 and all(re.fullmatch(r"[0-9a-f]{64}", p) for p in pins), "Malformed pins")
    profile_sha, device_hash, cert_hash = pins
    now = dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)
    expected = release.read_plist(root / "expected-profile.plist")
    uuid, _ = profile_for_legacy(expected, device_hash, cert_hash, bundle, team, now)
    if a.operation == "profile":
        require(sha((root / "input.mobileprovision").read_bytes()) == profile_sha, "Profile CMS bytes differ")
        print(uuid)
    elif a.operation == "prepare":
        path = Path("ios/Runner.xcodeproj/project.pbxproj")
        path.write_text(release.prepare_project(path.read_text(), bundle, team, uuid))
        release.write_plist(root / "ExportOptions.plist", export_options(bundle, team, uuid))
    elif a.operation == "inspect":
        require(sha((root / "embedded.mobileprovision").read_bytes()) == profile_sha, "Embedded CMS bytes differ")
        validate_signed(release.read_plist(root / "info.plist"), release.read_plist(root / "embedded-profile.plist"),
                        expected, release.read_plist(root / "signed-entitlements.plist"),
                        (root / "signing-leaf0").read_bytes(), fields, now, device_hash, cert_hash)
        with (root / "verified.ipa").open("rb") as stream:
            print(hashlib.file_digest(stream, "sha256").hexdigest())

if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, AttributeError, plistlib.InvalidFileException):
        sys.exit("Private profile or signed IPA verification failed")
