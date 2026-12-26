"""Verify the Apple icon catalog dimensions, RGB format and OCF source pins."""
from decimal import Decimal
from pathlib import Path
import hashlib
import json
import struct
import unittest

ROOT = Path(__file__).resolve().parents[2]
CATALOGS = [ROOT / p / "Runner/Assets.xcassets/AppIcon.appiconset" for p in ("ios", "macos")]
VECTOR = ROOT / "packaging/org.ocfproject.ocf.preview.svg"


class AppleLauncherIcons(unittest.TestCase):
    def test_native_catalogs_match_bundled_opaque_cosmic_path_art(self):
        pins = dict(line.split("  ", 1)[::-1] for line in (ROOT / "assets/branding/apple-app-icons.sha256").read_text().splitlines())
        full_master = ROOT / "assets/branding/ocf-app-icon-full-1024.png"
        expected = {VECTOR.relative_to(ROOT).as_posix(), full_master.relative_to(ROOT).as_posix()}
        masters = []
        for catalog in CATALOGS:
            sizes = {}
            for entry in json.loads((catalog / "Contents.json").read_text())["images"]:
                width, height = map(Decimal, entry["size"].split("x"))
                scale = Decimal(entry["scale"].removesuffix("x"))
                size = int(width * scale)
                self.assertEqual(width, height)
                self.assertEqual(width * scale, size)
                name = entry["filename"]
                self.assertEqual(sizes.get(name, size), size)
                sizes[name] = size
            self.assertEqual(set(sizes), {p.name for p in catalog.glob("*.png")})
            for name, size in sizes.items():
                path = catalog / name
                expected.add(path.relative_to(ROOT).as_posix())
                data = path.read_bytes()
                self.assertEqual(data[:16], b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR")
                self.assertEqual(struct.unpack(">IIBB", data[16:26]), (size, size, 8, 2))
                self.assertNotIn(b"tRNS", data[:100])
                if size == 1024:
                    masters.append(data)
        self.assertEqual(len(masters), 2)
        self.assertEqual(masters[0], masters[1])
        self.assertEqual(masters[0], full_master.read_bytes())
        self.assertEqual(set(pins), expected)
        for name, digest in pins.items():
            self.assertEqual(hashlib.sha256((ROOT / name).read_bytes()).hexdigest(), digest, name)


if __name__ == "__main__":
    unittest.main()
