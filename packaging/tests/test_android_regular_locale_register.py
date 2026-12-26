# SPDX-License-Identifier: Apache-2.0
import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest

HERE = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("register", HERE / "register-regular-locale-payload.py")
register = importlib.util.module_from_spec(spec)
spec.loader.exec_module(register)
gate = register.gate


class RegisterRegularLocaleTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / "app"
        self.root.mkdir()
        self.inputs = Path(self.temp.name) / "inputs"
        self.inputs.mkdir()
        self.payload = Path(self.temp.name) / "verified"
        self.pubspec = self.root / "pubspec.yaml"
        self.pubspec.write_text("flutter:\n  assets:\n    - assets/personal/en-US.json\n")
        self.pins = gate.load_pins()
        for target, paths, key in ((self.root, gate.ENGLISH_PATHS, "english"),
                                   (self.inputs, gate.LOCALIZED_PATHS, "localized")):
            for path in paths:
                dest = target / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(path.encode())
                self.pins[key][path] = hashlib.sha256(path.encode()).hexdigest()
        self.expected = gate.receipt(self.pins, "github-preview", "a" * 40, "0.1.0-alpha.1", 2001)
        gate.stage_payload(self.root, self.inputs, self.payload, self.expected)

    def test_register_exact_pair_and_preserve_english(self):
        register.register(self.root, self.payload, self.pins, identity=("github-preview", "a" * 40, "0.1.0-alpha.1", 2001))
        expected_paths = sorted([*self.expected["localized"], gate.RECEIPT])
        self.assertEqual(len(self.expected["localized"]), 33)
        self.assertEqual(
            self.pubspec.read_text().splitlines(),
            ["flutter:", "  assets:", "    - assets/personal/en-US.json",
             *["    - " + path for path in expected_paths]],
        )
        gate.verified_bytes(self.root, self.expected["english"])
        gate.verified_bytes(self.root, self.expected["localized"])
        assert (self.root / gate.RECEIPT).read_bytes() == gate.encode(self.expected)

    def test_corrupt_input_leaves_pubspec_and_existing_data(self):
        path = sorted(gate.LOCALIZED_PATHS)[0]
        (self.payload / path).write_text("corrupt")
        original = self.pubspec.read_bytes()
        with self.assertRaises(ValueError):
            register.register(self.root, self.payload, self.pins)
        assert self.pubspec.read_bytes() == original
        assert not (self.root / gate.RECEIPT).exists()

    def test_wrong_channel_revision_version_or_code_leaves_source_untouched(self):
        original = self.pubspec.read_bytes()
        for identity in (
            ("play", "a" * 40, "0.1.0-alpha.1", 1),
            ("github-preview", "b" * 40, "0.1.0-alpha.1", 2001),
            ("github-preview", "a" * 40, "0.1.0-alpha.2", 2002),
            ("github-preview", "a" * 40, "0.1.0-alpha.1", 2002),
        ):
            with self.subTest(identity=identity), self.assertRaises(ValueError):
                register.register(self.root, self.payload, self.pins, identity=identity)
            assert self.pubspec.read_bytes() == original
            assert not (self.root / gate.RECEIPT).exists()

    def test_cli_requires_complete_release_identity_before_writes(self):
        paths = [str(self.root), str(self.payload)]
        flags = ["--channel", "github-preview", "--app-revision", "a" * 40,
                 "--version-name", "0.1.0-alpha.1", "--version-code", "2001"]
        original = self.pubspec.read_bytes()
        for argv in (paths, paths + flags[:-2], paths + flags + ["--test-use-receipt-identity"]):
            with self.subTest(argv=argv), self.assertRaises(SystemExit):
                register.parse_registration_args(argv)
            assert self.pubspec.read_bytes() == original
            assert not (self.root / gate.RECEIPT).exists()
        args, identity = register.parse_registration_args(paths + flags)
        assert args.source == self.root and args.payload == self.payload
        assert identity == ("github-preview", "a" * 40, "0.1.0-alpha.1", 2001)

    def test_explicit_fixture_compatibility_still_verifies_receipt_and_assets(self):
        args, identity = register.parse_registration_args([
            str(self.root), str(self.payload), "--test-use-receipt-identity"])
        assert identity is None
        register.register(args.source, args.payload, self.pins, identity=identity)
        gate.verified_bytes(self.root, self.expected["english"])
        gate.verified_bytes(self.root, self.expected["localized"])
        assert (self.root / gate.RECEIPT).read_bytes() == gate.encode(self.expected)

    def test_refuse_real_checkout(self):
        (self.root / ".git").mkdir()
        with self.assertRaises(ValueError):
            register.register(self.root, self.payload, self.pins)
