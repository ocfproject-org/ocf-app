# SPDX-License-Identifier: Apache-2.0
import hashlib
import sys
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from publish_verified_desktop import check_body, digest, stage


class VerifiedDesktopTests(unittest.TestCase):
    version = "0.1.0-alpha.139"
    package = f"ocf-preview_{version}_linux_amd64.deb"
    receipt = "SHA256SUMS-linux.txt"
    blob = b"synthetic package"

    def staged(self, *, payload=None, extra=None, bad_archive=False, platform=None):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            archive = base / "artifact.zip"
            with ZipFile(archive, "w") as f:
                f.writestr(self.package, self.blob if payload is None else payload)
                checksum = hashlib.sha256(self.blob).hexdigest()
                f.writestr(self.receipt, f"{checksum}  {self.package}\n")
                if extra:
                    f.writestr(extra, b"unexpected")
            uploads = base / "uploads"
            uploads.mkdir()
            results = stage(archive, "sha256:" + "0" * 64 if bad_archive else digest(archive),
                            self.version, uploads,platform=platform)
            self.assertEqual((uploads / self.package).read_bytes(), self.blob)
            return sorted(results)

    def test_one_independent_platform_is_enough(self):
        self.assertEqual(self.staged(), sorted([self.package, self.receipt]))

    def test_reject_wrong_archive_or_package_digest(self):
        with self.assertRaisesRegex(ValueError, "archive digest"):
            self.staged(bad_archive=True)
        with self.assertRaisesRegex(ValueError, "does not match its checksum"):
            self.staged(payload=b"tampered")

    def test_reject_unapproved_files(self):
        for extra in ("../traversal", "unsigned.apk", "signing-key.jks"):
            with self.subTest(extra=extra), self.assertRaisesRegex(ValueError, "Unexpected"):
                self.staged(extra=extra)

    def test_platform_scoped_artifact_cannot_contain_other_platform(self):
        self.assertEqual(self.staged(platform='linux'),sorted([self.package,self.receipt]))
        with self.assertRaisesRegex(ValueError,'Unexpected'):self.staged(platform='windows')
        with self.assertRaisesRegex(ValueError,'Unexpected'):self.staged(platform='linux',extra=f'ocf-preview_{self.version}_windows-x64.zip')
        with self.assertRaisesRegex(ValueError,'Unknown'):self.staged(platform='foreign')

    def test_frozen_body_uses_exact_bytes(self):
        body = "Test release\n"
        expected = hashlib.sha256(body.encode()).hexdigest()
        check_body({"body": body}, expected)
        with self.assertRaisesRegex(ValueError, "body changed"):
            check_body({"body": body.rstrip()}, expected)
