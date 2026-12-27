# SPDX-License-Identifier: Apache-2.0
"""Exercise the exact readiness gate without credentials or release writes."""
from pathlib import Path
import unittest
from unittest.mock import patch

import exact_main_ci as gate
from publisher import Hold

SOURCE = "a" * 40
OTHER = "b" * 40
NAMES = sorted(gate.REQUIRED)


def row(i, *, name=None, source=SOURCE, app=gate.GITHUB_ACTIONS_APP,
        status="completed", conclusion="success"):
    return {"id": i + 1, "name": name or NAMES[i], "head_sha": source,
            "app": {"id": app}, "status": status, "conclusion": conclusion}


def pages(rows):
    return [{"total_count": len(rows), "check_runs": rows}]


def rules(names=NAMES, *, app=gate.GITHUB_ACTIONS_APP):
    return [{"type": "required_status_checks", "parameters": {
        "required_status_checks": [{"context": name, "integration_id": app}
                                   for name in names]}}]


class ExactMainGateTests(unittest.TestCase):
    def api(self, checks, *, heads=(SOURCE, SOURCE), required=(None, None)):
        head_values = iter(heads)
        rule_values = iter(required)

        def read(path, *, pages=False):
            if path == "git/ref/heads/main":
                self.assertFalse(pages)
                return {"object": {"type": "commit", "sha": next(head_values)}}
            if path == "rules/branches/main":
                self.assertFalse(pages)
                result = next(rule_values)
                return rules() if result is None else result
            self.assertEqual(path, f"commits/{SOURCE}/check-runs?per_page=100&filter=latest")
            self.assertTrue(pages)
            return checks

        return patch.object(gate, "gh", side_effect=read)

    def test_exact_complete_checks_from_multiple_pages(self):
        actual = [row(i) for i in range(3)]
        # Nonrequired checks are ignored, but inventory must be complete.
        actual.append(row(4, name="unrelated", status="queued", conclusion=None))
        with self.api([{"total_count": 4, "check_runs": actual[:2]},
                       {"total_count": 4, "check_runs": actual[2:]}]):
            self.assertTrue(gate.observe(SOURCE))

    def test_missing_required_check_waits(self):
        with self.api(pages([row(0), row(1)])):
            self.assertFalse(gate.observe(SOURCE))

    def test_queued_running_and_waiting_checks_wait(self):
        for status in ("queued", "in_progress", "pending", "requested", "waiting"):
            with self.subTest(status=status):
                with self.api(pages([row(0), row(1), row(2, status=status, conclusion=None)])):
                    self.assertFalse(gate.observe(SOURCE))

    def test_failure_cancelled_skipped_neutral_all_fail_closed(self):
        for conclusion in ("failure", "cancelled", "timed_out", "skipped", "neutral", None):
            with self.subTest(conclusion=conclusion):
                with self.api(pages([row(0), row(1), row(2, conclusion=conclusion)])):
                    with self.assertRaisesRegex(Hold, "Exact required check failed"):
                        gate.observe(SOURCE)

    def test_duplicate_latest_check_is_not_accepted(self):
        with self.api(pages([row(0), row(1), row(2), row(5, name=NAMES[2])])):
            with self.assertRaisesRegex(Hold, "Ambiguous latest required check"):
                gate.observe(SOURCE)

    def test_wrong_source_or_app_is_not_accepted(self):
        for wrong in (row(2, source=OTHER), row(2, app=1)):
            with self.subTest(wrong=wrong):
                with self.api(pages([row(0), row(1), wrong])):
                    with self.assertRaisesRegex(Hold, "does not bind exact"):
                        gate.observe(SOURCE)

    def test_moving_check_inventory_waits_without_admission(self):
        for checks in ([{"total_count": 5, "check_runs": [row(0), row(1), row(2)]}],
                       [{"total_count": 3, "check_runs": [row(0)]},
                        {"total_count": 4, "check_runs": [row(1), row(2)]}],
                       [{"total_count": 3, "check_runs": [row(0), row(1)]},
                        {"total_count": 3, "check_runs": [row(1), row(2)]}]):
            with self.subTest(checks=checks):
                with self.api(checks):
                    self.assertFalse(gate.observe(SOURCE))

    def test_main_moved_before_or_after_inventory_fails_closed(self):
        checks = pages([row(0), row(1), row(2)])
        for heads in ((OTHER,), (SOURCE, OTHER)):
            with self.subTest(heads=heads):
                with self.api(checks, heads=heads):
                    with self.assertRaisesRegex(Hold, "protected main moved"):
                        gate.observe(SOURCE)

    def test_rules_are_not_weakened_and_new_requirements_wait(self):
        checks = pages([row(0), row(1), row(2)])
        for bad in (rules(NAMES[:2]), rules(app=1)):
            with self.api(checks, required=(bad,)):
                with self.assertRaises(Hold):
                    gate.observe(SOURCE)
        newer = rules(NAMES + ["New CI requirement"])
        with self.api(checks, required=(None, newer)):
            self.assertFalse(gate.observe(SOURCE))
        with self.api(checks, required=(newer, newer)):
            self.assertFalse(gate.observe(SOURCE))

    def test_wait_is_bounded_and_stops_on_actual_success(self):
        with patch.object(gate, "observe", side_effect=(False, False, True)) as observe:
            sleeps = []
            gate.wait(SOURCE, monotonic=lambda: 0, sleep=sleeps.append)
            self.assertEqual(sleeps, [gate.POLL_SECONDS] * 2)
            self.assertEqual(observe.call_count, 3)
        with patch.object(gate, "observe", return_value=False):
            times = iter((0, 0, gate.WAIT_SECONDS - 1, gate.WAIT_SECONDS))
            sleeps = []
            with self.assertRaisesRegex(Hold, "Timed out"):
                gate.wait(SOURCE, monotonic=lambda: next(times), sleep=sleeps.append)
            self.assertEqual(sleeps, [1])
        # A successful metadata read arriving after the deadline does not pass.
        with patch.object(gate, "observe", return_value=True):
            times = iter((0, 0, gate.WAIT_SECONDS))
            with self.assertRaisesRegex(Hold, "Timed out"):
                gate.wait(SOURCE, monotonic=lambda: next(times))

    def test_invalid_inventory_fails_closed(self):
        for checks in ([None], [{"total_count": 1, "check_runs": [None]}],
                       [{"total_count": -1, "check_runs": []}],
                       [{"total_count": 1, "check_runs": [{"id": 0}]}]):
            with self.subTest(checks=checks):
                with self.api(checks):
                    with self.assertRaises(Hold):
                        gate.observe(SOURCE)

    def test_metadata_failure_never_passes(self):
        with patch.object(gate, "gh", side_effect=Hold("Actual GitHub metadata unavailable")):
            with self.assertRaisesRegex(Hold, "metadata unavailable"):
                gate.observe(SOURCE)

    def test_gate_context_requires_original_exact_main_push(self):
        env = {"GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": gate.REPO,
               "GITHUB_REPOSITORY_ID": str(gate.REPO_ID), "GITHUB_REF": gate.MAIN,
               "GITHUB_REF_PROTECTED": "true", "GITHUB_EVENT_NAME": "push",
               "GITHUB_WORKFLOW_REF": f"{gate.REPO}/{gate.BUILD_WORKFLOW}@{gate.MAIN}",
               "GITHUB_RUN_ATTEMPT": "1", "GITHUB_RUN_ID": "123",
               "GITHUB_SHA": SOURCE, "OCF_RELEASE_SOURCE": SOURCE}
        def read(*args):
            return SOURCE if args == ("rev-parse", "HEAD") else f"https://github.com/{gate.REPO}.git"
        with patch.object(gate, "git", side_effect=read):
            self.assertEqual(gate.context(env), SOURCE)
            for key, wrong in (("GITHUB_REF_PROTECTED", "false"), ("GITHUB_RUN_ATTEMPT", "2"),
                               ("GITHUB_EVENT_NAME", "workflow_dispatch"),
                               ("GITHUB_WORKFLOW_REF", "wrong"), ("OCF_RELEASE_SOURCE", OTHER),
                               ("GITHUB_RUN_ID", "")):
                with self.subTest(key=key):
                    with self.assertRaises(Hold):
                        gate.context({**env, key: wrong})

    def test_workflow_wiring_no_recursion_or_desktop_dependency(self):
        root = Path(__file__).resolve().parents[2]
        workflows = root / ".github/workflows"
        for name in ("app-feature-docs.yml", "app-ui-regression.yml"):
            text = (workflows / name).read_text()
            self.assertIn('push:\n    branches: [main]', text)
            self.assertIn('paths-ignore: ["CHANGELOG.md"]', text)
            self.assertIn("pull_request:", text)
            self.assertIn("workflow_dispatch:", text)
            self.assertNotIn("workflow_run:", text)
        release = (workflows / "app-release-candidates.yml").read_text()
        pre, rest = release.split("  play-exact-main-ci:\n", 1)
        barrier, post = rest.split("  tag:\n", 1)
        self.assertEqual(release.count("play-exact-main-ci"), 1)
        self.assertIn('paths-ignore: ["CHANGELOG.md"]', pre)
        for condition in ("github.ref_protected", "github.event_name == 'push'",
                          "github.run_attempt == 1", "needs.plan.outputs.changelog-only != 'true'",
                          "GOOGLE_PLAY_UPLOAD_ENABLED == 'true'",
                          "GOOGLE_PLAY_AUTOMATION_ENABLED == 'true'",
                          "checks: read", "contents: read", "needs: plan", "packaging/play/pin-gh.sh"):
            self.assertIn(condition, barrier)
        for forbidden in ("id-token:", "contents: write", "actions: write", "secrets.",
                          "environment:", "workflow_dispatch"):
            self.assertNotIn(forbidden, barrier)
        self.assertIn("Publish only verified desktop installers from main", post)
        writer = (workflows / "google-play-closed-alpha.yml").read_text()
        self.assertIn('workflows: ["App release candidates"]', writer)
        self.assertIn("github.event.workflow_run.conclusion == 'success'", writer)
        self.assertEqual(writer.count("publisher.py deliver"), 1)


if __name__ == "__main__":
    unittest.main()
