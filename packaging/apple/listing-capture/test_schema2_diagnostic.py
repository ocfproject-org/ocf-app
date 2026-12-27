# SPDX-License-Identifier: Apache-2.0
"""Synthetic, credential-free gate fixtures. Never execute a hosted job."""
import json
import unittest
from pathlib import Path
import tempfile

import schema2_diagnostic as proof


class DiagnosticTests(unittest.TestCase):
    def context(self, phase, slot="all"):
        return {
            "GITHUB_ACTIONS": "true",
            "GITHUB_REPOSITORY": proof.REPOSITORY,
            "GITHUB_EVENT_NAME": "workflow_dispatch",
            "GITHUB_REF": "refs/heads/main",
            "GITHUB_REF_PROTECTED": "true",
            "GITHUB_WORKFLOW_REF": f"{proof.REPOSITORY}/{proof.WORKFLOW}@refs/heads/main",
            "GITHUB_SHA": "a" * 40,
            "GITHUB_WORKFLOW_SHA": "a" * 40,
            "RUNNER_OS": "Linux" if phase == "stage" else "macOS",
            "SOURCE": proof.SOURCE,
            "BUILD": proof.BUILD,
            "SLOT_REQUEST": slot,
            "SLOT": "iphone-large",
        }

    def pr(self):
        return {
            "number": proof.PR, "state": "open", "merged": False,
            "head": {"sha": proof.CANDIDATE, "ref": proof.HEAD_REF,
                     "repo": {"full_name": proof.REPOSITORY}},
            "base": {"ref": "main", "repo": {"full_name": proof.REPOSITORY}},
        }

    def receipt(self):
        driver = json.dumps({"reviewOnly": True, "productionLocaleMarkerVerified": True,
                            "nativeCaptureCount": 40, "initialLanguageWitnessCount": 5,
                            "explicitLanguageWitnessCount": 40}).encode()
        data = {
            "schema": 2, "language_witness_version": 1, "review_only": True,
            "store_upload_allowed": False, "human_visual_review_pending": True,
            "source": proof.SOURCE, "control": "a" * 40,
            "build": int(proof.BUILD), "slot": "iphone-large",
            "capture_complete": True, "initial_language_witness_count": 5,
            "explicit_language_witness_count": 40,
            "driver_receipt_sha256": proof.sha(driver), "rejected": [],
            "captures": [{"name": name, "locale": locale, "screen": screen,
                          "language_witness": proof.expected_witness(locale, screen)}
                         for name, (locale, screen) in zip(
                             proof.expected_names(), ((loc, scr) for loc in proof.LOCALES
                                                     for scr in proof.SCREENS))],
        }
        return data, driver

    def test_only_protected_dispatch_and_exact_source_build(self):
        self.assertEqual(proof.check_context(self.context("stage"), "stage")[1],
                         list(proof.SLOTS))
        for key, value in {
            "GITHUB_ACTIONS": "false", "GITHUB_REPOSITORY": "other/repo",
            "GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/feature",
            "GITHUB_REF_PROTECTED": "false", "GITHUB_WORKFLOW_REF": "another-workflow",
            "RUNNER_OS": "macOS", "SOURCE": "f" * 40, "BUILD": "330",
            "GITHUB_WORKFLOW_SHA": "b" * 40, "GITHUB_SHA": "arbitrary",
        }.items():
            with self.subTest(key=key), self.assertRaises(ValueError):
                proof.check_context(dict(self.context("stage"), **{key: value}), "stage")

    def test_matrix_validates_exact_requested_family(self):
        for slot in proof.SLOTS:
            self.assertEqual(proof.selected_slots(slot), [slot])
        self.assertEqual(proof.check_context(self.context("native"), "native")[1],
                         list(proof.SLOTS))
        self.assertEqual(proof.check_context(self.context("native", "iphone-large"),
                                             "native")[1], ["iphone-large"])
        for slot in ("ipad-13", "not-a-slot", "all\nslots=[]"):
            with self.subTest(slot=slot), self.assertRaises(ValueError):
                proof.check_context(self.context("native", slot), "native")

    def test_exact_same_repo_open_pr(self):
        proof.check_pr(self.pr())
        for path, value in (
            (("number",), 549), (("state",), "closed"), (("merged",), True),
            (("head", "sha"), "b" * 40), (("head", "ref"), "other-branch"),
            (("head", "repo", "full_name"), "other/repo"),
            (("base", "ref"), "other-branch"),
            (("base", "repo", "full_name"), "other/repo"),
        ):
            record = self.pr()
            node = record
            for item in path[:-1]:
                node = node[item]
            node[path[-1]] = value
            with self.subTest(path=path), self.assertRaises(ValueError):
                proof.check_pr(record)

    def test_binding_distinguishes_workflow_control_and_helper(self):
        receipt, driver = self.receipt()
        data = json.dumps(receipt).encode()
        bound = proof.bind_receipts(data, driver, "a" * 40, "iphone-large")
        self.assertEqual(bound["workflow_control"], "a" * 40)
        self.assertEqual(bound["helper_commit"], proof.CANDIDATE)
        self.assertEqual(bound["native_receipt_sha256"], proof.sha(data))
        self.assertFalse(bound["store_upload_allowed"])
        self.assertTrue(bound["diagnostic_only"])
        self.assertEqual(bound["capture_count"], 40)

    def test_binding_rejects_old_partial_or_wrong_scope_receipts(self):
        for key, value in (
            ("schema", 1), ("schema", True), ("language_witness_version", True),
            ("review_only", False), ("store_upload_allowed", True),
            ("human_visual_review_pending", False), ("source", "b" * 40),
            ("control", proof.CANDIDATE), ("build", "329"), ("slot", "mac"),
            ("capture_complete", False), ("initial_language_witness_count", 4),
            ("explicit_language_witness_count", 39),
            ("driver_receipt_sha256", "c" * 64), ("rejected", [{}]),
            ("captures", []),
        ):
            receipt, driver = self.receipt()
            receipt[key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                proof.bind_receipts(json.dumps(receipt).encode(), driver,
                                    "a" * 40, "iphone-large")

    def test_binding_rejects_missing_native_witness_or_driver(self):
        receipt, driver = self.receipt()
        receipt["captures"][3].pop("language_witness")
        with self.assertRaises(ValueError):
            proof.bind_receipts(json.dumps(receipt).encode(), driver,
                                "a" * 40, "iphone-large")
        for key, value in (("selected_choice", "device"),
                           ("language_warning_visible", True),
                           ("modal_visible", True),
                           ("initial_language_error", 0)):
            receipt, driver = self.receipt()
            receipt["captures"][3]["language_witness"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                proof.bind_receipts(json.dumps(receipt).encode(), driver,
                                    "a" * 40, "iphone-large")
        receipt, driver = self.receipt()
        broken = json.loads(driver)
        broken["initialLanguageWitnessCount"] = 0
        driver = json.dumps(broken).encode()
        receipt["driver_receipt_sha256"] = proof.sha(driver)
        with self.assertRaises(ValueError):
            proof.bind_receipts(json.dumps(receipt).encode(), driver,
                                "a" * 40, "iphone-large")


    def test_output_hashes_must_match_native_and_review_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "original").mkdir()
            (root / "review-jpeg").mkdir()
            row = {"name": "native-fixture"}
            for directory, suffix, field in (("original", "png", "native_sha256"),
                                              ("review-jpeg", "jpg", "review_jpeg_sha256")):
                data = directory.encode()
                (root / directory / f"native-fixture.{suffix}").write_bytes(data)
                row[field] = proof.sha(data)
            proof.check_output_files(root, [row])
            (root / "review-jpeg/native-fixture.jpg").write_bytes(b"tampered")
            with self.assertRaises(ValueError):
                proof.check_output_files(root, [row])


if __name__ == "__main__":
    unittest.main()
