#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Boolean facts about the actual failed macOS test app; never emit identities."""
import argparse
import json
import os
import plistlib
import subprocess
from pathlib import Path
from xml.parsers.expat import ExpatError


def entitlement_facts(raw):
    """Inspect only presence, not claim authorization or reveal identifiers."""
    try:
        entitlements = plistlib.loads(raw)
    except (plistlib.InvalidFileException, ValueError, TypeError, ExpatError):
        return {"entitlements_readable": False, "has_application_identifier": False,
                "has_keychain_access_groups": False}
    if not isinstance(entitlements, dict):
        return {"entitlements_readable": False, "has_application_identifier": False,
                "has_keychain_access_groups": False}
    app_id = entitlements.get("com.apple.application-identifier")
    groups = entitlements.get("keychain-access-groups")
    return {"entitlements_readable": True,
            "has_application_identifier": isinstance(app_id, str) and bool(app_id),
            "has_keychain_access_groups": isinstance(groups, list) and
            any(isinstance(group, str) and bool(group) for group in groups)}


def collect(app):
    facts = {"schema": 1, "actual_app_present": False,
             "signature_metadata_readable": False, "ad_hoc_signature": False,
             "has_embedded_profile": False, "console_user_matches_process": False,
             "gui_user_context_present": False, **entitlement_facts(b"")}
    # The caller supplies this exact Flutter build path in a disposable archive.
    # Do not search other installed applications, Keychains, or profile stores.
    if app.is_dir() and not app.is_symlink() and (app / "Contents/Info.plist").is_file():
        facts["actual_app_present"] = True
        signature = subprocess.run(["/usr/bin/codesign", "-dv", "--verbose=2", str(app)],
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
        facts["signature_metadata_readable"] = signature.returncode == 0
        facts["ad_hoc_signature"] = signature.returncode == 0 and (
            b"Signature=adhoc" in signature.stderr.splitlines() or
            b"Signature=adhoc" in signature.stdout.splitlines())
        result = subprocess.run(["/usr/bin/codesign", "-d", "--entitlements", ":-", str(app)],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
        if result.returncode == 0:
            facts.update(entitlement_facts(result.stdout))
        profile = app / "Contents/embedded.provisionprofile"
        facts["has_embedded_profile"] = profile.is_file() and not profile.is_symlink()
    uid = os.getuid()
    try:
        facts["console_user_matches_process"] = uid != 0 and os.stat("/dev/console").st_uid == uid
    except OSError:
        pass
    facts["gui_user_context_present"] = uid != 0 and subprocess.run(
        ["/bin/launchctl", "print", f"gui/{uid}"], stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL, check=False).returncode == 0
    return facts


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    # Raw codesign/launchctl output never leaves process memory or the private
    # runner context; the failure artifact is strictly a fixed boolean schema.
    args.output.write_text(json.dumps(collect(args.app), sort_keys=True) + "\n")
