# SPDX-License-Identifier: Apache-2.0
import copy
import importlib.util
import json
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "localization/guide_supplement_worksheet.py"
SPEC = importlib.util.spec_from_file_location("guide_supplement", SCRIPT)
worksheet = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(worksheet)


class GuideSupplementDraftTest(unittest.TestCase):
    def setUp(self):
        self.raw = worksheet.GUIDE.read_bytes()
        self.locales = {"es", "pt-BR"}
        self.draft = worksheet.make_worksheet(self.raw, "es")

    def check(self, draft=None, raw=None):
        return worksheet.check_worksheet(raw or self.raw, draft or self.draft, self.locales)

    def test_all_fields_have_unique_addresses_and_remain_draft_only(self):
        fields = self.draft["fields"]
        self.assertEqual(len(fields), len({row["address"] for row in fields}))
        self.assertEqual(self.check(), (0, len(fields)))
        self.assertTrue(any("/related/" in row["address"] for row in fields))
        self.assertTrue(any("/duration/" in row["address"] for row in fields))
        for name in ("steps", "variations"):
            self.assertTrue(any(f"/{name}/" in row["address"] for row in fields))
        self.assertNotIn("function-guides-supplement", (worksheet.ROOT / "pubspec.yaml").read_text())

    def test_prerequisite_id_is_not_copy(self):
        self.assertFalse(any(row["address"].endswith("/prior") for row in self.draft["fields"]))
        guide = json.loads(self.raw)
        self.assertEqual(guide["guides"]["OCF-EXP-007"]["prior"], "OCF-FND-001")
        guide["guides"]["OCF-EXP-007"]["prior"] = "translated name"
        with self.assertRaises(ValueError):
            worksheet.make_worksheet(json.dumps(guide).encode(), "es")

    def test_exact_source_revision_source_lines_order_and_link_cues_are_fixed(self):
        with self.assertRaises(ValueError):
            self.check(raw=self.raw + b"\n")
        for key, mutate in {
            "review status": lambda d: d.update(status="reviewed"),
            "English text": lambda d: d["fields"][0].update(source="New source"),
            "field order": lambda d: d["fields"].reverse(),
            "removal": lambda d: d["fields"].pop(),
            "link target": lambda d: next(e for e in d["fields"] if "function_id_do_not_change" in e)
                .update(function_id_do_not_change="OCF-FND-001"),
            "cue override": lambda d: next(e for e in d["fields"] if "spoken_cue_do_not_translate" in e)
                .update(spoken_cue_do_not_translate="PLUS FOOD MORE"),
        }.items():
            with self.subTest(key=key), self.assertRaises(ValueError):
                changed = copy.deepcopy(self.draft)
                mutate(changed)
                self.check(changed)

    def test_translation_edits_only_one_field_and_disallows_invisible_controls(self):
        first = self.draft["fields"][0]
        first["translation"] = "Versión en español para revisión."
        self.assertEqual(self.check(), (1, len(self.draft["fields"])))
        first["translation"] = "A\u202eB"
        with self.assertRaises(ValueError):
            self.check()

    def test_embedded_spoken_phrase_is_not_translated(self):
        cue = next(row for row in self.draft["fields"] if "before invoking Plus Manifest" in row["source"])
        cue["translation"] = "Elige un objetivo antes de usar Plus Manifest."
        self.assertEqual(self.check()[0], 1)
        cue["translation"] = "Elige un objetivo antes de usar Más Manifestación."
        with self.assertRaises(ValueError):
            self.check()

    def test_checked_in_review_worksheets_leave_no_extra_bundle_inputs(self):
        for locale in self.locales:
            path = worksheet.ROOT / "assets/catalog/function-locales-draft" / f"guide-supplement-{locale}.json"
            data = json.loads(path.read_bytes())
            filled, total = self.check(data)
            chain_titles = [row for row in data["fields"] if row["address"].endswith("/title")]
            self.assertEqual(len(chain_titles), 17)
            chains = [row for row in data["fields"] if row["address"].startswith("/chains/")]
            self.assertEqual(len(chains), 87)
            self.assertTrue(all(row["translation"] for row in chains))
            reasons = [row for row in data["fields"] if "/related/" in row["address"]]
            self.assertEqual(len(reasons), 34)
            self.assertTrue(all(row["translation"] for row in reasons))
            self.assertTrue(all(row["function_id_do_not_change"].startswith("OCF-")
                                for row in reasons))
            self.assertTrue(any(row["translation"] and "/duration/" in row["address"]
                                for row in data["fields"]))
            nutricia = next(row for row in data["fields"]
                            if row.get("spoken_cue_do_not_translate") == "Plus Food Less")
            self.assertEqual(nutricia["function_id_do_not_change"], "OCF-BOD-010")
            self.assertIn("Food Less", nutricia["translation"])
            self.assertGreater(filled, len(chain_titles))
            self.assertEqual(filled, total)
            self.assertEqual(total, 264)
