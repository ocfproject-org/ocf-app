# SPDX-License-Identifier: Apache-2.0
"""Source and admission fixtures for the separate no-Store TV archive."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import plistlib
import re
import struct
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[3]
DIST = ROOT / "tvos/distribution"
PROJECT = DIST / "OCFTVDistribution.xcodeproj/project.pbxproj"
DEV = ROOT / "tvos/product/OCFTVProduct.xcodeproj/project.pbxproj"

def load(name, path):
    sys.dont_write_bytecode = True  # independent tvos source tree must stay clean
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

brand = load("tv_brand", DIST / "generate_brand_assets.py")
verify = load("tv_archive_verify", ROOT / "packaging/apple/tvos-distribution-verify.py")


class DistributionTests(unittest.TestCase):
    def test_farfield_notices_part_of_each_bundle_and_verified(self):
        signed = DIST / "OCFTVSigned.xcodeproj/project.pbxproj"
        for name in ("LICENSE", "NOTICE"):
            source = f"native/third_party/farfield/{name}"
            self.assertIn(source, verify.RESOURCES)
            self.assertTrue((ROOT / source).is_file())
            for project in (DEV, PROJECT, signed):
                text = project.read_text()
                file_id = re.search(
                    rf'([A-F0-9]{{24}}) [^\n]*path = "../../{re.escape(source)}";', text,
                ).group(1)
                build_id = re.search(
                    rf'([A-F0-9]{{24}}) [^\n]*isa = PBXBuildFile; fileRef = {file_id};', text,
                ).group(1)
                self.assertRegex(text, rf'isa = PBXResourcesBuildPhase;[^\n]*{build_id}', project)

    def test_distinct_release_only_identity_and_shared_sources(self):
        text = PROJECT.read_text()
        settings = (DIST / "Release.xcconfig").read_text()
        for line in ("PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocf\n",
                     "SUPPORTED_PLATFORMS = appletvos\n", "MARKETING_VERSION = $(OCF_TVOS_VERSION)",
                     "CURRENT_PROJECT_VERSION = $(OCF_TVOS_BUILD)", "CODE_SIGNING_ALLOWED = NO",
                     "CODE_SIGNING_REQUIRED = NO", "DEAD_CODE_STRIPPING = YES",
                     "STRIP_INSTALLED_PRODUCT = NO", "COPY_PHASE_STRIP = NO"):
            self.assertIn(line, settings)
        self.assertNotIn("-force_load", settings.split("OTHER_LDFLAGS =", 1)[1])
        self.assertIn("XCConfigurationList; buildConfigurations", text)
        self.assertNotIn("name = Debug", text)
        self.assertEqual(text.count("isa = PBXNativeTarget;"), 1)
        for file in ("OCFTVProduct.swift", "TVContent.swift", "TVPlayback.swift",
                     "TVVisualClock.swift", "TVVisualPracticeView.swift"):
            self.assertIn(f"../product/{file}", text)
            self.assertTrue((DIST / "../product" / file).is_file())
            self.assertIn(file, DEV.read_text())
        for file in verify.RESOURCES:
            self.assertTrue((ROOT / file).is_file())
            self.assertIn(Path(file).name, text)
        self.assertIn("org.ocfproject.ocf.tvos.development", DEV.read_text())
        self.assertNotIn("org.ocfproject.ocf.tvos.development", settings)
        scheme = ET.parse(DIST / "OCFTVDistribution.xcodeproj/xcshareddata/xcschemes/OCFTVDistribution.xcscheme").getroot()
        entry = scheme.find("BuildAction/BuildActionEntries/BuildActionEntry")
        self.assertEqual(entry.get("buildForArchiving"), "YES")
        self.assertEqual(entry.get("buildForRunning"), "NO")
        self.assertEqual(entry.find("BuildableReference").get("BlueprintName"), "OCFTVDistribution")
        self.assertIsNone(scheme.find("LaunchAction"))
        self.assertIsNone(scheme.find("TestAction"))

    def test_manifest_only_source_grounded_reasons(self):
        manifest = plistlib.loads((DIST / "PrivacyInfo.xcprivacy").read_bytes())
        self.assertEqual(set(manifest), {"NSPrivacyAccessedAPITypes"})
        self.assertEqual({row["NSPrivacyAccessedAPIType"]: row["NSPrivacyAccessedAPITypeReasons"]
                          for row in manifest["NSPrivacyAccessedAPITypes"]}, {
            "NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1"],
            "NSPrivacyAccessedAPICategorySystemBootTime": ["35F9.1"],
            "NSPrivacyAccessedAPICategoryFileTimestamp": ["C617.1"],
        })
        self.assertIn("@AppStorage", (ROOT / "tvos/product/OCFTVProduct.swift").read_text())
        self.assertIn("systemUptime", (ROOT / "tvos/product/TVVisualPracticeView.swift").read_text())
        self.assertIn("fstat(fd, &info)", (ROOT / "native/third_party/miniaudio.h").read_text())
        self.assertIn("flac_fstat(fileno", (ROOT / "native/third_party/libflac/src/libFLAC/stream_decoder.c").read_text())

    def test_asset_receipt_exact_dimensions_and_alpha(self):
        catalog = DIST / "Assets.xcassets"
        self.assertEqual(brand.sha(brand.SOURCE), brand.SOURCE_SHA)
        self.assertEqual(brand.sha(brand.ORIGINAL), brand.ORIGINAL_SHA)
        expected = {}
        for child in (DIST / "brand-assets.sha256").read_text().splitlines():
            digest, name = child.split("  ", 1)
            self.assertRegex(digest, r"^[a-f0-9]{64}$")
            self.assertNotIn("..", Path(name).parts)
            self.assertNotIn(name, expected)
            expected[name] = digest
        actual = {p.relative_to(catalog).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                  for p in catalog.rglob("*") if p.is_file()}
        self.assertEqual(expected, actual)
        base = catalog / brand.BRAND
        metadata = json.loads((base / "Contents.json").read_text())
        self.assertEqual(metadata["assets"], [
            {"idiom": "tv", "filename": name, "role": role, "size": f"{w}x{h}"}
            for name, role, w, h, _ in brand.SLOTS])
        for name, role, w, h, scales in brand.SLOTS:
            folder = base / name
            if role == "primary-app-icon":
                self.assertEqual(json.loads((folder / "Contents.json").read_text())["layers"],
                                 [{"filename": layer + ".imagestacklayer"} for layer in brand.LAYERS])
                layers = [(layer, folder / (layer + ".imagestacklayer") / "Content.imageset")
                          for layer in brand.LAYERS]
            else:
                layers = [("Composite", folder)]
            for layer, path in layers:
                items = json.loads((path / "Contents.json").read_text())["images"]
                self.assertEqual(len(items), len(scales))
                for item, scale in zip(items, scales):
                    self.assertEqual((item["idiom"], item["scale"]), ("tv", f"{scale}x"))
                    data = (path / item["filename"]).read_bytes()
                    self.assertEqual(data[:16], b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR")
                    width, height, bits, color = struct.unpack(">IIBB", data[16:26])
                    self.assertEqual((width, height, bits), (w * scale, h * scale, 8))
                    self.assertEqual(color, 2 if layer in ("Background", "Composite") else 6)

    def test_symbols_fail_closed(self):
        exports = "\n".join(f"000000001 T _{name}" for name in verify.REQUIRED_EXPORTS)
        verify.check_symbols("                 U _fstat", exports)
        for import_name in ("_statfs", "_fstatvfs", "_statvfs$INODE64",
                            "__ZNSt3__14__fs10filesystem7__space", "_volumeAvailableCapacity",
                            "_activeInputModes"):
            with self.subTest(import_name=import_name), self.assertRaises(ValueError):
                verify.check_symbols("                 U " + import_name, exports)
        with self.assertRaises(ValueError):
            verify.check_symbols("", exports + "\n0000001 T _ocf_recorder_new")
        with self.assertRaises(ValueError):
            verify.check_symbols("", exports.replace("_ocf_stop", "_different"))

    def test_context_requires_explicit_archive_and_no_signing(self):
        with tempfile.TemporaryDirectory() as d:
            file = Path(d) / "lib.a"
            file.touch()
            source = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
            env = {**os.environ, "OCF_TVOS_NO_STORE_PROOF": "YES", "CONFIGURATION": "Release",
                   "ACTION": "install", "PLATFORM_NAME": "appletvos",
                   "PRODUCT_BUNDLE_IDENTIFIER": "org.ocfproject.ocf", "CODE_SIGNING_ALLOWED": "NO",
                   "CODE_SIGNING_REQUIRED": "NO", "DEVELOPMENT_TEAM": "",
                   "PROVISIONING_PROFILE_SPECIFIER": "", "CODE_SIGN_IDENTITY": "",
                   "OCF_TVOS_VERSION": "0.0.2", "OCF_TVOS_BUILD": "2",
                   "OCF_TVOS_SOURCE_SHA": source, "SRCROOT": str(DIST),
                   "OCF_ENGINE_LIB": str(file), "OCF_FLAC_LIB": str(file)}
            cmd = ["bash", str(DIST / "check-build-context.sh")]
            self.assertEqual(subprocess.run(cmd, env=env).returncode, 0)
            for k, value in (("ACTION", "build"), ("OCF_TVOS_NO_STORE_PROOF", ""),
                             ("CODE_SIGNING_ALLOWED", "YES"), ("DEVELOPMENT_TEAM", "OTHER"),
                             ("CODE_SIGN_IDENTITY", "Distribution"), ("PLATFORM_NAME", "appletvsimulator"),
                             ("PRODUCT_BUNDLE_IDENTIFIER", "org.ocfproject.ocf.tvos.development"),
                             ("OCF_TVOS_BUILD", "0"), ("OCF_TVOS_VERSION", "1.0"),
                             ("OCF_TVOS_SOURCE_SHA", "0"*40)):
                with self.subTest(key=k):
                    self.assertNotEqual(subprocess.run(cmd, env={**env, k: value}).returncode, 0)

    def test_workflow_is_source_only_and_artifact_evidence_only(self):
        workflow = (ROOT / ".github/workflows/apple-tvos-distribution-archive-proof.yml").read_text()
        script = (ROOT / "packaging/apple/tvos-distribution-archive-proof.sh").read_text()
        for value in ("contents: read", "persist-credentials: false", "github.base_ref == 'main'",
                      "github.head_ref == 'supervisor/tvos-production-archive-no-store-20261227'",
                      "ocf-tvos-archive-proof/evidence"):
            self.assertIn(value, workflow)
        self.assertNotIn("workflow_dispatch:", workflow)
        self.assertNotIn("secrets.", workflow)
        self.assertNotIn("id-token: write", workflow)
        self.assertNotIn("-allowProvisioningUpdates", script)
        self.assertIn("-archivePath", script)
        self.assertIn("xcrun assetutil --info", script)
        self.assertNotIn("exportArchive", script)
        self.assertNotIn("altool", script)


if __name__ == "__main__":
    unittest.main()
