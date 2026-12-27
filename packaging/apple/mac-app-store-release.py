#!/usr/bin/env python3
"""Fail-closed verification helpers for native Mac App Store preparation.

Inputs and raw platform logs are private runner files. Print only short receipts.
The actual Apple certificate chain, Xcode export and upload must be verified on
the held credentialed lane; these validators are not substitutes for that proof.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import os
from pathlib import Path
import plistlib
import re
import xml.etree.ElementTree as ET

from release import config, read_plist, require

UUID = r"[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}"
NARROW_ENTITLEMENTS = {
    "com.apple.security.app-sandbox",
    "com.apple.security.network.client",
    "com.apple.security.files.user-selected.read-only",
    "com.apple.security.files.user-selected.read-write",
    "com.apple.security.device.microphone",
    "com.apple.security.device.audio-input",
}
SIGNING_ENTITLEMENTS = {
    "com.apple.application-identifier",
    "com.apple.developer.team-identifier",
    "keychain-access-groups",
    "beta-reports-active",
    "get-task-allow",
    "com.apple.security.get-task-allow",
}
INSTALLER_PREFIXES = ("3rd Party Mac Developer Installer: ", "Mac Installer Distribution: ")


def profile_uuid(profile, bundle, team, now):
    uid = profile.get("UUID", "")
    require(isinstance(uid, str) and re.fullmatch(UUID, uid), "Invalid Mac profile UUID")
    require(profile.get("Platform") == ["OSX"], "Mac App Store Connect profile must target native macOS")
    require(profile.get("ApplicationIdentifierPrefix") == [team] and profile.get("TeamIdentifier") == [team],
            "Unexpected Mac profile team or App ID prefix")
    creation, expiry = profile.get("CreationDate"), profile.get("ExpirationDate")
    require(isinstance(creation, dt.datetime) and isinstance(expiry, dt.datetime) and creation <= now < expiry,
            "Mac profile is outside its validity period")
    require("ProvisionedDevices" not in profile and not profile.get("ProvisionsAllDevices"),
            "Expected App Store distribution, not development, ad hoc or Developer ID")
    ent = profile.get("Entitlements", {})
    require(ent.get("com.apple.application-identifier") == f"{team}.{bundle}" and
            ent.get("com.apple.developer.team-identifier") == team,
            "Mac profile App ID or team differs from reviewed identity")
    require("application-identifier" not in ent, "Unexpected iOS or Catalyst identifier")
    require(ent.get("get-task-allow", False) is False and
            ent.get("com.apple.security.get-task-allow", False) is False, "Profile permits debugging")
    certs = profile.get("DeveloperCertificates", [])
    require(isinstance(certs, list) and len(certs) == 1 and isinstance(certs[0], bytes) and bool(certs[0]),
            "Mac profile must reference exactly one distribution certificate")
    return uid


def identities(text, team):
    rows = re.findall(r'^\s*\d+\) ([A-F0-9]{40}) "([^"\n]+)"\s*$', text, re.M)
    require(len(rows) == 2 and re.search(r"^\s*2 valid identities found\s*$", text, re.M),
            "Expected exactly two valid signing identities in private keychain")
    app = [row for row in rows if row[1].startswith("Apple Distribution: ") and row[1].endswith(f"({team})")]
    pkg = [row for row in rows if row[1].startswith(INSTALLER_PREFIXES) and row[1].endswith(f"({team})")]
    require(len(app) == len(pkg) == 1 and app[0][0] != pkg[0][0],
            "Require separate Apple Distribution and Mac Installer Distribution identities for the reviewed team")
    return app[0][0], pkg[0][1]


def prepare_project(root, team, app_sha, uid):
    require(not (root / ".git").exists() and re.fullmatch(r"[A-Z0-9]{10}", team) and
            re.fullmatch(r"[A-F0-9]{40}", app_sha) and re.fullmatch(UUID, uid),
            "Expected disposable reviewed archive and verified identity")
    path = root / "macos/Runner.xcodeproj/project.pbxproj"
    source = path.read_text()
    match = re.search(r"(\t\t33CC10FD2044A3C60003C045 /\* Release \*/ = \{.*?\n\t\t\};)", source, re.S)
    require(match is not None, "Runner Release anchor changed")
    old = match[1]
    empty_profile = '\t\t\t\tPROVISIONING_PROFILE_SPECIFIER = "";'
    require(old.count("CODE_SIGN_STYLE = Automatic;") == 1 and
            "CODE_SIGN_ENTITLEMENTS = Runner/Release.entitlements;" in old and
            old.count(empty_profile) == 1 and
            not re.search(r"(?m)^\t{4}(?:CODE_SIGN_IDENTITY|DEVELOPMENT_TEAM)", old),
            "Unexpected Runner Release signing settings")
    new = old.replace("CODE_SIGN_STYLE = Automatic;", f'CODE_SIGN_STYLE = Manual;\n\t\t\t\tCODE_SIGN_IDENTITY = {app_sha};'
                      f'\n\t\t\t\tDEVELOPMENT_TEAM = {team};')
    new = new.replace(empty_profile, f'\t\t\t\tPROVISIONING_PROFILE_SPECIFIER = "{uid}";')
    path.write_text(source.replace(old, new))


def validate_entitlements(actual, expected, profile, bundle, team):
    require(isinstance(expected, dict) and set(expected) <= NARROW_ENTITLEMENTS and
            all(v is True for v in expected.values()) and expected.get("com.apple.security.app-sandbox") is True,
            "Unexpected source-reviewed Mac sandbox grants")
    require(not ({"com.apple.security.files.user-selected.read-only",
                  "com.apple.security.files.user-selected.read-write"} <= set(expected)),
            "Selected-file grants must be mutually exclusive")
    require(set(actual) <= NARROW_ENTITLEMENTS | SIGNING_ENTITLEMENTS and
            {k: v for k, v in actual.items() if k in NARROW_ENTITLEMENTS} == expected,
            "Signed sandbox permissions differ from reviewed source")
    app_id = f"{team}.{bundle}"
    require(actual.get("com.apple.application-identifier") == app_id and
            actual.get("com.apple.developer.team-identifier") == team,
            "Signed Mac App ID or team differs")
    require(actual.get("get-task-allow", False) is False and
            actual.get("com.apple.security.get-task-allow", False) is False, "Signed app permits debugging")
    authorized = profile["Entitlements"]
    beta = actual.get("beta-reports-active", False)
    require(beta is False or (beta is True and authorized.get("beta-reports-active") is True),
            "Unexpected beta reporting entitlement")
    groups = actual.get("keychain-access-groups", [])
    require(isinstance(groups, list) and all(isinstance(g, str) for g in groups) and
            set(groups) <= {app_id}, "Unexpected shared keychain group")
    # Unrestricted sandbox entitlements are source-reviewed, not required in a profile.
    if groups:
        allowed = authorized.get("keychain-access-groups", [])
        require(isinstance(allowed, list) and (app_id in allowed or f"{team}.*" in allowed),
                "Keychain groups are not authorized by Mac profile")


def inspect(root, entitlement_file, fields, now):
    bundle, team, version, build = fields
    profile = read_plist(root / "expected-profile.plist")
    embedded = read_plist(root / "embedded-profile.plist")
    require(profile_uuid(profile, bundle, team, now) == profile_uuid(embedded, bundle, team, now) and
            profile == embedded, "Embedded Mac profile differs from approved profile")
    require((root / "signing-leaf0").read_bytes() == profile["DeveloperCertificates"][0],
            "App leaf certificate differs from Mac distribution profile")
    info = read_plist(root / "info.plist")
    require((info.get("CFBundleIdentifier"), info.get("CFBundlePackageType"),
             info.get("CFBundleShortVersionString"), info.get("CFBundleVersion"),
             info.get("CFBundleSupportedPlatforms")) == (bundle, "APPL", version, build, ["MacOSX"]),
            "Mac production identity, version, platform or build differs")
    require(info.get("CFBundleExecutable") == "OCF" and str(info.get("LSMinimumSystemVersion", "")).startswith("12.")
            and re.fullmatch(r"macosx(?:2[6-9]|[3-9][0-9])\.[0-9]+(?:\.[0-9]+)?", info.get("DTSDKName", "")),
            "Unexpected native executable, deployment target or SDK")
    raw = (root / "signature.log").read_text()
    require(f"TeamIdentifier={team}" in raw.splitlines() and
            any(line.startswith("Authority=Apple Distribution: ") and line.endswith(f"({team})")
                for line in raw.splitlines()), "Expected Apple Distribution team, not Developer ID or ad hoc")
    validate_entitlements(read_plist(root / "entitlements.plist"), read_plist(entitlement_file), profile, bundle, team)


def package_signature(raw, expected_name, expected_sha256):
    require(re.fullmatch(r"[0-9A-Fa-f]{64}", expected_sha256), "Unexpected installer cert fingerprint")
    # Native pkgutil has a distinct positive classification for an Apple
    # developer certificate used for Mac App Store submission. The caller
    # must also have obtained exit 0 from pkgutil --check-signature. Never
    # accept generic developer text, multiple status lines or failures.
    status = re.findall(r"(?m)^[ \t]*Status:[ \t]*([^\r\n]+?)[ \t]*$", raw)
    require(len(status) == 1 and status[0] in {
                "signed by a certificate trusted by macOS",
                "signed by a developer certificate issued by Apple (Development)",
            } and
            re.search(r"(?m)^\s*1\.\s+" + re.escape(expected_name) + r"\s*$", raw) and
            expected_name.startswith(INSTALLER_PREFIXES), "Missing trusted Mac Installer Distribution signature")
    first = re.search(r"(?ms)^\s*1\.\s+" + re.escape(expected_name) + r"\s*$"
                      r"(.*?)(?=^\s*[2-9]\.\s|\Z)", raw)
    require(first is not None, "Missing package leaf certificate")
    fingerprint = re.search(r"(?m)^\s*SHA256 Fingerprint:\s*([0-9A-Fa-f :]*(?:\n[ \t]+[0-9A-Fa-f :]+)*)",
                            first[1])
    require(fingerprint is not None and
            re.sub(r"[^0-9A-Fa-f]", "", fingerprint[1]).lower() == expected_sha256.lower(),
            "Package leaf fingerprint differs from imported installer identity")


def tree_manifest(root):
    require(root.is_dir() and not root.is_symlink(), "Expected regular app bundle")
    result = {}
    for item in root.rglob("*"):
        name = item.relative_to(root).as_posix()
        if item.is_symlink():
            result[name] = ("link", os.readlink(item))
        elif item.is_file():
            with item.open("rb") as stream:
                digest = hashlib.sha256()
                for block in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(block)
                result[name] = ("file", item.stat().st_mode & 0o777, digest.hexdigest())
        elif item.is_dir():
            result[name] = ("dir",)
        else:
            raise ValueError("Unexpected app bundle entry type")
    require(bool(result), "Empty app bundle")
    return result


def check_package_tree(app, expanded):
    payloads = [p for p in expanded.rglob("Payload") if p.is_dir() and not p.is_symlink()]
    require(len(payloads) == 1, "Expected exactly one component payload")
    payload = payloads[0]
    candidates = list(payload.iterdir())
    require(len(candidates) == 1 and candidates[0].name == "OCF.app" and
            candidates[0].is_dir() and not candidates[0].is_symlink(), "Require only OCF.app in component payload")
    package_info = payload.parent / "PackageInfo"
    require(package_info.is_file() and not package_info.is_symlink(), "Missing package install metadata")
    metadata = ET.parse(package_info).getroot()
    require(metadata.tag == "pkg-info" and metadata.get("install-location") == "/Applications" and
            metadata.find("scripts") is None and not (payload.parent / "Scripts").exists(),
            "Alternate installation location or installer scripts not permitted")
    require(tree_manifest(app) == tree_manifest(candidates[0]), "Packaged app differs from verified signed app")
    return candidates[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("profile", "identities", "project", "inspect", "package-signature", "package-tree"))
    parser.add_argument("args", nargs="+")
    ns = parser.parse_args()
    try:
        if ns.action == "profile":
            bundle, team, _, _ = config(os.environ)
            print(profile_uuid(read_plist(Path(ns.args[0])), bundle, team, dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)))
        elif ns.action == "identities":
            app_sha, pkg_name = identities(Path(ns.args[0]).read_text(), ns.args[1])
            # Private runner file only; never echo identity names into Actions logs.
            print(app_sha)
            print(pkg_name)
        elif ns.action == "project":
            prepare_project(Path(ns.args[0]), *ns.args[1:])
        elif ns.action == "inspect":
            inspect(Path(ns.args[0]), Path(ns.args[1]), config(os.environ), dt.datetime.now(dt.timezone.utc).replace(tzinfo=None))
        elif ns.action == "package-signature":
            package_signature(Path(ns.args[0]).read_text(), ns.args[1], ns.args[2])
        else:
            print(check_package_tree(Path(ns.args[0]), Path(ns.args[1])))
    except (ValueError, OSError, KeyError, TypeError, AttributeError, IndexError, plistlib.InvalidFileException, ET.ParseError):
        # Never print untrusted certificate/package/secret content or paths.
        parser.exit(1, f"Mac App Store verification failed during {ns.action}. Private diagnostic input withheld.\n")


if __name__ == "__main__":
    main()
