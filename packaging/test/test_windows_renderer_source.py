# SPDX-License-Identifier: Apache-2.0
import io
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from windows_renderer_source import audit_projectm_source_archive


class WindowsRendererSourceTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / "source.tar"

    def archive(self, entries):
        with tarfile.open(self.path, "w") as output:
            for name, kind, payload in entries:
                member = tarfile.TarInfo(name)
                member.type = kind
                member.size = len(payload)
                if kind == tarfile.SYMTYPE:
                    member.linkname = "LICENSE"
                output.addfile(member, io.BytesIO(payload) if payload else None)

    def test_bounded_regular_source(self):
        self.archive([("src", tarfile.DIRTYPE, b""),
                      ("src/Renderer.cpp", tarfile.REGTYPE, b"// source"),
                      ("LICENSE", tarfile.REGTYPE, b"license")])
        self.assertEqual(audit_projectm_source_archive(self.path),
                         {"entries": 3, "file_bytes": 16})

    def test_excluded_tests_presets_and_media(self):
        for name in ("tests/a.cpp", "presets/tests/example", "some/CUE.MiLk",
                     "Milkdrop-Original/foo", "presets-milkdrop-1/a.txt",
                     "assets/sample.wav", "assets/download.zip"):
            self.archive([(name, tarfile.REGTYPE, b"not media")])
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "preset, test or media"):
                audit_projectm_source_archive(self.path)

    def test_unsafe_paths_case_collision_and_links(self):
        for name in ("../outside", "/absolute", "C:/drive", "a\\b", "a/../b", "./file"):
            self.archive([(name, tarfile.REGTYPE, b"source")])
            with self.subTest(name=name), self.assertRaises(ValueError):
                audit_projectm_source_archive(self.path)
        self.archive([("src/Foo.cpp", tarfile.REGTYPE, b"a"),
                      ("src/foo.cpp", tarfile.REGTYPE, b"b")])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            audit_projectm_source_archive(self.path)
        self.archive([("src/link", tarfile.SYMTYPE, b"")])
        with self.assertRaisesRegex(ValueError, "Nonregular"):
            audit_projectm_source_archive(self.path)

    def test_non_tar_empty_and_entry_cap(self):
        self.path.write_bytes(b"not a tar")
        with self.assertRaises(ValueError):
            audit_projectm_source_archive(self.path)
        self.archive([])
        with self.assertRaisesRegex(ValueError, "Empty"):
            audit_projectm_source_archive(self.path)
        self.archive([("a", tarfile.REGTYPE, b"a"), ("b", tarfile.REGTYPE, b"b")])
        with patch("windows_renderer_source.MAX_PROJECTM_FILES", 1):
            with self.assertRaisesRegex(ValueError, "Too many"):
                audit_projectm_source_archive(self.path)


class WindowsRendererWheelhouseTest(unittest.TestCase):
    def setUp(self):
        import hashlib,json
        from zipfile import ZipFile
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.rows=[]
        for name in ("pip","virtualenv","ply"):
            path=self.root/f"{name}-1.0-py3-none-any.whl"
            with ZipFile(path,"w") as wheel:
                wheel.writestr(f"{name}-1.0.dist-info/METADATA",
                    f"Metadata-Version: 2.1\nName: {name}\nVersion: 1.0\n")
            self.rows.append({"name":name,"version":"1.0","file":path.name,
                              "sha256":hashlib.sha256(path.read_bytes()).hexdigest()})
        self.write()

    def write(self):
        import json
        (self.root/"wheel-lock.json").write_text(json.dumps({"schema":1,"wheels":self.rows}))

    def test_locked_wheels_are_bound_to_bytes_and_metadata(self):
        from windows_renderer_source import verify_codegen_wheelhouse
        self.assertEqual(verify_codegen_wheelhouse(self.root)["wheels"],3)
        (self.root/self.rows[0]["file"]).write_bytes(b"corruption")
        with self.assertRaisesRegex(ValueError,"digest"):
            verify_codegen_wheelhouse(self.root)

    def test_unlocked_extra_and_missing_required_wheel_are_rejected(self):
        from windows_renderer_source import verify_codegen_wheelhouse
        extra=self.root/"unlocked.whl"
        extra.write_bytes(b"unlocked")
        with self.assertRaisesRegex(ValueError,"Unexpected unlocked"):
            verify_codegen_wheelhouse(self.root)
        extra.unlink()
        (self.root/self.rows.pop()["file"]).unlink()
        self.write()
        with self.assertRaisesRegex(ValueError,"Required codegen"):
            verify_codegen_wheelhouse(self.root)

    def test_wrong_package_identity_rejected_even_with_matching_digest(self):
        from windows_renderer_source import verify_codegen_wheelhouse
        self.rows[0]["version"]="2.0"
        self.write()
        with self.assertRaisesRegex(ValueError,"identity differs"):
            verify_codegen_wheelhouse(self.root)
