# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import stat
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from audit_projectm_presets import inspect_preset, inventory


class PresetInventoryTests(unittest.TestCase):
    def test_flags_are_not_a_playback_verdict(self):
        flags = inspect_preset(
            b"[preset00]\nPSVERSION_COMP=3\ncomp_1=Texture(sampler_fwrain)\n"
            b"wave_0_per_frame_1=x=0;\n"
        )
        self.assertEqual(flags, {"shader", "equations", "possible_external_texture"})
        self.assertEqual(inspect_preset(b"\xef\xbb\xbf[preset01]\r\nfDecay=0.9\r\n"), set())
        self.assertIsNone(inspect_preset(b"[preset00]\x00fDecay=-1"))

    def test_inventory_never_extracts_and_skips_unsafe_names_and_symlinks(self):
        data = b"[preset00]\nfDecay=0.9\n"
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            archive = root / "mixed.zip"
            with zipfile.ZipFile(archive, "w") as zipped:
                zipped.writestr("pack/a.MILK", data)
                zipped.writestr("pack/b.prjm", data)
                zipped.writestr("pack/Texture.png", b"not decoded")
                zipped.writestr("../outside.milk", data)
                zipped.writestr("pack/too-large.milk", b"x" * (129 * 1024))
                zipped.writestr("pack/bad.milk", b"not a preset")
                special = zipfile.ZipInfo("pack/link.milk")
                special.create_system = 3
                special.external_attr = (stat.S_IFLNK | 0o777) << 16
                zipped.writestr(special, "a.MILK")
            result = inventory(archive, detailed=True)
            self.assertEqual(result["counts"], {
                "duplicate_content": 1,
                "parameters_only": 1,
                "preset_entries": 4,
                "recognized_unique": 1,
                "textures": 1,
                "unrecognized_preset": 1,
                "unsafe_entry": 2,
                "unsupported_preset": 1,
            })
            self.assertEqual(result["presets"][0]["name"], "pack/a.MILK")
            self.assertEqual(len(result["presets"][0]["sha256"]), 64)
            self.assertIn("nothing approved", result["verdict"])
            self.assertEqual(list(root.iterdir()), [archive])


if __name__ == "__main__":
    unittest.main()
