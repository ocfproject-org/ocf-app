# SPDX-License-Identifier: Apache-2.0
import importlib.util
import io
from pathlib import Path
import sys
import tarfile
import tempfile
import unittest

BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BASE))
SPEC = importlib.util.spec_from_file_location("prepare_linux", BASE / "prepare-linux-portable-rehearsal.py")
prepare = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(prepare)


class LinuxRehearsalTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.dest = self.root / "stage"
        self.dest.mkdir()
        self.archive = self.root / "staged.tar.gz"

    def compose(self, *names):
        with tarfile.open(self.archive, "w:gz") as package:
            for name in names:
                data = b"fixture"
                member = tarfile.TarInfo(name=name)
                member.size = len(data)
                package.addfile(member, io.BytesIO(data))
        return prepare.file_digest(self.archive)

    def test_exact_frozen_archive(self):
        digest = self.compose("lib/main.dart", "pubspec.yaml")
        with self.assertRaisesRegex(ValueError, "frozen"):
            prepare.checked_extract(self.archive, "f" * 64, self.dest)
        self.assertFalse(any(self.dest.iterdir()))
        prepare.checked_extract(self.archive, digest, self.dest)
        self.assertEqual((self.dest / "lib/main.dart").read_bytes(), b"fixture")
        with self.assertRaisesRegex(ValueError, "fresh"):
            prepare.checked_extract(self.archive, digest, self.dest)

    def test_no_traversal_git_or_duplicate_members(self):
        for names in (
            ("lib/main.dart", "../outside"),
            ("lib/main.dart", ".git/config"),
            ("lib/main.dart", "lib/main.dart"),
            ("/absolute",),
        ):
            with self.subTest(names=names):
                digest = self.compose(*names)
                with self.assertRaisesRegex(ValueError, "Unexpected source archive member"):
                    prepare.checked_extract(self.archive, digest, self.dest)
                self.assertFalse(any(self.dest.iterdir()))

    def test_no_link_members(self):
        with tarfile.open(self.archive, "w:gz") as package:
            member = tarfile.TarInfo(name="lib/shortcut")
            member.type = tarfile.SYMTYPE
            member.linkname = "/tmp"
            package.addfile(member)
        with self.assertRaisesRegex(ValueError, "Unexpected source archive member"):
            prepare.checked_extract(self.archive, prepare.file_digest(self.archive), self.dest)
        self.assertFalse(any(self.dest.iterdir()))


if __name__ == "__main__":
    unittest.main()
