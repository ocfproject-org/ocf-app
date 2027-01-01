"""Fail-closed input, project, profile and IPA checks for the Apple release lane."""
import argparse
import datetime as dt
import hashlib
import os
import plistlib
import re
import sys
from pathlib import Path


def require(condition, message):
    if not condition:
        raise ValueError(message)


def config(env):
    fields = tuple(
        env.get(f"OCF_APPLE_{name}", "")
        for name in ("BUNDLE_ID", "TEAM_ID", "VERSION", "BUILD_NUMBER")
    )
    bundle, team, version, number = fields
    require(bundle == "org.ocfproject.ocf",
            "Set the separately verified production OCF bundle identifier; preview is not production")
    require(re.fullmatch(r"[A-Z0-9]{10}", team), "Set the approved Apple team identifier")
    # The existing internal/owner/direct-download series remains 0.1.0.
    # Only the separate standard Store workflows select the editable App
    # Store Connect 1.0 version; the app's own alpha tag remains independent.
    store_version = env.get("OCF_APPLE_PUBLIC_STORE_VERSION", "")
    require((store_version, version) in (("", "0.1.0"), ("1.0", "1.0")),
            "Marketing version must match the admitted legacy or public Store series")
    require(re.fullmatch(r"[1-9][0-9]{0,3}", number), "Provide the exact unused Preview alpha build number (1-9999)")
    require(re.fullmatch(r"[a-f0-9]{40}", env.get("OCF_REVIEWED_SHA", "")),
            "Provide the exact reviewed commit")
    return fields


def read_plist(path):
    with path.open("rb") as stream:
        return plistlib.load(stream)


def write_plist(path, data):
    with path.open("wb") as stream:
        plistlib.dump(data, stream)


def profile_uuid(profile, bundle, team, now):
    uuid = profile.get("UUID", "")
    require(re.fullmatch(r"[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}", uuid),
            "Invalid provisioning profile UUID")
    prefix = profile.get("ApplicationIdentifierPrefix", [])
    require(len(prefix) == 1 and re.fullmatch(r"[A-Z0-9]{10}", prefix[0]),
            "Unexpected App ID prefix")
    expiration = profile.get("ExpirationDate")
    require(isinstance(expiration, dt.datetime) and expiration > now, "Profile is expired or missing")
    # Apple-issued iOS distribution profiles may also list the visionOS aliases.
    # This is profile eligibility, not the target: the exported IPA remains
    # independently required to be for physical iPhoneOS.
    platforms = profile.get("Platform")
    require(isinstance(platforms, list)
            and all(isinstance(platform, str) for platform in platforms)
            and len(platforms) == len(set(platforms))
            and "iOS" in platforms
            and set(platforms) <= {"iOS", "xrOS", "visionOS"},
            "Provisioning profile is not iOS")
    require(profile.get("TeamIdentifier") == [team], "Provisioning profile is not for the approved team")
    require("ProvisionedDevices" not in profile and not profile.get("ProvisionsAllDevices"),
            "Not an App Store Connect distribution profile")
    entitlements = profile.get("Entitlements", {})
    require(entitlements.get("application-identifier") == f"{prefix[0]}.{bundle}",
            "Provisioning profile is not for the approved app")
    require(entitlements.get("com.apple.developer.team-identifier") == team
            and entitlements.get("get-task-allow", False) is False, "Profile is not distribution signed")
    certificates = profile.get("DeveloperCertificates", [])
    require(len(certificates) == 1 and isinstance(certificates[0], bytes) and bool(certificates[0]),
            "App Store Connect profile must reference one distribution certificate")
    return uuid


def prepare_project(source, bundle, team, uuid):
    # Patch only the existing Runner app Release target in an ephemeral checkout.
    # Project-level flags can apply to CocoaPods and sign their targets incorrectly.
    pattern = re.compile(
        r"(?ms)(^\t\t[A-F0-9]{24} /\* Release \*/ = \{\n"
        r"\t\t\tisa = XCBuildConfiguration;\n.*?)"
        r"(^\t\t\t\};\n\t\t\tname = Release;\n\t\t\};)"
    )
    candidates = [
        match for match in pattern.finditer(source)
        if "\t\t\t\tINFOPLIST_FILE = Runner/Info.plist;" in match[1]
    ]
    require(len(candidates) == 1, "Runner Release target changed; update signing integration")
    match = candidates[0]
    block, count = re.subn(r"(?m)^\t{4}PRODUCT_BUNDLE_IDENTIFIER = [^;]+;$",
                           f"\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = {bundle};", match[1])
    require(count == 1, "Runner Release bundle identifier changed")
    require(not re.search(r"(?m)^\t{4}(?:CODE_SIGN_|DEVELOPMENT_TEAM|PROVISIONING_PROFILE)", block),
            "Runner Release already has signing settings; inspect them before changing")
    settings = {
        "CODE_SIGN_STYLE": "Manual",
        "CODE_SIGN_IDENTITY": '"Apple Distribution"',
        '"CODE_SIGN_IDENTITY[sdk=iphoneos*]"': '"Apple Distribution"',
        "DEVELOPMENT_TEAM": team,
        "PROVISIONING_PROFILE_SPECIFIER": f'"{uuid}"',
    }
    block += "".join(f"\t\t\t\t{key} = {value};\n" for key, value in settings.items())
    return source[:match.start()] + block + match[2] + source[match.end():]


def validate_signed(info, profile, expected_profile, entitlements, leaf, fields, now):
    bundle, team, version, number = fields
    require(profile_uuid(profile, bundle, team, now) == profile_uuid(expected_profile, bundle, team, now)
            and profile == expected_profile, "IPA embedded profile differs from the approved profile")
    require(leaf == profile["DeveloperCertificates"][0], "IPA signing certificate differs from profile")
    require((info.get("CFBundleIdentifier"), info.get("CFBundleShortVersionString"), info.get("CFBundleVersion"))
            == (bundle, version, number), "IPA bundle, version or build does not match reviewed request")
    if version == "1.0":
        require(info.get("TFInternalTestingOnly", False) is False,
                "Public Store candidate is marked internal-only; do not upload")
    require(info.get("CFBundleSupportedPlatforms") == ["iPhoneOS"], "IPA is not for a physical iOS device")
    require(re.fullmatch(r"iphoneos(?:2[6-9]|[3-9][0-9])\.[0-9]+(?:\.[0-9]+)?", info.get("DTSDKName", "")),
            "IPA does not record the required iOS SDK")
    require(re.fullmatch(r"[0-9]+(?:\.[0-9]+){1,2}", info.get("MinimumOSVersion", ""))
            and int(info["MinimumOSVersion"].split(".")[0]) >= 13, "IPA iOS deployment target is too old")
    require(re.fullmatch(r"[A-Z0-9]+", info.get("DTXcodeBuild", "")), "IPA does not record the Xcode build")
    allowed = {"application-identifier", "com.apple.developer.team-identifier", "get-task-allow",
               "keychain-access-groups", "beta-reports-active"}
    require(set(entitlements) <= allowed, "Unexpected application signing entitlement")
    authorized = profile["Entitlements"]
    require(entitlements.get("application-identifier") == authorized["application-identifier"]
            and entitlements.get("com.apple.developer.team-identifier") == team,
            "IPA signing entitlement does not match the profile")
    require(entitlements.get("get-task-allow", False) is False, "IPA is debuggable")
    beta = entitlements.get("beta-reports-active", False)
    require(beta is False or (beta is True and authorized.get("beta-reports-active") is True),
            "Unexpected TestFlight entitlement")
    keychain = entitlements.get("keychain-access-groups", [])
    require(isinstance(keychain, list) and set(keychain) <= {authorized["application-identifier"]},
            "IPA has an unexpected shared keychain group")


def export_options(fields, uuid):
    bundle, team, version, _ = fields
    options = {
        "method": "app-store-connect", "destination": "export", "signingStyle": "manual",
        "teamID": team, "provisioningProfiles": {bundle: uuid},
        "signingCertificate": "Apple Distribution", "manageAppVersionAndBuildNumber": False,
    }
    if version == "1.0":
        options["testFlightInternalTestingOnly"] = False
    return options


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("operation", choices=["config", "profile", "prepare", "inspect"])
    parser.add_argument("root", type=Path, nargs="?")
    args = parser.parse_args()
    fields = config(os.environ)
    if args.operation == "config":
        return
    root = args.root
    bundle, team, _, _ = fields
    now = dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)
    profile = read_plist(root / "expected-profile.plist")
    uuid = profile_uuid(profile, bundle, team, now)
    if args.operation == "profile":
        print(uuid)
    elif args.operation == "prepare":
        project = Path("ios/Runner.xcodeproj/project.pbxproj")
        project.write_text(prepare_project(project.read_text(), bundle, team, uuid))
        write_plist(root / "ExportOptions.plist", export_options(fields, uuid))
    elif args.operation == "inspect":
        validate_signed(read_plist(root / "info.plist"), read_plist(root / "embedded-profile.plist"),
                        profile, read_plist(root / "signed-entitlements.plist"),
                        (root / "signing-leaf0").read_bytes(), fields, now)
        payload = root / "verified.ipa"
        with payload.open("rb") as stream:
            print(hashlib.file_digest(stream, "sha256").hexdigest())


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        print(f"Apple release verification failed: {error}", file=sys.stderr)
        sys.exit(1)
    except (OSError, TypeError, plistlib.InvalidFileException, AttributeError, KeyError):
        print("Apple release verification failed: missing or malformed verification input", file=sys.stderr)
        sys.exit(1)
