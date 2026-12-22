# SPDX-License-Identifier: Apache-2.0
import runpy
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
module = runpy.run_path(str(ROOT / "packaging/check-joint-play-visualizer.py"))
verify = module["verify"]


class JointPlayVisualizerTest(unittest.TestCase):
    def fixture(self, change=None):
        scratch = TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        root = Path(scratch.name)
        stage = root / "stage"
        notices = stage / module["PREFIX"]
        notices.mkdir(parents=True)
        (notices / "README.txt").write_bytes(b"synthetic pinned notice")
        members = {
            f"base/lib/{abi}/{library}": b"synthetic library"
            for abi in module["ABIS"] for library in module["LIBS"]
        }
        members["base/" + module["PREFIX"] + "README.txt"] = b"synthetic pinned notice"
        if change:
            change(members)
        path = root / "test.aab"
        with ZipFile(path, "w") as bundle:
            for name, data in members.items():
                bundle.writestr(name, data)
        return path, stage, root / "fresh"

    def test_both_abis_and_exact_notices_extract_only_libraries(self):
        path, stage, output = self.fixture()
        verify(path, stage, output)
        self.assertEqual({p.name for p in (output / "arm64-v8a").iterdir()}, module["LIBS"])
        self.assertEqual({p.name for p in (output / "x86_64").iterdir()}, module["LIBS"])

    def test_missing_renderer_or_changed_notice_is_rejected(self):
        for change in (
            lambda members: members.pop("base/lib/x86_64/libocf_labs_projectm.so"),
            lambda members: members.__setitem__("base/" + module["PREFIX"] + "README.txt", b"wrong"),
            lambda members: members.__setitem__("META-INF/wrong.RSA", b"signature"),
            lambda members: members.__setitem__("base/assets/unexpected.milk", b"preset"),
        ):
            with self.subTest(change=change):
                with self.assertRaises(ValueError):
                    verify(*self.fixture(change))


if __name__ == "__main__":
    unittest.main()
