import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    "focus_bed_catalog", Path(__file__).parents[1] / "focus_bed_catalog.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class FocusBedCatalogTest(unittest.TestCase):
    def test_derive_release_catalog_and_verify_source_file(self):
        payload = b"synthetic manifest fixture"
        row = {
            "focus": 21, "bytes": len(payload),
            "sha256": hashlib.sha256(payload).hexdigest(), "seconds": 1200,
            "file": "ocf-focus-21-farfield.flac", "channels": 2,
            "sample_rate": 48000, "frames": 57600000,
        }
        source = {"schema": 1, "tag": "focus-beds-0.3.0", "beds": [row]}
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            (directory / row["file"]).write_bytes(payload)
            self.assertEqual(module.convert(source, directory), {
                "schema": 1, "beds": [{
                    "level": 21, "tag": "focus-beds-0.3.0", "bytes": len(payload),
                    "sha256": row["sha256"], "seconds": 1200,
                }],
            })
            for broken in (
                dict(row, file="../different.flac"),
                dict(row, frames=57599999),
                dict(row, channels=1),
                dict(row, bytes=len(payload) + 1),
                dict(row, sha256="0" * 64),
            ):
                with self.subTest(broken=broken), self.assertRaises(ValueError):
                    module.convert(dict(source, beds=[broken]), directory)
            with self.assertRaises(ValueError):
                module.convert(dict(source, beds=[row, row]), directory)
