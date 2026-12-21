# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import shutil
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location(
    "notification_stage", ROOT / "packaging/stage-android-notification-copy.py"
)
stage = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(stage)


class NativeNotificationStageTest(unittest.TestCase):
    def setUp(self):
        self.work = tempfile.TemporaryDirectory()
        self.addCleanup(self.work.cleanup)
        self.root = Path(self.work.name)
        for relative in (stage.JAVA, *(f"{stage.VALUES}/values/{name}" for name in stage.PACKS)):
            dest = self.root / relative
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / relative, dest)
        self.bridge = self.root / stage.BRIDGE
        self.bridge.parent.mkdir(parents=True, exist_ok=True)
        self.bridge.write_text(
            "fun read(context: Context)\ncontext.packageName != preview\n"
            "BuildConfig.DEBUG\ndigest != expectedReceipt\n", encoding="utf-8"
        )
        (self.root / stage.GRADLE).write_text(
            "OCF_PREVIEW_LOCALE_CANARY\nOCF_PREVIEW_LOCALE_RECEIPT_SHA256\n", encoding="utf-8"
        )

    def test_stages_paired_copy_without_mutating_english_or_transport_files(self):
        files = stage.stage(self.root, "es,pt-BR", ROOT)
        self.assertEqual(len(files), 5)
        for name, source in stage.PACKS.items():
            english = self.root / stage.VALUES / "values" / name
            self.assertEqual(english.read_bytes(), (ROOT / stage.VALUES / "values" / name).read_bytes())
            for locale, qualifier in stage.LOCALES.items():
                staged = self.root / stage.VALUES / qualifier / name
                self.assertEqual(staged.read_bytes(), (ROOT / "localization" / source / f"{locale}.xml").read_bytes())
        java = (self.root / stage.JAVA).read_text()
        self.assertIn("AndroidLocaleCanary.INSTANCE.read(context)", java)
        self.assertIn("english.setLocale(Locale.ENGLISH)", java)
        self.assertIn("approved.add(Choice.BRAZILIAN_PORTUGUESE)", java)

    def test_ordinary_or_invalid_preview_checkout_is_refused_before_any_write(self):
        self.bridge.unlink()
        before = (self.root / stage.JAVA).read_bytes()
        with self.assertRaises(ValueError):
            stage.stage(self.root, "es", ROOT)
        self.assertEqual((self.root / stage.JAVA).read_bytes(), before)
        self.assertFalse((self.root / stage.VALUES / "values-es").exists())

    def test_source_checkout_is_not_a_staging_target(self):
        with self.assertRaisesRegex(ValueError, "separate isolated build tree"):
            stage.stage(ROOT, "es", ROOT)

    def test_regional_targets_are_narrow_and_keep_source_collision_intact(self):
        stage.stage(self.root, "pt-BR", ROOT)
        self.assertTrue((self.root / stage.VALUES / "values-pt-rBR").is_dir())
        self.assertFalse((self.root / stage.VALUES / "values-pt").exists())
        self.assertFalse((self.root / stage.VALUES / "values-es").exists())
        expected = (self.root / stage.JAVA).read_bytes()
        with self.assertRaises(ValueError):
            stage.stage(self.root, "es,pt-BR", ROOT)
        self.assertEqual((self.root / stage.JAVA).read_bytes(), expected)


if __name__ == "__main__":
    unittest.main()
