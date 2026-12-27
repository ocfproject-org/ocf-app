# SPDX-License-Identifier: Apache-2.0
"""Native TV public catalog is exact reviewed text, never an audio downloader."""
import hashlib
import json
from pathlib import Path
import runpy
import shutil
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[3]
PRODUCT = ROOT / "tvos/product"
GATE = runpy.run_path(str(PRODUCT / "project_catalog.py"))


class TVCatalogTests(unittest.TestCase):
    def test_exact_current_source_projection_and_locale_parity(self):
        raw = (PRODUCT / "Resources/Catalog.json").read_bytes()
        self.assertEqual(raw, GATE["project"]())
        data = json.loads(raw)
        index = json.loads((ROOT / "assets/catalog/documentation-index.json").read_bytes())
        source = json.loads((ROOT / "assets/catalog/function-guides.json").read_bytes())
        self.assertEqual(data["source"], index["source_commit"])
        self.assertEqual(set(data["locales"]), set(GATE["LOCALES"]))
        self.assertEqual(len(data["sourceHashes"]), 18)
        ids = [row["function_id"] for row in index["functions"]]
        for locale, pack in data["locales"].items():
            self.assertEqual([row["id"] for row in pack["functions"]], ids)
            self.assertEqual(len(pack["categories"]), 12)
            self.assertEqual(pack["provisionalText"], locale != "en-US")
            self.assertEqual(sum(len(row["commands"]) for row in pack["functions"]), 73)
            for function in pack["functions"]:
                original = source["guides"][function["id"]]
                self.assertEqual([cmd["id"] for cmd in function["commands"]], [cmd["command_id"] for cmd in original["commands"]])
                for translated, cmd in zip(function["commands"], original["commands"]):
                    self.assertEqual(translated["spokenCue"], cmd["cue"])
                    self.assertEqual(translated["status"], cmd["status"])
                    self.assertEqual(translated["primary"], cmd["primary"])
                    self.assertEqual(len(translated["steps"]), len(cmd["steps"]))
                    if locale == "en-US":
                        self.assertEqual(translated["displayCue"], cmd["cue"])
                        self.assertEqual(translated["steps"], cmd["steps"])
                        self.assertEqual(translated["usage"], cmd["usage"])
                        self.assertEqual(translated["explanation"], cmd["explanation"])
                if locale == "en-US":
                    self.assertEqual(function["title"], original["title"])
                    self.assertEqual(function["description"], original["description"])
                    self.assertEqual(function["duration"], original["duration"])
                    self.assertEqual(function["tip"], original.get("tip", ""))
                    self.assertEqual(function["related"], original["related"])
        # The bundled projection contains no recording/download paths or raw
        # private assets. All current guide text comes from checked-in metadata.
        self.assertNotIn(b'"audio_url"', raw)
        self.assertNotIn(b'"transcript"', raw)
        self.assertNotIn(b'"download_url"', raw)
        self.assertNotIn(b'"asset_order"', raw)

    def test_hash_mismatch_fails_before_projection(self):
        data = json.loads((PRODUCT / "Resources/Catalog.json").read_bytes())
        with tempfile.TemporaryDirectory(prefix="ocf-tv-catalog-negative-") as directory:
            root = Path(directory)
            pins = root / "packaging/regular-locale-pins.json"
            pins.parent.mkdir()
            shutil.copyfile(ROOT / "packaging/regular-locale-pins.json", pins)
            for relative in data["sourceHashes"]:
                path = Path(relative)
                if "zh-Hans" in relative:
                    path = Path("localization/zh-hans-regular-payload") / path
                elif "browse-cues-" in relative:
                    path = Path("localization/browse-cue-drafts") / path.name
                dest = root / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / path, dest)
            self.assertEqual(GATE["project"](root), (PRODUCT / "Resources/Catalog.json").read_bytes())
            changed = root / "assets/catalog/function-locales-draft/es.json"
            changed.write_bytes(changed.read_bytes() + b" ")
            with self.assertRaisesRegex(ValueError, "unpinned guide asset"):
                GATE["project"](root)

    def test_existing_native_locale_adapter_literals_remain_source_bound(self):
        adapter = (ROOT / "lib/regular_guide_preview.dart").read_text()
        for categories in GATE["CATEGORIES"].values():
            for key, value in categories.items():
                self.assertIn(f"'{key}': '{value}'", adapter)
        for value in GATE["PREPARATION"].values():
            self.assertIn(value, adapter)
        for cue, stable_id in GATE["MENTIONS"].items():
            self.assertIn(f"'{cue}': '{stable_id}'", adapter)

    def test_native_bundle_and_remote_acceptance_require_catalog(self):
        project = (PRODUCT / "OCFTVProduct.xcodeproj/project.pbxproj").read_text()
        self.assertIn('path = "Resources/Catalog.json"', project)
        gate = (ROOT / "packaging/apple/tvos-product-rehearsal.sh").read_text()
        self.assertIn('project_catalog.py" --check', gate)
        self.assertIn('"tvos/product/Resources/Catalog.json"', gate)
        self.assertIn('"catalog-favorites-en-US"', gate)
        self.assertIn('("library", "guide", "catalog", "function")', gate)
        ui = (PRODUCT / "OCFTVProduct.swift").read_text()
        self.assertIn('@AppStorage("ocftv.favoriteFunctionIDs")', ui)
        self.assertIn(".functionGuide", ui)
        self.assertNotIn("URLSession", ui)
        runtime = (PRODUCT / "TVContent.swift").read_text()
        self.assertNotIn("URLSession", runtime)
        test = (PRODUCT / "Tests/TVRemoteTests.swift").read_text()
        self.assertIn("testOfflineCatalogReadingFilteringAndFavorites", test)
        self.assertIn('"Page 2 / 10"', test)
        self.assertIn('"Cue instructions · Plus Automate"', test)
        self.assertIn('"Remove favorite"', test)


if __name__ == "__main__":
    unittest.main()
