# SPDX-License-Identifier: Apache-2.0
"""Protect phone and TV discovery routes and the Android TV banner contract."""
from pathlib import Path
import struct
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "android/app/src/main/res"
NS = "{http://schemas.android.com/apk/res/android}"


class AndroidTelevisionManifestTest(unittest.TestCase):
    def test_shared_android_app_has_both_launcher_routes(self):
        manifest = ET.parse(RES.parent / "AndroidManifest.xml").getroot()
        features = {
            entry.attrib[NS + "name"]: entry.attrib[NS + "required"]
            for entry in manifest.findall("uses-feature")
        }
        for name in (
            "android.software.leanback",
            "android.hardware.touchscreen",
            "android.hardware.microphone",
        ):
            self.assertEqual(features.get(name), "false")
        app = manifest.find("application")
        self.assertEqual(app.attrib[NS + "banner"], "@drawable/ocf_tv_banner")
        activity = next(
            item for item in app.findall("activity")
            if item.attrib[NS + "name"] == ".MainActivity"
        )
        filters = [
            {
                child.attrib[NS + "name"]
                for child in intent
                if child.tag in ("action", "category")
            }
            for intent in activity.findall("intent-filter")
        ]
        for category in ("LAUNCHER", "LEANBACK_LAUNCHER"):
            self.assertIn(
                {"android.intent.action.MAIN", f"android.intent.category.{category}"},
                filters,
            )

    def test_banner_is_opaque_xhdpi_android_tv_dimensions(self):
        data = (RES / "drawable-xhdpi/ocf_tv_banner.png").read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(data[12:16], b"IHDR")
        self.assertEqual(struct.unpack(">IIBB", data[16:26]), (320, 180, 8, 2))


if __name__ == "__main__":
    unittest.main()
