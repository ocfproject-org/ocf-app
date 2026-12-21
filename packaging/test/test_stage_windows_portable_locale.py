"""Exercise fail-closed launcher rewrites and isolated frozen staging."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stage_windows_portable_locale as win
from portable_locale_admission import candidate_receipt, file_digest, hash_bytes, required_assets

RUNTIME = "b" * 40
CONTENT = "c" * 40
CORE = "d" * 40


class WindowsLauncher(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.source = self.root / "source"
        self.source.mkdir()
        self.main = win.IMPORT + "\nvoid main() {\n" + win.OLD + "\n}\n"
        self.registry = win.OLD_FLAG + f"\nconst privateAppRevision = '{CONTENT}';\n"

    def fixture(self):
        for relative in required_assets() | win.PRESERVE:
            self.write(relative, f"bytes for {relative}\n".encode())
        self.write(win.BUNDLER, (Path(win.__file__).parent / "build-windows-preview.ps1").read_bytes())
        self.write("lib/main.dart", self.main.encode())
        self.write("lib/private_locale_registry.dart", self.registry.encode())
        self.write("pubspec.yaml", (
            "version: 0.1.0-alpha.240+2240\nflutter:\n  assets:\n"
            + "".join(f"    - {name}\n" for name in sorted(required_assets()))
        ).encode())
        assets = {path: file_digest(self.source / path) for path in required_assets()}
        self.write(win.REGISTRY, json.dumps({
            "schema": 1, "app_revision": CONTENT, "core_revision": CORE,
            "locales": {locale: {
                "language": language, "prefix": "MAS",
                "personal": assets[f"assets/personal/provisional/{locale}.json"],
                "morning": assets[f"assets/practice/morning-cues-{locale}.json"],
                "affirmations": assets[f"assets/practice/affirmations-{locale}.json"],
            } for locale, language in (("es", "spanish"), ("pt-BR", "brazilianPortuguese"))},
        }).encode())
        self.plan = {
            "schema": 1, "status": "provisional", "target": win.TARGET,
            "version": "0.1.0-alpha.249", "locales": ["es", "pt-BR"],
            "revisions": {"app": RUNTIME, "core": CORE, "audio": "a" * 40, "website": "e" * 40},
            "registry_sha256": file_digest(self.source / win.REGISTRY),
            "inventory_sha256": "1" * 64, "assets": assets,
        }
        frozen = self.root / "plan.json"
        frozen.write_text(json.dumps(self.plan))
        return SimpleNamespace(
            output=self.root / "output", projection=self.source,
            plan=frozen, plan_sha256=file_digest(frozen),
            projection_sha256=win.projection_digest(win.projection_files(self.source)),
            repository=self.root / "repo", true_main="a" * 40, build=2249,
        )

    def write(self, relative, content):
        path = self.source / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)

    def test_windows_guard_preserves_normal_path_and_exact_provenance(self):
        main, registry = win.launcher(self.main, self.registry, RUNTIME, CONTENT)
        self.assertIn("Platform.isWindows", main)
        self.assertIn("OCF_STORE_BUILD", main)
        self.assertIn("admission.target.channel == 'windows-direct'", main)
        self.assertIn("if (preview.loader != null)", main)
        self.assertIn("languageChoices: admission.choices", main)
        self.assertIn(win.DEFAULT, main)
        self.assertIn("setVerifiedPortableProvisionalLocales(false);\n  runApp(const OcfPreview());", main)
        self.assertNotIn("OCF_PRIVATE_PROVISIONAL_LOCALES", main + registry)
        self.assertIn(f"privateAppRevision = '{CONTENT}'", registry)
        self.assertIn(f"portableRuntimeSourceRevision = '{RUNTIME}'", registry)

    def test_rejects_wrong_pin_ambiguous_patch_and_platform_contamination(self):
        for main, registry, pin, expected in [
            (self.main, self.registry, RUNTIME, "anchor"),
            (self.main + win.IMPORT, self.registry, CONTENT, "anchor"),
            (self.main + " OCF_ANDROID_LOCALE_CANARY", self.registry, CONTENT, "platform"),
            (self.main, self.registry + " portableRuntimeSourceRevision", CONTENT, "platform-mutated"),
        ]:
            with self.subTest(expected=expected):
                with self.assertRaisesRegex(ValueError, expected):
                    win.launcher(main, registry, RUNTIME, pin)

    def test_exact_projection_stages_without_touching_original(self):
        args = self.fixture()
        with patch.object(win, "exact_runtime", return_value="1780000000"), patch.object(
            win, "git", side_effect=lambda repo, action, path: (self.source / path.split(":", 1)[1]).read_bytes()
        ):
            result = win.stage(args)
        receipt = (args.output / win.RECEIPT).read_bytes()
        self.assertEqual(receipt, candidate_receipt(self.plan, args.plan_sha256))
        self.assertEqual(result["receipt_sha256"], hash_bytes(receipt))
        self.assertEqual(result["canonical_content_app_commit"], CONTENT)
        self.assertEqual(result["runtime_app_commit"], RUNTIME)
        self.assertEqual(win.projection_digest(win.projection_files(self.source)), args.projection_sha256)
        bundler = (args.output / win.BUNDLER).read_text()
        self.assertIn(f"OCF_PORTABLE_LOCALE_RECEIPT_SHA256={hash_bytes(receipt)}", bundler)
        self.assertIn("Use the independently reviewed bundled changelog.", bundler)
        self.assertIn("version: 0.1.0-alpha.249+2249", (args.output / "pubspec.yaml").read_text())

    def test_rejects_changed_projection_before_writing(self):
        args = self.fixture()
        self.write("lib/main.dart", b"different")
        with patch.object(win, "exact_runtime", return_value="1780000000"):
            with self.assertRaisesRegex(ValueError, "independently reviewed"):
                win.stage(args)
        self.assertFalse(args.output.exists())

    def test_rejects_changed_preserved_english_before_writing(self):
        args = self.fixture()
        with patch.object(win, "exact_runtime", return_value="1780000000"), patch.object(
            win, "git", return_value=b"ordinary bytes"
        ):
            with self.assertRaisesRegex(ValueError, "Canonical runtime source changed"):
                win.stage(args)
        self.assertFalse(args.output.exists())

    def test_rejects_a_runtime_outside_true_main_or_reviewed_timeline(self):
        for pair in [(1, 0), (0, 1)]:
            with patch.object(win.subprocess, "run", side_effect=[
                subprocess.CompletedProcess([], code) for code in pair
            ]):
                with self.assertRaisesRegex(ValueError, "descend from true main"):
                    win.exact_runtime(self.root, "a" * 40, RUNTIME)


if __name__ == "__main__":
    unittest.main()
