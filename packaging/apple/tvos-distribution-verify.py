#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify actual unsigned tvOS archive identity, bundle and required-reason boundary."""
import hashlib
import importlib.util
import json
from pathlib import Path
import plistlib
import re
import sys

RESOURCES = (
    "tvos/product/Resources/Catalog.json", "tvos/product/Resources/Copy.json",
    "tvos/product/Resources/Guide.json", "tvos/product/Resources/SettleCue.wav",
    "assets/ambience/rain.flac", "assets/starter/stereo-check-left.wav",
    "assets/starter/stereo-check-right.wav", "assets/branding/ocf-app-icon-full-1024.png",
    "tvos/distribution/PrivacyInfo.xcprivacy", "tvos/product/Resources/Recordings.json",
)
# No storage-space or keyboard APIs are justified by this bundled offline
# playback product. Audit actual linked imports/exports; do not declare an
# invented reason or silently permit an unreviewed import/export code path.
UNADMITTED_IMPORT = re.compile(
    r"(?:\b_+(?:f?statfs|f?statvfs)(?:\$[^\s]+)?\b|"
    r"filesystem\S*space|volumeAvailableCapacity|volumeTotalCapacity|activeInputModes)",
    re.I,
)
UNADMITTED_EXPORT = re.compile(r"\b_ocf_(?:record(?:er|_start|_stop)|normalize|render|export|clip_export)\w*\b")
REQUIRED_EXPORTS = (
    "ocf_engine_new", "ocf_play_timeline_v2", "ocf_timeline_elapsed",
    "ocf_timeline_duration", "ocf_pause", "ocf_timeline_seek",
    "ocf_resume", "ocf_stop", "ocf_master",
)


# Previous released source keeps its own legacy verifier. This file supports
# both fixture controls, but the active archive explicitly requires parity.
ORDINARY_PARITY = True
LOCAL_NETWORK_DESCRIPTION = ("Transfer an explicitly selected OCF backup or rendered session to a device "
                             "on your local network. No automatic source access.")
PARITY_EXPORTS = ("ocf_play_recording", "ocf_track_seek", "ocf_play_guided_visual_mix_v1",
                  "ocf_guided_visual_mix_gain_v1", "ocf_render_guided_visual_mix_flac_v1",
                  "ocf_tv_transfer_review", "ocf_extract_source_flac", "ocf_normalize_selected_audio",
                  "ocf_play_file_excerpt", "ocf_audio_storage_available")
PARITY_UNADMITTED_EXPORT = re.compile(r"\b_ocf_(?:record_start|record_finish|recorder\w*|labs_\w*|continuous_analysis\w*)\b")


def check_permissions(info, parity=False):
    require(not any(k in info for k in ("NSMicrophoneUsageDescription", "NSCameraUsageDescription",
                                       "NSUserTrackingUsageDescription")), "Unexpected permission declaration")
    if parity:
        require(info.get("NSLocalNetworkUsageDescription") == LOCAL_NETWORK_DESCRIPTION,
                "Exact reviewed user-initiated transfer permission description missing")
    else:
        require("NSLocalNetworkUsageDescription" not in info, "Unexpected local-network permission")


def check_guided_bundle(root, bundle):
    # Use the exact same member/hash validator as the qualified development
    # payload; inspection never stages additional resources into signed bytes.
    module_path = root / "tvos/product/stage_guided_development_payload.py"
    spec = importlib.util.spec_from_file_location("tv_guided_payload_verifier", module_path)
    module = importlib.util.module_from_spec(spec)
    prior = sys.dont_write_bytecode
    try:
        sys.dont_write_bytecode = True
        spec.loader.exec_module(module)
    finally:
        sys.dont_write_bytecode = prior
    return {"GuidedNative/" + name for name in module.validate(bundle / "GuidedNative")}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_symbols(imports, exports, *, parity=False, sources_symbols=""):
    matches = (re.findall(r"activeInputModes", imports, re.I) if parity else UNADMITTED_IMPORT.findall(imports))
    require(not matches, f"Unadmitted required-reason imports: {matches}")
    matches = (PARITY_UNADMITTED_EXPORT if parity else UNADMITTED_EXPORT).findall(exports)
    require(not matches, f"Unadmitted recording/export symbols: {matches}")
    for symbol in REQUIRED_EXPORTS + (PARITY_EXPORTS if parity else ()):
        require(re.search(rf"\s_{symbol}$", exports, re.M), f"Missing playback symbol {symbol}")
    if parity:
        require("OBJC_CLASS_$_OCFSourceTransport" in exports and "MegaApi" in sources_symbols,
                "The ordinary distribution must link the real shared Sources transport and MEGA SDK")


def check(root, archive, source, version, build, evidence):
    bundle = archive / "Products/Applications/OCFTVDistribution.app"
    require(list((archive / "Products/Applications").glob("*.app")) == [bundle],
            "Archive must contain exactly the intended TV app")
    info = plistlib.loads((bundle / "Info.plist").read_bytes())
    exact = {"CFBundleIdentifier": "org.ocfproject.ocf",
             "CFBundleShortVersionString": version, "CFBundleVersion": build,
             "CFBundleDisplayName": "Open Consciousness Functions",
             "CFBundleExecutable": "OCFTVDistribution",
             "UIDeviceFamily": [3], "CFBundleSupportedPlatforms": ["AppleTVOS"]}
    for key, expected in exact.items():
        require(info.get(key) == expected, f"Unadmitted {key}: {info.get(key)}")
    archive_info = plistlib.loads((archive / "Info.plist").read_bytes())
    props = archive_info.get("ApplicationProperties", {})
    require(props.get("ApplicationPath") == "Applications/OCFTVDistribution.app"
            and props.get("CFBundleIdentifier") == exact["CFBundleIdentifier"]
            and props.get("CFBundleShortVersionString") == version
            and props.get("CFBundleVersion") == build, "Unexpected archive application identity")
    require(not any(bundle.rglob("*.mobileprovision")) and not any(bundle.rglob("_CodeSignature")),
            "Unsigned proof has a provisioning profile or code signature bundle")
    require(not any(bundle.rglob("*.appex")) and not any(bundle.rglob("*.dylib")),
            "Unexpected extension or third-party dynamic payload")
    check_permissions(info, parity=True)
    guided = check_guided_bundle(root, bundle)
    require(not any(p.is_symlink() for p in bundle.rglob("*")), "Unexpected symlink payload")
    allowed = {Path(x).name for x in RESOURCES} | guided | {"Info.plist", "PkgInfo", "Assets.car", "OCFTVDistribution"}
    require({p.relative_to(bundle).as_posix() for p in bundle.rglob("*") if p.is_file()} <= allowed,
            "Unreviewed bundled file")
    resources = {}
    for relative in RESOURCES:
        path = root / relative
        actual = bundle / path.name
        require(actual.is_file() and sha(actual) == sha(path), f"Bundled resource mismatch: {relative}")
        resources[path.name] = sha(actual)
    # Exact icon compiler inventory, not a substitute for final physical focus QA.
    primary = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon")
    require(isinstance(primary, str) and primary, "Missing compiled TV primary icon name")
    assets = json.loads((evidence / "assets.json").read_text())
    asset_names = sorted({item.get("Name", "") for item in assets if isinstance(item, dict)})
    require(any("App Icon" in name for name in asset_names), "No compiled app icon assets")
    require(any("Top Shelf" in name for name in asset_names), "No compiled Top Shelf assets")
    check_symbols((evidence / "imports.txt").read_text(), (evidence / "exports.txt").read_text(),
                  parity=True, sources_symbols=(evidence / "sources-symbols.txt").read_text())
    receipt = {"schema": 1, "review_only": True, "store_upload_allowed": False,
               "signing_identity_verified": False, "platform_record_verified": False,
               "physical_device_verified": False, "final_privacy_review_verified": False,
               "source": source, "version": version, "build": build,
               "product": exact, "executable_sha256": sha(bundle / "OCFTVDistribution"),
               "assets_sha256": sha(bundle / "Assets.car"), "asset_names": asset_names,
               "primary_icon": primary, "resources": resources,
               "guided_manifest_sha256": sha(bundle / "GuidedNative/Manifest.json"),
               "actual_linked_sources": True,
               "imports_sha256": sha(evidence / "imports.txt")}
    with (evidence / "archive-proof.json").open("x") as f:
        json.dump(receipt, f, indent=2, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    root, archive, source_sha, version, build, evidence = sys.argv[1:]
    check(Path(root), Path(archive), source_sha, version, build, Path(evidence))
