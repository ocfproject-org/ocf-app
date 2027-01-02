#!/usr/bin/env python3
"""Stage explicit production identity and verified locale bytes in a disposable archive."""
import argparse
import importlib.util
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys

PACKAGING = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("prepare_locale", PACKAGING / "prepare-apple-regular-locale.py")
locale = importlib.util.module_from_spec(spec)
spec.loader.exec_module(locale)

def prepare(root, payload, channel, revision, build, native_marketing_version="0.1.0"):
    gate = locale.gate
    expected = gate.receipt(gate.load_pins(), channel, revision, f"0.1.0-alpha.{build}", build)
    gate.require(channel in ("apple-ios-production", "apple-macos-production"), "Production target required")
    gate.require((payload / gate.RECEIPT).read_bytes() == gate.encode(expected), "Reviewed source/build receipt mismatch")
    locale.prepare(root, payload, production_channel=channel, native_marketing_version=native_marketing_version)
    if channel == "apple-ios-production":
        # Signing's Release-only Xcode configuration supplies the explicit bundle ID.
        info = root / "ios/Runner/Info.plist"
        obj = plistlib.loads(info.read_bytes())
        obj["CFBundleDisplayName"] = "OCF"
        obj["CFBundleName"] = "OCF"
        info.write_bytes(plistlib.dumps(obj))
    else:
        cfg = root / "macos/Runner/Configs/AppInfo.xcconfig"
        source = cfg.read_text()
        old = "PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocfPreview"
        gate.require(source.count(old) == 1, "Unexpected macOS preview identity")
        cfg.write_text(source.replace(old, "PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocf")
                      .replace("PRODUCT_NAME = ocf_preview", "PRODUCT_NAME = OCF"))

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("stage", type=Path)
    parser.add_argument("channel")
    parser.add_argument("revision")
    parser.add_argument("build", type=int)
    parser.add_argument("--native-marketing-version", choices=["0.1.0", "1.0"], default="0.1.0")
    args = parser.parse_args()
    prepare(args.archive, args.stage / "payload", args.channel, args.revision, args.build,
            native_marketing_version=args.native_marketing_version)
    sdk_stage = args.archive / "packaging/audio-sources/prepare-mega-apple-package.sh"
    if sys.platform == "darwin" and sdk_stage.is_file():
        target = "ios-device" if args.channel == "apple-ios-production" else "macos-universal"
        subprocess.run(["bash",str(sdk_stage),str(args.archive),target],check=True)
    shutil.copyfile(args.stage / "notes/bundled-changelog.md", args.archive / "CHANGELOG.md")
