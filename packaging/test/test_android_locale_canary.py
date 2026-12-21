# SPDX-License-Identifier: Apache-2.0
"""No SDK or real signing keys required for these package gate unit tests."""
import hashlib
import io
import json
from pathlib import Path
import runpy
import sys
import unittest
from unittest.mock import patch
import warnings
import zipfile

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
GATE = runpy.run_path(str(HERE / "check-android-locale-canary.py"))
DELIVERY = runpy.run_path(str(HERE / "check-android-delivery.py"))
P = GATE["PREFIX"]
R = GATE["RECEIPT"]
G = GATE["verify_archive"].__globals__


class TestLocaleCanary(unittest.TestCase):
    def setUp(self):
        self.receipt = GATE["expected_receipt"]("es", "a" * 40, "b" * 40, "0.1.0-alpha.239", 2239)
        english = {name: f"English {name}".encode() for name in GATE["ENGLISH"]}
        localized = {name: f"Spanish {name}".encode() for name in self.receipt["assets"]}
        self.receipt["assets"] = {name: self.sha(raw) for name, raw in localized.items()}
        self.english = {name: self.sha(raw) for name, raw in english.items()}
        self.files = dict(english, **localized)
        self.files[R] = json.dumps(self.receipt).encode()

    @staticmethod
    def sha(raw):
        return hashlib.sha256(raw).hexdigest()

    def verify(self, *, extra=None, error=None):
        out = io.BytesIO()
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(out, "w") as archive:
                for path, raw in self.files.items():
                    archive.writestr(P + path, raw)
                if extra is not None:
                    archive.writestr(P + extra, b"another member")
        with zipfile.ZipFile(out) as archive, patch.dict(G, {"ENGLISH": self.english}):
            if error is None:
                GATE["verify_archive"](archive, self.receipt)
            else:
                with self.assertRaisesRegex(ValueError, error):
                    GATE["verify_archive"](archive, self.receipt)

    def test_exact_member_set(self):
        self.verify()

    def test_pair_receipt_requires_both_exact_asset_sets(self):
        pair = GATE["expected_receipt"]("es,pt-BR", "a" * 40, "b" * 40, "0.1.0-alpha.239", 2239)
        self.assertEqual(pair["schema"], 2)
        self.assertEqual(pair["locales"], ["es", "pt-BR"])
        self.assertEqual(set(pair["assets"]), set(GATE["pinned_drafts"]("es")) | set(GATE["pinned_drafts"]("pt-BR")))
        for locale in pair["locales"]:
            expected_path = f"assets/catalog/preparation-locales-draft/{locale}.json"
            self.assertIn(expected_path, pair["assets"])
        for invalid in ["pt-BR,es", "es,es", "es,pt-PT"]:
            with self.assertRaisesRegex(ValueError, "Unexpected Preview locale marker"):
                GATE["expected_receipt"](invalid, "a" * 40, "b" * 40, "0.1.0-alpha.239", 2239)
        self.receipt = pair
        for path in pair["assets"]:
            self.files[path] = path.encode()
        pair["assets"] = {path: self.sha(self.files[path]) for path in pair["assets"]}
        self.files[R] = json.dumps(pair).encode()
        self.verify()
        del self.files["assets/personal/provisional/pt-BR.json"]
        self.verify(error="Missing or oversized APK asset")

    def test_absent_and_tampered_receipt(self):
        del self.files[R]
        self.verify(error="Missing or oversized package-bound")
        self.files[R] = json.dumps(dict(self.receipt, website_revision="c" * 40)).encode()
        self.verify(error="Canary receipt differs")

    def test_missing_locale_bytes(self):
        del self.files["assets/practice/morning-cues-es.json"]
        self.verify(error="Missing or oversized APK asset")

    def test_missing_or_changed_standalone_preparation_rejected(self):
        path = "assets/catalog/preparation-locales-draft/es.json"
        self.files[path] = b"Wrong standalone transcript"
        self.verify(error="APK asset differs")
        del self.files[path]
        self.verify(error="Missing or oversized APK asset")

    def test_changed_english_bytes(self):
        self.files["assets/personal/en-US.json"] = b"Different English text"
        self.verify(error="APK asset differs")

    def test_other_locale_rejected(self):
        self.verify(extra="assets/personal/provisional/pt-BR.json",
                    error="Unexpected provisional asset")

    def test_unrequested_standalone_preparation_rejected(self):
        self.verify(extra="assets/catalog/preparation-locales-draft/pt-BR.json",
                    error="Unexpected provisional asset")

    def test_duplicate_asset_and_bad_path_rejected(self):
        self.verify(extra=R, error="Duplicate APK member")
        self.verify(extra="assets/../assets/personal/provisional/es.json",
                    error="Non-canonical APK path")

    def test_duplicate_receipt_key_rejected(self):
        self.files[R] = b'{"schema":2,' + self.files[R][1:]
        self.verify(error="Duplicate JSON receipt key")

    def test_all_drafts_rejected_by_standard_delivery_inventory(self):
        ordinary = DELIVERY["PROVISIONAL_LOCALE_ASSET"]
        for tag in ("es", "pt-BR"):
            for name in GATE["pinned_drafts"](tag):
                self.assertRegex(P + name, ordinary)
        self.assertRegex(P + R, ordinary)
        for name in self.english:
            self.assertNotRegex(P + name, ordinary)

    def test_standard_preview_label_remains_required(self):
        with patch.object(
            GATE["subprocess"], "check_output",
            return_value="package: name='org.ocfproject.ocf.preview'\napplication-label:'OCF Preview'\n",
        ):
            self.assertEqual(
                GATE["package_info"](Path("apk"), Path("sdk"))["name"],
                GATE["IDENTITY"],
            )

    def test_wrong_package_or_legacy_test_label_is_rejected(self):
        for package, label, message in [
            ("org.ocfproject.ocf", GATE["LABEL"], "standalone Preview package ID"),
            (GATE["IDENTITY"], "OCF Preview (Language Test)", "OCF Preview app label"),
            ("org.ocfproject.ocf.labs", GATE["LABEL"], "standalone Preview package ID"),
        ]:
            with self.subTest(package=package, label=label), patch.object(
                GATE["subprocess"], "check_output", return_value=f"package: name='{package}'\napplication-label:'{label}'\n"
            ), self.assertRaisesRegex(ValueError, message):
                GATE["package_info"](Path("apk"), Path("sdk"))


if __name__ == "__main__":
    unittest.main()
