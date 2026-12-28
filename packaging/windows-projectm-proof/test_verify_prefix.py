# SPDX-License-Identifier: Apache-2.0
import base64
import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from verify_prefix import EXPECTED, REQUIRED_FLAGS, REQUIRED_FILES, manifest_files, verify

FLAGS = ",".join(base64.b64encode(x.encode()).decode() for x in REQUIRED_FLAGS)

class NativeProofPrefixTest(unittest.TestCase):
    def setUp(self):
        self.parent = tempfile.TemporaryDirectory()
        self.root = Path(self.parent.name)
        for name in REQUIRED_FILES:
            file = self.root / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(("test-only " + name).encode())
        self.write_receipt()

    def tearDown(self):
        self.parent.cleanup()

    def write_receipt(self, **changes):
        value = {**EXPECTED, "portability_diff_sha256": "a" * 64,
                 "files": manifest_files(self.root), **changes}
        (self.root / "receipt.json").write_text(json.dumps(value), encoding="utf-8")

    def test_exact_test_fixture_only(self):
        self.assertEqual(verify(self.root, FLAGS), hashlib.sha256((self.root / "receipt.json").read_bytes()).hexdigest())

    def test_tamper_and_extra_rejected(self):
        file = self.root / REQUIRED_FILES[0]
        original = file.read_bytes()
        file.write_bytes(b"tampered")
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS)
        file.write_bytes(original)
        extra = self.root / "bin/receipt.json"
        extra.write_text("unexpected", encoding="utf-8")
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS)

    def test_wrong_pin_or_partial_flags_fail(self):
        self.write_receipt(angle="wrong")
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS)
        self.write_receipt()
        with self.assertRaises(ValueError):
            verify(self.root, ",".join(FLAGS.split(",")[:-1]))
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS + "," + FLAGS.split(",")[0])

    def test_unadmitted_extra_flags_fail(self):
        production = base64.b64encode(b"OCF_STORE_BUILD=true").decode()
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS + "," + production)

if __name__ == "__main__":
    unittest.main()
