#!/usr/bin/env python3
"""Strict local checks for the separately held Developer ID macOS lane."""
import argparse
import json
from pathlib import Path
import plistlib
import re

from release import require

def identity(text, team):
    matches = re.findall(r'^\s*\d+\) ([A-F0-9]{40}) "Developer ID Application: [^"\n]+ \(([A-Z0-9]{10})\)"\s*$', text, re.M)
    require(len(matches) == 1 and matches[0][1] == team and
            re.search(r'^\s*1 valid identities found\s*$', text, re.M), "Expected one valid Developer ID Application identity for the reviewed team")
    return matches[0][0]

def project(root, team, cert):
    require(not (root / ".git").exists() and re.fullmatch(r"[A-Z0-9]{10}", team)
            and re.fullmatch(r"[A-F0-9]{40}", cert), "Expected a disposable reviewed production archive and verified identity")
    path = root / "macos/Runner.xcodeproj/project.pbxproj"
    source = path.read_text()
    match = re.search(r"(\t\t33CC10FD2044A3C60003C045 /\* Release \*/ = \{.*?\n\t\t\};)", source, re.S)
    require(match is not None, "Runner Release anchor changed")
    old = match[1]
    require(old.count("CODE_SIGN_STYLE = Automatic;") == 1 and
            "CODE_SIGN_ENTITLEMENTS = Runner/Release.entitlements;" in old and
            "ENABLE_HARDENED_RUNTIME" not in old and "DEVELOPMENT_TEAM" not in old, "Unexpected Runner Release signing settings")
    new = old.replace("CODE_SIGN_STYLE = Automatic;", f"CODE_SIGN_STYLE = Manual;\n\t\t\t\tCODE_SIGN_IDENTITY = {cert};\n\t\t\t\tDEVELOPMENT_TEAM = {team};\n\t\t\t\tENABLE_HARDENED_RUNTIME = YES;\n\t\t\t\tOTHER_CODE_SIGN_FLAGS = --timestamp;")
    path.write_text(source.replace(old, new))
    (root / "DeveloperIDExport.plist").write_bytes(plistlib.dumps({
        "method": "developer-id", "teamID": team, "signingStyle": "manual",
        "signingCertificate": cert,
    }))

def inspect(root, team, build, entitlement_file):
    app = root / "export/OCF.app"
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    require((info.get("CFBundleIdentifier"), info.get("CFBundlePackageType"), info.get("CFBundleShortVersionString"),
             info.get("CFBundleVersion")) == ("org.ocfproject.ocf", "APPL", "0.1.0", build), "Production bundle identity mismatch")
    require(info.get("CFBundleSupportedPlatforms") == ["MacOSX"] and
            str(info.get("LSMinimumSystemVersion", "")).startswith("12."), "Unexpected deployment platform")
    raw = (root / "signature.log").read_text()
    require(f"TeamIdentifier={team}" in raw.splitlines() and
            any(line.startswith("Authority=Developer ID Application: ") and line.endswith(f"({team})") for line in raw.splitlines()) and
            re.search(r"^CodeDirectory.*flags=0x[0-9a-f]+\([^\n]*\bruntime\b[^\n]*\)", raw, re.M) and
            re.search(r"^Timestamp=.+$", raw, re.M), "Missing Developer ID team, hardened runtime or secure timestamp")
    actual = plistlib.loads((root / "entitlements.plist").read_bytes())
    expected = plistlib.loads(entitlement_file.read_bytes())
    require(actual == expected and actual.get("com.apple.security.app-sandbox") is True and
            not actual.get("com.apple.security.get-task-allow"), "Signed entitlement mismatch")

def accepted(raw):
    obj = json.loads(raw)
    require(obj.get("status") == "Accepted" and
            re.fullmatch(r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", obj.get("id", "")), "Notary service acceptance was not confirmed")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("identity", "project", "inspect", "accepted"))
    parser.add_argument("args", nargs="+")
    ns = parser.parse_args()
    try:
        if ns.action == "identity":
            print(identity(Path(ns.args[0]).read_text(), ns.args[1]))
        elif ns.action == "project":
            project(Path(ns.args[0]), *ns.args[1:])
        elif ns.action == "inspect":
            inspect(Path(ns.args[0]), ns.args[1], ns.args[2], Path(ns.args[3]))
        else:
            accepted(Path(ns.args[0]).read_text())
    except (ValueError, OSError, TypeError, IndexError) as exc:
        parser.error(str(exc))

if __name__ == "__main__":
    main()
