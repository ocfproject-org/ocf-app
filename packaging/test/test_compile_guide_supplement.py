# SPDX-License-Identifier: Apache-2.0
import copy
import hashlib
import json
import unittest
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "localization"))
from compile_guide_supplement import compile_pack
from guide_supplement_worksheet import make_worksheet


def data(value):
    return json.dumps(value, ensure_ascii=False).encode("utf-8")


class GuideSupplementCompilerTest(unittest.TestCase):
    def setUp(self):
        self.guide = data({
            "source": "a" * 40,
            "guides": {"OCF-TST-002": {
                "tip": "This is a synthetic example.",
                "duration": ["Synthetic check uses Plus Test."],
                "related": [],
                "commands": [{"cue": "Plus Test"}],
            }},
            "chains": [{
                "title": "Test chain",
                "steps": [{"id": "OCF-TST-002", "cue": "Plus Test", "reason": "Test this route."}],
                "variations": [],
            }],
        })
        self.worksheet = make_worksheet(self.guide, "es")
        for field in self.worksheet["fields"]:
            field["translation"] = field["source"].replace("Synthetic", "De prueba")
        self.raw = data(self.worksheet)
        self.review = {
            "locale": "es", "status": "reviewed",
            "reviewed_by": "Synthetic test fixture, not a published review",
            "reviewed_on": "2026-12-07", "worksheet_sha256": hashlib.sha256(self.raw).hexdigest(),
        }

    def test_emits_only_display_fields_bound_to_source_and_review(self):
        pack = compile_pack(self.guide, self.raw, self.review)
        self.assertEqual(pack["guide_sha256"], hashlib.sha256(self.guide).hexdigest())
        self.assertEqual(pack["worksheet_sha256"], self.review["worksheet_sha256"])
        self.assertEqual(pack["fields"], {
            row["address"]: row["translation"] for row in self.worksheet["fields"]
        })
        self.assertEqual(pack["status"], "reviewed")
        self.assertNotIn("function_id_do_not_change", json.dumps(pack))
        self.assertNotIn("function-supplement-reviewed", (ROOT / "pubspec.yaml").read_text())

    def test_cannot_reuse_approval_for_changed_bytes_or_canonical_guide(self):
        with self.assertRaises(ValueError):
            compile_pack(self.guide, self.raw + b" ", self.review)
        with self.assertRaises(ValueError):
            compile_pack(self.guide + b" ", self.raw, self.review)

    def test_rejects_envelope_without_exact_review(self):
        for patch in ({"status": "draft"}, {"reviewed_by": " "}, {"reviewed_on": "2026-02-31"},
                      {"locale": "pt-BR"}, {"locale": "pt"}, {"notes": "unexpected"}):
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                compile_pack(self.guide, self.raw, {**self.review, **patch})

    def test_review_does_not_allow_missing_or_semantically_sensitive_edits(self):
        for change in ({"translation": None}, {"translation": "Más prueba"},
                       {"source": "Forged source"}, {"address": "/guides/renamed"}):
            altered = copy.deepcopy(self.worksheet)
            row = next(row for row in altered["fields"] if row["address"].endswith("/duration/0"))
            row.update(change)
            raw = data(altered)
            review = {**self.review, "worksheet_sha256": hashlib.sha256(raw).hexdigest()}
            with self.subTest(change=change), self.assertRaises(ValueError):
                compile_pack(self.guide, raw, review)
