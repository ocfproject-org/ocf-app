# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import runpy
import shutil
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
stage = runpy.run_path(str(ROOT / "packaging/stage-android-notification-copy.py"))
gate = stage["gate"]
checker = runpy.run_path(str(ROOT / "packaging/check-android-notification-resources.py"))

class NativeNotificationStageTests(unittest.TestCase):
    def test_exact_four_regional_locales_for_each_ordinary_channel_and_no_partial_stage(self):
        for channel, code in (("github-preview", 2007), ("play", 9), ("fdroid", 7)):
            with self.subTest(channel=channel), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                pins = gate["load_pins"]()
                for group in ("english", "localized"):
                    for path in pins[group]:
                        target = root / path
                        target.parent.mkdir(parents=True, exist_ok=True)
                        target.write_bytes(path.encode())
                        pins[group][path] = gate["sha"](path.encode())
                for name, source in stage["PACKS"].items():
                    for path in [f'{stage["DEFAULT"]}/{name}', *(
                        f"localization/{source}/{locale}.xml" for locale in stage["LOCALES"]
                    )]:
                        target = root / path
                        target.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(ROOT / path, target)
                identity = (channel, "a" * 40, "0.1.0-alpha.7", code)
                raw = gate["encode"](gate["receipt"](pins, *identity))
                receipt = root / gate["RECEIPT"]
                receipt.parent.mkdir(parents=True)
                receipt.write_bytes(raw)
                digest = gate["sha"](raw)
                output = root / stage["OUTPUT"]
                with self.assertRaises(ValueError):
                    stage["stage"](root, *identity, "b" * 64, pins=pins)
                self.assertFalse(output.exists())
                (root / ".git").mkdir()
                with self.assertRaises(ValueError):
                    stage["stage"](root, *identity, digest, pins=pins)
                (root / ".git").rmdir()
                self.assertFalse(output.exists())
                self.assertEqual(len(stage["stage"](root, *identity, digest, pins=pins)), 14)
                res = output / "res"
                self.assertEqual({p.name for p in res.iterdir()}, {"values", "values-es", "values-pt-rBR", "values-fr", "values-b+zh+Hans", "raw"})
                keep = ET.parse(res / "raw/ocf_native_notification_locale_keep.xml").getroot()
                self.assertEqual(
                    set(keep.attrib["{http://schemas.android.com/tools}keep"].split(",")),
                    {f"@{kind}/{name}" for kind, name in checker["ids"](ROOT)},
                )
                for name, source in stage["PACKS"].items():
                    self.assertEqual((root / stage["DEFAULT"] / name).read_bytes(),
                                     (ROOT / stage["DEFAULT"] / name).read_bytes())
                    for locale, qualifier in stage["LOCALES"].items():
                        self.assertEqual((res / qualifier / name).read_bytes(),
                                         (ROOT / "localization" / source / f"{locale}.xml").read_bytes())
                with self.assertRaises(ValueError):
                    stage["stage"](root, *identity, digest, pins=pins)

    def test_compiled_resources_and_play_language_split_rejected_when_incomplete(self):
        rows = sorted(checker["ids"](ROOT))
        apk = "\n".join(f"resource 0x{i:08x} {kind}/{name}\n  () x\n  (es) x\n  (pt-rBR) x\n  (fr) x\n  (b+zh+Hans) x"
                        for i, (kind, name) in enumerate(rows))
        aab = "\n".join(f'0x{i:08x} - {kind}/{name}\n\t(default)\n\tlocale: "es"\n\tlocale: "pt-BR"\n\tlocale: "fr"\n\tlocale: "zh-Hans"'
                        for i, (kind, name) in enumerate(rows))
        config = {"optimizations": {"splitsConfig": {"splitDimension": [{"value": "LANGUAGE", "negate": True}]}}}
        checker["verify"](ROOT, "apk", apk)
        checker["verify"](ROOT, "aab", aab, config)
        with self.assertRaises(ValueError):
            checker["verify"](ROOT, "apk", apk.replace("(es)", "(it)", 1))
        with self.assertRaises(ValueError):
            checker["verify"](ROOT, "apk", apk.replace("(fr)", "(it)", 1))
        config["optimizations"]["splitsConfig"]["splitDimension"][0]["negate"] = False
        with self.assertRaises(ValueError):
            checker["verify"](ROOT, "aab", aab, config)

    def test_ordinary_build_boundaries(self):
        self.assertFalse((ROOT / stage["OUTPUT"]).exists())
        gradle = (ROOT / "android/app/build.gradle.kts").read_text()
        self.assertIn('if (regularLocaleChannel.isNotEmpty()) {\n            val staged', gradle)
        self.assertIn('if (regularLocaleChannel == "play")', gradle)
        self.assertIn("enableSplit = false", gradle)
        for name in ("build-android-eyes-open-preview.sh", "rehearse-play-aab.sh"):
            text = (ROOT / "packaging" / name).read_text()
            self.assertLess(text.index("register-regular-locale-payload.py"), text.index("stage-android-notification-copy.py"))
            self.assertLess(text.index("stage-android-notification-copy.py"), text.index("check-regular-android-package.sh"))
