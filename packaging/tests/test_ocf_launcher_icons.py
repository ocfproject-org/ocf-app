"""Check the shared OCF wordmark source and every desktop/Android icon output."""
from pathlib import Path
import hashlib
import struct
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
NS = "{http://www.w3.org/2000/svg}"
ORIGINAL = ROOT / "assets/branding/ocf-cosmic-path-original.svg"
MASTER = ROOT / "packaging/org.ocfproject.ocf.preview.svg"
RES = ROOT / "android/app/src/main/res"


def png_size(path):
    data = path.read_bytes()
    assert data[:16] == b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR", path
    return struct.unpack(">II", data[16:24])


class OCFLauncherIcons(unittest.TestCase):
    def test_source_and_cross_platform_asset_pins(self):
        self.assertEqual(hashlib.sha256(ORIGINAL.read_bytes()).hexdigest(), "bc0b7a3db8acf86ff0937c47b8cf8aa388463ee9c584daaf5a3921f66df34749")
        root = ET.parse(MASTER).getroot()
        original = ET.parse(ORIGINAL).getroot().find(NS + "g")
        emblem = root.find(NS + "g")
        self.assertEqual(emblem.attrib["id"], "ocf-icon-emblem")
        figure, wordmark = list(emblem)
        self.assertEqual(figure.attrib["id"], "cosmic-path-figure")
        self.assertEqual(ET.tostring(figure[0]), ET.tostring(original))
        self.assertEqual(wordmark.attrib["id"], "ocf-wordmark")
        self.assertEqual([x.tag for x in wordmark], [NS + "rect", NS + "path", NS + "path"])
        pins = dict(line.split("  ", 1)[::-1] for line in (ROOT / "assets/branding/launcher-icons.sha256").read_text().splitlines())
        expected = {ORIGINAL, MASTER, ROOT / "assets/branding/ocf-app-icon-1024.png", ROOT / "assets/branding/ocf-app-icon-full-1024.png", ROOT / "windows/runner/resources/app_icon.ico"}
        for p in sorted(expected):
            if p.suffix == ".png": self.assertEqual(png_size(p), (1024, 1024))
        for density, legacy, adaptive in [("mdpi",48,108),("hdpi",72,162),("xhdpi",96,216),("xxhdpi",144,324),("xxxhdpi",192,432)]:
            file = RES / f"mipmap-{density}/ic_launcher.png"
            expected.add(file)
            self.assertEqual(png_size(file), (legacy, legacy))
            for layer in ('background','foreground','monochrome'):
                file = RES / f"drawable-{density}/ocf_icon_{layer}.png"
                expected.add(file)
                self.assertEqual(png_size(file), (adaptive, adaptive))
        self.assertEqual(set(pins), {p.relative_to(ROOT).as_posix() for p in expected})
        for name, sha in pins.items():
            self.assertEqual(hashlib.sha256((ROOT / name).read_bytes()).hexdigest(), sha, name)
        ico = (ROOT / "windows/runner/resources/app_icon.ico").read_bytes()
        reserved, kind, count = struct.unpack('<HHH', ico[:6]); self.assertEqual((reserved,kind,count),(0,1,6))
        self.assertEqual({(ico[6+i*16] or 256,ico[7+i*16] or 256) for i in range(count)}, {(n,n) for n in (16,32,48,64,128,256)})


if __name__ == "__main__":
    unittest.main()
