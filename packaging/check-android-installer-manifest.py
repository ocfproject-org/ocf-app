#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check built manifests (apkanalyzer manifest print or bundletool dump manifest)."""
import argparse
from pathlib import Path
import xml.etree.ElementTree as ET


ANDROID = "{http://schemas.android.com/apk/res/android}"
INSTALL = "android.permission.REQUEST_INSTALL_PACKAGES"
INSTALL_ACTION = "android.intent.action.INSTALL_PACKAGE"
SETTINGS_ACTION = "android.settings.MANAGE_UNKNOWN_APP_SOURCES"
PROVIDER = "org.ocfproject.ocf.preview.PreviewUpdateProvider"
PACKAGES = {
    "github-preview": "org.ocfproject.ocf.preview",
    "preview": "org.ocfproject.ocf.preview",
    "play": "org.ocfproject.ocf",
    "fdroid": "org.ocfproject.ocf",
    "labs": "org.ocfproject.ocf.labs",
}


def check(path, channel):
    """Current candidate verification: never use the legacy contract here."""
    _check_root(ET.parse(path).getroot(), channel)


def _check_root(root, channel, *, historical_preview=False):
    if historical_preview and (channel != "github-preview"
            or root.get(ANDROID + "versionCode") != "2289"
            or root.get(ANDROID + "versionName") != "0.1.0-alpha.289"):
        raise ValueError("Historical Preview predecessor scope is not exact")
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
    settings_queries = [intent for intent in root.findall("./queries/intent")
                        if any(node.get(ANDROID + "name") == SETTINGS_ACTION
                               for node in intent.findall("action"))]
    if "android.permission.INSTALL_PACKAGES" in names:
        raise ValueError("Silent installation permission is not permitted")
    if channel != "github-preview":
        if INSTALL in names or providers or actions or settings_queries:
            raise ValueError("Non-GitHub output has direct-installer capability")
        return
    if names.count(INSTALL) != 1 or len(providers) != 1 or len(actions) != 1:
        raise ValueError("GitHub Preview installer manifest is incomplete")
    if historical_preview:
        if settings_queries:
            raise ValueError("Historical Preview permission query differs from its original contract")
    elif (len(settings_queries) != 1
          or [node.attrib for node in settings_queries[0].findall("action")] != [{ANDROID + "name": SETTINGS_ACTION}]
          or [node.attrib for node in settings_queries[0].findall("data")] != [{ANDROID + "scheme": "package"}]
          or len(list(settings_queries[0])) != 2):
        raise ValueError("GitHub Preview permission screen query must be package scoped")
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
