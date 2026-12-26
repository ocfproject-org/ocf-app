#!/usr/bin/env python3
"""Only the explicitly authorized, reviewed Alpha.285 owner-only iOS QA candidate."""
import os
import re
import subprocess
import sys

SOURCE = "7a03636a35942230899973713f9f9b57202d04ad"
BUILD = "285"
VERSION = "0.1.0"
TEAM = "B4N594FPL6"
BUNDLE = "org.ocfproject.ocf"


def validate(env):
    expected = {"GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": "ocfproject-org/ocf-app",
                "GITHUB_EVENT_NAME": "workflow_dispatch", "GITHUB_REF": "refs/heads/main",
                "GITHUB_REF_PROTECTED": "true", "OCF_INTERNAL_QA_ENABLED": "true",
                "OCF_INTERNAL_QA_SCOPE": "owner-only-ios", "OCF_REVIEWED_SHA": SOURCE,
                "OCF_APPLE_VERSION": VERSION, "OCF_APPLE_BUILD_NUMBER": BUILD}
    if any(env.get(key) != value for key, value in expected.items()):
        raise ValueError("Not the separately authorized owner-only Alpha.285 iOS candidate")
    control = env.get("OCF_APPROVED_WORKFLOW_SHA", "")
    if not re.fullmatch(r"[0-9a-f]{40}", control) or env.get("GITHUB_SHA") != control:
        raise ValueError("Exact protected main workflow source approval required")
    if env.get("OCF_APPLE_BUNDLE_ID", BUNDLE) != BUNDLE or env.get("OCF_APPLE_TEAM_ID", TEAM) != TEAM:
        raise ValueError("Production identity changed")
    return control


def check_git(control):
    def git(*args):
        return subprocess.check_output(["git", "--no-replace-objects", *args], text=True).strip()
    if git("rev-parse", "HEAD") != control:
        raise ValueError("Protected workflow checkout changed")
    subprocess.run(["git", "--no-replace-objects", "merge-base", "--is-ancestor", SOURCE, control], check=True)
    # Reuse the exact original profile and signature verifier, not a newer variant.
    for path in ("packaging/apple/release.py",):
        if git("rev-parse", f"{SOURCE}:{path}") != git("rev-parse", f"{control}:{path}"):
            raise ValueError("Original production signature verifier changed")


if __name__ == "__main__":
    try:
        check_git(validate(os.environ))
        print("OWNER_ONLY_IOS_ALPHA285_ADMISSION_MATCHED")
    except (ValueError, subprocess.CalledProcessError):
        sys.exit("Internal QA admission failed; no credentials permitted")
