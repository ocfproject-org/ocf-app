# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import unittest

path = Path(__file__).resolve().parents[1] / "plan-github-prerelease.py"
spec = importlib.util.spec_from_file_location("ocf_prerelease_plan", path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
plan = module.plan
SOURCE = "a" * 40
OLDER = "b" * 40


class TestPrereleasePlan(unittest.TestCase):
    def test_empty_remote_cannot_reuse_a_shipped_alpha(self):
        result = plan("0.1.0", 120, SOURCE, [])
        self.assertEqual(result["tag"], "v0.1.0-alpha.121")
        self.assertTrue(result["prerelease"])
        self.assertEqual(result["source_commit"], SOURCE)

    def test_numeric_order_and_separate_release_train(self):
        tags = [
            ("v0.1.0-alpha.99", OLDER),
            ("v0.1.0-alpha.120", OLDER),
            ("v0.2.0-alpha.900", OLDER),
        ]
        self.assertEqual(plan("0.1.0", 0, SOURCE, tags)["tag"], "v0.1.0-alpha.121")

    def test_same_commit_never_advances_again(self):
        tags = [("v0.1.0-alpha.121", SOURCE)]
        result = plan("0.1.0", 123, SOURCE, tags)
        self.assertEqual(result["tag"], "v0.1.0-alpha.121")
        self.assertEqual(result["action"], "verify_existing")

    def test_conflicting_or_non_commit_inventory_is_rejected(self):
        for tags in (
            [("v0.1.0-alpha.121", SOURCE), ("v0.1.0-alpha.121", OLDER)],
            [("v0.1.0-alpha.121", SOURCE), ("v0.1.0-alpha.122", SOURCE)],
            [("v0.1.0-alpha.121", "main")],
        ):
            with self.subTest(tags=tags):
                with self.assertRaises(ValueError):
                    plan("0.1.0", 120, SOURCE, tags)

    def test_invalid_release_inputs_fail(self):
        for train, floor, sha in [("latest", 120, SOURCE),
                                  ("0.1.0", -1, SOURCE), ("0.1.0", 120, "main")]:
            with self.subTest(train=train, floor=floor, sha=sha):
                with self.assertRaises(ValueError):
                    plan(train, floor, sha, [])
