# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import tempfile
import unittest
import warnings
from zipfile import ZipFile

SPEC = importlib.util.spec_from_file_location(
    "standard_play_locale", Path(__file__).parents[1] / "check-standard-play-locale.py")
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)


class StandardPlayLocaleTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.aab = self.root / "sample.aab"
        self.declared = ()
        self.declare(())
        for key in MOD.ENGLISH:
            file = self.root / key
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(key.encode())

    def declare(self, paths):
        self.declared = tuple(paths)
        manifest = self.root / "pubspec.yaml"
        manifest.write_text("flutter:\n  assets:\n" + "".join(
            f"    - {path}\n" for path in self.declared), encoding="utf-8")
        for key in self.declared:
            target = self.root / key
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(key.encode())

    def write(self, *, omit=None, replace=None, extra=()):
        with ZipFile(self.aab, "w") as bundle:
            for member in MOD.ENGLISH + self.declared:
                if member != omit:
                    bundle.writestr(MOD.FLUTTER + member, member.swapcase().encode() if member == replace else member.encode())
            for name in extra:
                bundle.writestr(name, b"test")

    def test_standard_app_preserves_exact_english(self):
        self.write(extra=("base/res/values-es/strings.xml",))
        MOD.check(self.aab, self.root)
        for key in MOD.ENGLISH:
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "baseline"):
                self.write(omit=key)
                MOD.check(self.aab, self.root)
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "baseline"):
                self.write(replace=key)
                MOD.check(self.aab, self.root)

    def test_rejects_provisional_assets_in_base_or_feature_modules(self):
        examples = (
            "assets/locale-canary/receipt.json",
            "assets/locale-canary/historical-morning-cues.json",
            "assets/locale-release/portable-receipt.json",
            "assets/locale-package/receipt.json",
            "assets/practice/historical-morning-cues.json",
            "assets/catalog/preparation-locales-draft/es.json",
            "assets/catalog/function-locales-draft/browse-cues-pt-BR.json",
            "assets/personal/provisional/es.json",
            "assets/practice/affirmations-pt-BR.json",
            "assets/practice/morning-cues-es.json",
            "assets/help/listening-help-es.json",
            "assets/help/release-notes-pt-BR.json",
            "assets/help/release-notes-fr.json",
            "assets/legal/android-privacy-es.md",
        )
        for module in ("base", "feature"):
            for path in examples:
                with self.subTest(module=module, path=path):
                    self.write(extra=(f"{module}/assets/flutter_assets/{path}",))
                    with self.assertRaisesRegex(ValueError, "Non-Play locale payload"):
                        MOD.check(self.aab, self.root)

    def test_rejects_aliased_or_duplicate_members(self):
        for path in ("base/assets/../locale-canary/receipt.json",
                     "base\\assets\\flutter_assets\\assets\\locale-canary\\receipt.json"):
            self.write(extra=(path,))
            with self.assertRaisesRegex(ValueError, "Non-canonical"):
                MOD.check(self.aab, self.root)
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            self.write(extra=(MOD.FLUTTER + MOD.ENGLISH[0],))
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            MOD.check(self.aab, self.root)

    def test_registered_documents_are_independent_of_locale_admission(self):
        for group in MOD.DOCUMENT_GROUPS:
            self.declare(group)
            self.write()
            MOD.check(self.aab, self.root)
            for key in group:
                for kwargs in ({"omit": key}, {"replace": key}):
                    with self.subTest(key=key, kwargs=kwargs), self.assertRaisesRegex(ValueError, "baseline"):
                        self.write(**kwargs)
                        MOD.check(self.aab, self.root)
                self.write(extra=(f"feature/assets/flutter_assets/{key}",))
                with self.assertRaisesRegex(ValueError, "Non-Play locale payload"):
                    MOD.check(self.aab, self.root)
            self.declare(group[:1])
            self.write()
            with self.assertRaisesRegex(ValueError, "Incomplete localized document pair"):
                MOD.check(self.aab, self.root)
        self.declare(MOD.DOCUMENTS)
        self.write()
        MOD.check(self.aab, self.root)
        (self.root / MOD.HELP[0]).unlink()
        with self.assertRaisesRegex(ValueError, "baseline"):
            MOD.check(self.aab, self.root)

    def test_unregistered_document_is_rejected_even_if_present_in_source(self):
        self.declare(MOD.DOCUMENTS)
        self.declare(())
        for key in MOD.DOCUMENTS:
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "Non-Play locale payload"):
                self.write(extra=(MOD.FLUTTER + key,))
                MOD.check(self.aab, self.root)

    def test_rejects_native_private_and_shadow_english_members(self):
        for module in ("base", "feature"):
            for folder in ("locale-canary", "locale-package", "locale-release"):
                self.write(extra=(f"{module}/assets/{folder}/receipt.json",))
                with self.assertRaisesRegex(ValueError, "Non-Play locale payload"):
                    MOD.check(self.aab, self.root)
        self.write(extra=(f"feature/assets/flutter_assets/{MOD.ENGLISH[0]}",))
        with self.assertRaisesRegex(ValueError, "Non-Play locale payload"):
            MOD.check(self.aab, self.root)

    def test_actual_current_registered_document_and_english_source_bytes(self):
        root = Path(__file__).resolve().parents[2]
        self.assertEqual(MOD.registered_documents(root), MOD.DOCUMENTS)
        with ZipFile(self.aab, "w") as bundle:
            for member in MOD.ENGLISH + MOD.DOCUMENTS:
                bundle.writestr(MOD.FLUTTER + member, (root / member).read_bytes())
        MOD.check(self.aab, root)
