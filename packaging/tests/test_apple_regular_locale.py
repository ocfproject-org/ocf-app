# SPDX-License-Identifier: Apache-2.0
import hashlib
import importlib.util
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("prepare", HERE / "prepare-apple-regular-locale.py")
apple = importlib.util.module_from_spec(spec)
spec.loader.exec_module(apple)
gate = apple.gate


class AppleLocalePrepareTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        root = Path(scratch.name)
        self.app = root / "app"
        self.inputs = root / "inputs"
        self.payload = root / "staged"
        self.app.mkdir()
        self.inputs.mkdir()
        self.pins = gate.load_pins()
        (self.app / "pubspec.yaml").write_bytes(b"flutter:\n  assets:\n    - assets/personal/en-US.json\n")
        for parent, kind in ((self.app, "english"), (self.inputs, "localized")):
            for path in self.pins[kind]:
                dest = parent / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                raw = path.encode()
                dest.write_bytes(raw)
                self.pins[kind][path] = hashlib.sha256(raw).hexdigest()
        for path in apple.SOURCES.values():
            dest = self.app / path
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_text(apple.SENTINEL + "\n" + apple.PRODUCTION_SENTINEL + "\n", encoding="utf-8")

    def stage(self, channel):
        expected = gate.receipt(self.pins, channel, "a"*40, "0.1.0-alpha.248", 248)
        gate.stage_payload(self.app, self.inputs, self.payload, expected)
        return expected

    def test_compile_marker_only_for_selected_apple_target(self):
        expected = self.stage("apple-ios-preview")
        apple.prepare(self.app, self.payload, self.pins)
        ios = (self.app / apple.SOURCES["apple-ios-preview"]).read_text()
        mac = (self.app / apple.SOURCES["apple-macos-preview"]).read_text()
        self.assertNotIn(apple.SENTINEL, ios)
        self.assertIn(apple.PRODUCTION_SENTINEL, ios)
        self.assertIn(gate.sha(gate.encode(expected)), ios)
        self.assertIn('build: "248"', ios)
        self.assertIn('marketing: "0.1.0"', ios)
        self.assertIn(apple.SENTINEL, mac)
        gate.verify_apple_tree(self.app, expected)
        with self.assertRaises(ValueError):
            gate.verify_apple_tree(self.app, gate.receipt(self.pins, "apple-macos-preview", "a"*40, "0.1.0-alpha.248", 248))

    def test_production_cannot_stamp_preview_or_admit_by_default(self):
        expected = self.stage("apple-ios-production")
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins)
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins, production_channel="apple-macos-production")
        self.assertFalse((self.app / gate.RECEIPT).exists())
        apple.prepare(self.app, self.payload, self.pins, production_channel="apple-ios-production")
        ios = (self.app / apple.SOURCES["apple-ios-production"]).read_text()
        self.assertIn(apple.SENTINEL, ios)
        self.assertNotIn(apple.PRODUCTION_SENTINEL, ios)
        self.assertIn(gate.sha(gate.encode(expected)), ios)
        self.assertEqual(expected["package"], "org.ocfproject.ocf")
        with self.assertRaises(ValueError):
            gate.verify_apple_tree(self.app, gate.receipt(self.pins, "apple-ios-preview", "a"*40, "0.1.0-alpha.248", 248))

    def test_public_production_marketing_version_binds_native_marker_and_preserves_receipt(self):
        expected = self.stage("apple-ios-production")
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins, native_marketing_version="1.0")
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins,
                          production_channel="apple-ios-production", native_marketing_version="1.0.0")
        apple.prepare(self.app, self.payload, self.pins, production_channel="apple-ios-production",
                      native_marketing_version="1.0")
        ios = (self.app / apple.SOURCES["apple-ios-production"]).read_text()
        self.assertIn(apple.SENTINEL, ios)
        self.assertIn('marketing: "1.0"', ios)
        self.assertIn('version: "0.1.0-alpha.248"', ios)
        self.assertIn(gate.sha(gate.encode(expected)), ios)
        gate.verify_apple_tree(self.app, expected)

    def test_preview_cannot_stamp_public_marketing_version(self):
        self.stage("apple-macos-preview")
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins, native_marketing_version="1.0")
        self.assertFalse((self.app / gate.RECEIPT).exists())

    def test_native_version_check_uses_exact_compiled_marketing_binding(self):
        for source in set(apple.SOURCES.values()):
            text = (HERE.parent / source).read_text()
            self.assertIn('mark.marketing', text)
            self.assertIn('["0.1.0", "1.0"].contains(mark.marketing)', text)
            self.assertIn('CFBundleShortVersionString") as? String) == mark.marketing', text)
            self.assertIn('CFBundleVersion") as? String) == mark.build', text)
            self.assertNotIn('CFBundleShortVersionString") as? String) == "0.1.0"', text)

    def test_macos_production_marker_is_independent_of_ios(self):
        expected = self.stage("apple-macos-production")
        apple.prepare(self.app, self.payload, self.pins, production_channel="apple-macos-production")
        mac = (self.app / apple.SOURCES["apple-macos-production"]).read_text()
        ios = (self.app / apple.SOURCES["apple-ios-production"]).read_text()
        self.assertIn(apple.SENTINEL, mac)
        self.assertNotIn(apple.PRODUCTION_SENTINEL, mac)
        self.assertIn(gate.sha(gate.encode(expected)), mac)
        self.assertIn(apple.SENTINEL, ios)
        self.assertIn(apple.PRODUCTION_SENTINEL, ios)

    def test_native_app_data_uses_actual_bundle_id_not_preview_path(self):
        for source in set(apple.SOURCES.values()):
            text = (HERE.parent / source).read_text()
            self.assertIn("guard let bundleID = Bundle.main.bundleIdentifier", text)
            self.assertIn("support.appendingPathComponent(bundleID, isDirectory: true)", text)
            self.assertNotIn('support.appendingPathComponent("org.ocfproject.ocfPreview"', text)

    def test_altered_payload_or_source_anchor_never_stamps_marker(self):
        self.stage("apple-macos-preview")
        path = self.app / apple.SOURCES["apple-macos-preview"]
        path.write_text("not the anchor")
        old = (self.app / "pubspec.yaml").read_bytes()
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins)
        self.assertEqual((self.app / "pubspec.yaml").read_bytes(), old)
        self.assertFalse((self.app / gate.RECEIPT).exists())
        path.write_text(apple.SENTINEL + "\n" + apple.PRODUCTION_SENTINEL)
        (self.payload / sorted(gate.LOCALIZED_PATHS)[0]).write_bytes(b"corrupt")
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins)
        self.assertEqual(path.read_text(), apple.SENTINEL + "\n" + apple.PRODUCTION_SENTINEL)

    def test_reject_non_apple_or_mismatched_apple_build(self):
        self.stage("github-windows-preview")
        with self.assertRaises(ValueError):
            apple.prepare(self.app, self.payload, self.pins)
        for name, build in (("0.1.0-alpha.248", 249), ("0.1.0-alpha.10000", 10000),
                            ("0.1.0-alpha.248.1", 248)):
            with self.assertRaises(ValueError):
                gate.receipt(self.pins, "apple-ios-preview", "a"*40, name, build)


if __name__ == "__main__":
    unittest.main()
