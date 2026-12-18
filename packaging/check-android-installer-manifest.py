#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check built manifests (apkanalyzer manifest print or bundletool dump manifest)."""
import argparse
from pathlib import Path
import xml.etree.ElementTree as ET


ANDROID = "{http://schemas.android.com/apk/res/android}"
INSTALL = "android.permission.REQUEST_INSTALL_PACKAGES"
INSTALL_ACTION = "android.intent.action.INSTALL_PACKAGE"
PROVIDER = "org.ocfproject.ocf.preview.PreviewUpdateProvider"
PACKAGES = {
    "github-preview": "org.ocfproject.ocf.preview",
    "preview": "org.ocfproject.ocf.preview",
    "play": "org.ocfproject.ocf",
    "fdroid": "org.ocfproject.ocf",
    "labs": "org.ocfproject.ocf.labs",
}


def check(path, channel):
    root = ET.parse(path).getroot()
    if root.get("package") != PACKAGES[channel]:
        raise ValueError("Unexpected Android package for distribution")
    names = [
        node.get(ANDROID + "name")
        for node in root
        if node.tag.startswith("uses-permission")
    ]
    providers = [
        node for node in root.findall("./application/provider")
        if node.get(ANDROID + "name", "").endswith(".PreviewUpdateProvider")
        or node.get(ANDROID + "authorities", "").endswith(".preview-update")
    ]
    actions = [
        node for node in root.findall("./queries/intent/action")
        if node.get(ANDROID + "name") == INSTALL_ACTION
    ]
    if "android.permission.INSTALL_PACKAGES" in names:
        raise ValueError("Silent installation permission is not permitted")
    if channel != "github-preview":
        if INSTALL in names or providers or actions:
            raise ValueError("Non-GitHub output has direct-installer capability")
        return
    if names.count(INSTALL) != 1 or len(providers) != 1 or len(actions) != 1:
        raise ValueError("GitHub Preview installer manifest is incomplete")
    provider = providers[0]
    exact = {
        "name": PROVIDER,
        "authorities": PACKAGES[channel] + ".preview-update",
        "exported": "false",
        "grantUriPermissions": "true",
    }
    if any(provider.get(ANDROID + key) != value for key, value in exact.items()):
        raise ValueError("GitHub Preview provider is not confined to read grants")


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--channel", required=True, choices=PACKAGES)
    args.add_argument("manifest", type=Path)
    parsed = args.parse_args()
    try:
        check(parsed.manifest, parsed.channel)
    except (ValueError, OSError, ET.ParseError) as error:
        args.error(str(error))
    print(f"Verified {parsed.channel} installer manifest")
