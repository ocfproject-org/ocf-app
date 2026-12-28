# SPDX-License-Identifier: Apache-2.0
"""Source-only bundled cover/metadata privacy invariants; native proof separate."""
import hashlib
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[3]
SHA = "8f05188a1752422744d10a57712e7e6314b9d47142a8c6c784d90d653cb95c94"


class AppleTransportBrandTests(unittest.TestCase):
    def test_exact_approved_bundle_asset_and_both_resource_references(self):
        asset = ROOT / "assets/branding/ocf-app-icon-full-1024.png"
        data = asset.read_bytes()
        self.assertEqual(hashlib.sha256(data).hexdigest(), SHA)
        self.assertLessEqual(len(data), 512 * 1024)
        self.assertEqual(data[:16], b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR")
        self.assertEqual(int.from_bytes(data[16:20], "big"), 1024)
        self.assertEqual(int.from_bytes(data[20:24], "big"), 1024)
        for platform in ("ios", "macos"):
            project = (ROOT / platform / "Runner.xcodeproj/project.pbxproj").read_text()
            self.assertIn('explicitFileType = file; path = "../../assets/branding/ocf-app-icon-full-1024.png"', project)
            self.assertEqual(project.count("OCF system brand PNG in Resources"), 2)
        swift = (ROOT / "native/apple/OcfSystemTransport.swift").read_text()
        self.assertIn(SHA, swift)
        self.assertIn('Bundle.main.url(forResource: "ocf-app-icon-full-1024", withExtension: "png")', swift)
        self.assertIn('== bundledBrandSHA256', swift)
        self.assertIn('fields[MPMediaItemPropertyArtwork] = brandArtwork', swift)
        self.assertIn('info.nowPlayingInfo = nil', swift)

    def test_channel_no_per_item_artwork_and_private_titles_still_redacted(self):
        dart = (ROOT / "lib/apple_system_transport.dart").read_text()
        swift = (ROOT / "native/apple/OcfSystemTransport.swift").read_text()
        main = (ROOT / "lib/main.dart").read_text()
        self.assertIn('safeTitle: _playingOfficial ? _playingTitle : copy.localPlayback', main)
        self.assertIn('Set(args.keys).isSubset(of: ["session", "revision", "title", "playing",', swift)
        snapshot = dart.split("final snapshot = <String, Object>{", 1)[1].split("};", 1)[0]
        for private_key in ("artwork", "filename", "cover", "path", "image"):
            self.assertNotIn("'" + private_key + "'", snapshot)
        self.assertIn("brandArtwork", swift)
        self.assertIn("private lazy var brandArtwork", swift)
        self.assertNotIn('args["artwork"]', swift)
        self.assertNotIn('args["filename"]', swift)
        self.assertNotIn('args["cover"]', swift)
        self.assertIn('kDebugMode &&', dart)
        self.assertIn('appleSystemTransportProof &&', dart)
        for platform, file in (("ios", "AppDelegate.swift"), ("macos", "MainFlutterWindow.swift")):
            native = (ROOT / platform / "Runner" / file).read_text()
            self.assertIn("#if DEBUG", native)
            self.assertIn("systemTransport.register", native)
        workflow = (ROOT / ".github/workflows/apple-system-transport-proof.yml").read_text()
        self.assertIn("supervisor/apple-transport-brand-parity-draft", workflow)
        self.assertIn("<!-- ocf-apple-transport-brand-parity-proof: queue -->", workflow)
        self.assertNotIn("secrets.", workflow)


if __name__ == "__main__":
    unittest.main()
