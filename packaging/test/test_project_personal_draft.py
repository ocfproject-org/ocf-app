# SPDX-License-Identifier: Apache-2.0
import hashlib
from importlib.util import module_from_spec, spec_from_file_location
import json
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / "tool/project-personal-draft.py"
spec = spec_from_file_location("project_personal_draft", SCRIPT)
module = module_from_spec(spec)
spec.loader.exec_module(module)


class PersonalDraftProjectionTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.ids = ("OCF-FND-004", "OCF-BOD-010")
        self.manifest = {"locale": "es", "core_revision": "a" * 40, "functions": [
            self.fixture(identity) for identity in self.ids
        ]}

    def fixture(self, identity, *, key="hplus.preview.open", **overrides):
        data = {
            "schema": "ocf-complete-session-text-preview/v1",
            "status": "provisional", "scope": "default-narration-text-only",
            "locale": "es", "function_id": identity,
            "template": {"id": "OCF-TPL-SESSION-HPLUS-LOCKED-008",
                         "revision": "OCF-SHARED-SESSION-003"},
            "production_authorized": False, "official_audio_available": False,
            "events": [
                {"id": "opener", "section": "open", "key": key, "text": "Primera línea."},
                {"id": "closer", "section": "return", "key": "hplus.preview.close",
                 "text": "Segunda línea."},
            ],
            **overrides,
        }
        raw = json.dumps(data).encode()
        (self.root / f"{identity}.json").write_bytes(raw)
        return {"id": identity, "title": identity, "sha256": hashlib.sha256(raw).hexdigest()}

    def test_order_locality_and_closed_entry_are_deterministic(self):
        self.manifest["functions"].append({
            "id": "OCF-EXP-007", "status": "gated-external-cue",
            "command_id": "OCF-CMD-FND-001-PRIMARY",
        })
        original = module.project(self.manifest, self.root)
        self.manifest["functions"].reverse()
        self.assertEqual(module.project(self.manifest, self.root), original)
        rows = json.loads(original)["functions"]
        self.assertEqual([r["id"] for r in rows], sorted((*self.ids, "OCF-EXP-007")))
        self.assertFalse(json.loads(original)["production_authorized"])
        self.assertNotIn("events", rows[1])
        for row in (rows[0], rows[2]):
            self.assertEqual([event["event"] for event in row["events"]], ["opener", "closer"])
            self.assertEqual({event["locale"] for event in row["events"]}, {"es"})

    def test_mutated_provider_bytes_are_refused(self):
        (self.root / f"{self.ids[0]}.json").write_bytes(b"{}")
        with self.assertRaisesRegex(ValueError, "receipt mismatch"):
            module.project(self.manifest, self.root)

    def test_held_entries_and_source_language_mismatch(self):
        for held in sorted(module.HELD):
            self.manifest["functions"][0] = self.fixture(self.ids[0], key=held)
            with self.assertRaisesRegex(ValueError, "held"):
                module.project(self.manifest, self.root)
        self.manifest["functions"][0] = self.fixture(self.ids[0], locale="en-US")
        with self.assertRaisesRegex(ValueError, "private text preview"):
            module.project(self.manifest, self.root)

    def test_shared_prompt_conflict_is_rejected_after_individual_receipts_pass(self):
        first, second = self.ids
        alternate = "Otro texto que no debe aparecer en el error."
        second_data = json.loads((self.root / f"{second}.json").read_bytes())
        second_data["events"][0]["text"] = alternate
        rows = [self.manifest["functions"][0],
                self.fixture(second, events=second_data["events"])]
        for row in rows:
            self.assertEqual(
                len(json.loads(module.project(self.manifest | {"functions": [row]}, self.root))["functions"]),
                1,
            )
        # Both exact receipts are valid separately; the shared locale rule fails.
        with self.assertRaisesRegex(
            ValueError, r"^Conflicting shared prompt hplus\.preview\.open: OCF-BOD-010, OCF-FND-004$"
        ) as caught:
            module.project(self.manifest | {"functions": rows}, self.root)
        self.assertNotIn(alternate, str(caught.exception))
        self.assertNotIn("Primera línea.", str(caught.exception))

    def test_shared_prompt_reuses_only_equal_text_and_revision(self):
        catalog = json.loads(module.project(self.manifest, self.root))
        a, b = (r["events"][0] for r in catalog["functions"])
        self.assertEqual(a["text"], b["text"])
        self.assertEqual(a["revision"], b["revision"])
        self.assertEqual(a["revision"], hashlib.sha256(a["text"].encode()).hexdigest())

        # Public Core event input does not carry a trusted revision override.
        # Exercise independent comparer failure without adding an override.
        seen = {}
        module._remember_prompt(seen, a["key"], self.ids[0], a["text"], a["revision"])
        module._remember_prompt(seen, a["key"], self.ids[1], a["text"], a["revision"])
        with self.assertRaisesRegex(ValueError, "Conflicting shared prompt"):
            module._remember_prompt(seen, a["key"], self.ids[1], a["text"], "0" * 64)
