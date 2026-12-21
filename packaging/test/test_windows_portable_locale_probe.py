"""Synthetic archive negatives for the no-publish Windows probe."""

import struct
import sys
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from portable_locale_admission import candidate_receipt, file_digest, hash_bytes
from windows_portable_locale_probe import NATIVE, PREFIX, RECEIPT, TARGET, probe


def pe(machine=0x8664):
    image = bytearray(90)
    image[:2] = b"MZ"
    struct.pack_into("<I", image, 60, 64)
    image[64:68] = b"PE\0\0"
    struct.pack_into("<H", image, 68, machine)
    struct.pack_into("<H", image, 88, 0x20B)
    return image


class WindowsProbe(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.package = Path(scratch.name) / "ocf.zip"
        self.asset = "assets/test.json"
        self.plan_sha = "b" * 64
        self.plan = {
            "target": TARGET, "version": "0.1.0-alpha.249",
            "revisions": {"app": "c" * 40},
            "assets": {self.asset: hash_bytes(b"original")},
        }
        self.entries = {
            **dict.fromkeys(NATIVE, pe()),
            "data/app.so": b"AOT application",
            "data/icudtl.dat": b"ICU",
            PREFIX + self.asset: b"original",
            RECEIPT: candidate_receipt(self.plan, self.plan_sha),
        }

    def run_probe(self, *, sha=None):
        with ZipFile(self.package, "w") as archive:
            for name, content in self.entries.items():
                archive.writestr(name, content)
        return probe(self.plan, self.plan_sha, self.package, sha or file_digest(self.package))

    def test_exact_archive_is_not_runtime_evidence(self):
        result = self.run_probe()
        self.assertEqual(result["status"], "archive-preflight-only")
        self.assertEqual(result["package_sha256"], file_digest(self.package))
        self.assertEqual(result["app_runtime_source_commit"], "c" * 40)

    def test_bad_digest_stops_before_archive(self):
        with self.assertRaisesRegex(ValueError, "independently expected"):
            self.run_probe(sha="0" * 64)

    def test_windows_path_aliases_and_collisions_rejected(self):
        for name, error in [
            ("OCF_PREVIEW.EXE", "Duplicate"),
            ("ocf_preview.exe/content", "collision"),
            ("NUL.txt", "Unsupported"),
            ("data/../evil", "Unsupported"),
            ("data/ocf:evil", "Unsupported"),
            ("data/suffix. ", "Unsupported"),
        ]:
            with self.subTest(name=name):
                self.entries[name] = b"unexpected"
                with self.assertRaisesRegex(ValueError, error):
                    self.run_probe()
                del self.entries[name]

    def test_arm_dll_rejected(self):
        self.entries["ocf_engine.dll"] = pe(0xAA64)
        with self.assertRaisesRegex(ValueError, "x64 PE32"):
            self.run_probe()

    def test_receipt_must_equal_frozen_plan(self):
        self.entries[RECEIPT] = b"wrong"
        with self.assertRaisesRegex(ValueError, "receipt differs"):
            self.run_probe()

    def test_asset_changed(self):
        self.entries[PREFIX + self.asset] = b"changed"
        with self.assertRaisesRegex(ValueError, "asset changed"):
            self.run_probe()


if __name__ == "__main__":
    unittest.main()
