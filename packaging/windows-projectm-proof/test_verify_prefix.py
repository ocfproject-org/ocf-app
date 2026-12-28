# SPDX-License-Identifier: Apache-2.0
import base64
import hashlib
import json
import tempfile
import unittest
from unittest.mock import patch as mock_patch
from pathlib import Path

from verify_prefix import EMBEDDED_ANGLE_NOTICES, EXPECTED, REQUIRED_FLAGS, REQUIRED_FILES, PACKAGE_FLAGS, PACKAGE_NOTICES, manifest_files, verify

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

    def test_package_mode_excludes_paced_flag_and_requires_notices(self):
        package_flags = ",".join(base64.b64encode(x.encode()).decode() for x in PACKAGE_FLAGS)
        with self.assertRaises(ValueError):
            verify(self.root, package_flags, "package")
        for name in PACKAGE_NOTICES:
            file = self.root / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(("fixture " + name).encode())
        fixture_notices = {name: hashlib.sha256((self.root / name).read_bytes()).hexdigest()
                           for name in EMBEDDED_ANGLE_NOTICES}
        mock = mock_patch("verify_prefix.EMBEDDED_ANGLE_NOTICES", fixture_notices)
        mock.start()
        self.addCleanup(mock.stop)
        patch = hashlib.sha256((self.root / "licenses/projectM-portability.patch").read_bytes()).hexdigest()
        provenance = {
            "schema": 1, "status": "held-source-provenance", "distribution_authorized": False,
            "portability_diff_sha256": patch,
            "pins": {key: EXPECTED[key] for key in ("projectm", "evaluator", "angle", "registry", "libarchive")},
            "projectm_tree": "a" * 40, "evaluator_tree": "b" * 40, "registry_tree": "c" * 40,
            "ports": {"ports/" + port + "/" + member: "d" * 64 for port in
                      ("angle", "libarchive", "zlib") for member in ("portfile.cmake", "vcpkg.json")},
        }
        (self.root / "licenses/source-provenance.json").write_text(json.dumps(provenance), encoding="utf-8")
        notice = self.root / "licenses/ANGLE-source-notices/synthetic.txt"
        notice.parent.mkdir()
        notice.write_bytes(b"fixture")
        inventory = {"status": "held-notice-inventory", "distribution_authorized": False,
            "glm": "fe7c7b5ac15ba8d5c9c45984831dc2e830726b33",
            "glm_headers_exact": 264, "glm_only_build_file_differs": True,
            "chromium_zlib": "4028ebf8710ee39d2286cb0f847f9b95c59f84d8",
            "angle_notices": {"synthetic.txt": {"sha256": hashlib.sha256(notice.read_bytes()).hexdigest()}},
            "embedded_angle_source_notices": fixture_notices,
        }
        (self.root / "licenses/notice-inventory.json").write_text(json.dumps(inventory), encoding="utf-8")
        self.write_receipt(portability_diff_sha256=patch)
        verify(self.root, package_flags, "package")
        inventory_path = self.root / "licenses/notice-inventory.json"
        removed = dict(inventory)
        removed.pop("embedded_angle_source_notices")
        inventory_path.write_text(json.dumps(removed), encoding="utf-8")
        self.write_receipt(portability_diff_sha256=patch)
        with self.assertRaisesRegex(ValueError, "embedded ANGLE source-license evidence missing"):
            verify(self.root, package_flags, "package")
        inventory_path.write_text(json.dumps(inventory), encoding="utf-8")
        member = self.root / next(iter(fixture_notices))
        original = member.read_bytes()
        member.write_bytes(b"changed")
        self.write_receipt(portability_diff_sha256=patch)
        with self.assertRaisesRegex(ValueError, "Embedded ANGLE source-license bytes differ"):
            verify(self.root, package_flags, "package")
        member.write_bytes(original)
        self.write_receipt(portability_diff_sha256=patch)
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS, "package")
        with self.assertRaises(ValueError):
            verify(self.root, package_flags)
        with self.assertRaises(ValueError):
            verify(self.root, package_flags + "," + base64.b64encode(b"OCF_WINDOWS_PROJECTM_PACED_NULL_PROOF=false").decode(), "package")
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS + "," + base64.b64encode(b"OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL=false").decode())
        self.write_receipt(portability_diff_sha256="b" * 64)
        with self.assertRaises(ValueError):
            verify(self.root, package_flags, "package")

    def test_unadmitted_extra_flags_fail(self):
        production = base64.b64encode(b"OCF_STORE_BUILD=true").decode()
        with self.assertRaises(ValueError):
            verify(self.root, FLAGS + "," + production)

if __name__ == "__main__":
    unittest.main()
