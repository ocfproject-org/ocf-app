# SPDX-License-Identifier: Apache-2.0
"""Credential-free proof for an actual plan-only additive changelog push."""
import copy
import importlib
import json
import os
import re
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import admission as a
from publisher import Hold

sync = importlib.import_module("sync-repository-changelog")
RUN = 1234567
FUTURE = "0.1.0-alpha.99999999"
EXTRA = f"\n## {FUTURE} — public prerelease\n\nTest release.\n\nInstallation and updates\n\n- Maintenance release. No user-facing app changes.\n"


class NoReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.repo = Path(cls.tmp.name)

        def git(*args):
            return subprocess.check_output(["git", "-C", str(cls.repo), *args], stderr=subprocess.DEVNULL,
                                           text=True).strip()
        cls.git = staticmethod(git)
        cls.git("init", "-q", "-b", "main")
        cls.git("config", "user.name", "Synthetic Test")
        cls.git("config", "user.email", "synthetic@example.invalid")
        md = (a.ROOT / "CHANGELOG.md").read_text()
        (cls.repo / "CHANGELOG.md").write_text(md)
        new_packs = {}
        for locale, path in sync.PACK_PATHS.items():
            dest = cls.repo / path
            dest.parent.mkdir(parents=True, exist_ok=True)
            raw = (a.ROOT / path).read_bytes()
            dest.write_bytes(raw)
            new_packs[path] = sync.reconcile_pack(md + EXTRA, raw, locale)
        cls.git("add", ".")
        cls.git("commit", "-qm", "synthetic baseline")
        cls.before = cls.git("rev-parse", "HEAD")
        cls.git("tag", "v0.1.0-alpha.1")
        (cls.repo / "CHANGELOG.md").write_text(md + EXTRA)
        for path, raw in new_packs.items():
            (cls.repo / path).write_bytes(raw)
        cls.git("add", ".")
        cls.git("commit", "-qm", "exact additive reconciliation")
        cls.source = cls.git("rev-parse", "HEAD")
        (cls.repo / "product.py").write_text("product = True\n")
        cls.git("add", ".")
        cls.git("commit", "-qm", "ordinary product change")
        cls.ordinary = cls.git("rev-parse", "HEAD")
        # Forged reconciliation: more than a pure additive locale sync.
        cls.git("checkout", "-q", "--detach", cls.before)
        (cls.repo / "CHANGELOG.md").write_text(md + EXTRA)
        for path, raw in new_packs.items():
            (cls.repo / path).write_bytes(raw)
        (cls.repo / "product.py").write_text("product = True\n")
        cls.git("add", ".")
        cls.git("commit", "-qm", "mixed change")
        cls.mixed = cls.git("rev-parse", "HEAD")
        cls.git("checkout", "-q", "--detach", cls.before)
        (cls.repo / "CHANGELOG.md").write_text(md + EXTRA)
        for path, raw in new_packs.items():
            (cls.repo / path).write_bytes(raw)
        # Alter an existing approved localized chapter rather than add only.
        path = next(iter(new_packs))
        pack = json.loads((cls.repo / path).read_bytes())
        pack["notes"][sync.TEMPLATE_VERSION]["blocks"][0] += " forged"
        (cls.repo / path).write_text(json.dumps(pack))
        cls.git("add", ".")
        cls.git("commit", "-qm", "modified existing translation")
        cls.bad_locale = cls.git("rev-parse", "HEAD")

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def setUp(self):
        self.row = {
            "id": RUN, "workflow_id": a.BUILD_WORKFLOW_ID, "path": a.BUILD_WORKFLOW,
            "head_sha": self.source, "repository": {"id": a.REPO_ID},
            "head_repository": {"id": a.REPO_ID}, "event": "push", "head_branch": "main",
            "conclusion": "success", "status": "completed", "run_attempt": 1,
        }
        self.event = {"action": "completed", "repository": {"id": a.REPO_ID},
                      "workflow_run": copy.deepcopy(self.row)}
        self.jobs = [
            {"name": name, "id": 100 + i, "head_sha": self.source, "run_id": RUN,
             "run_attempt": 1, "status": "completed", "conclusion": "skipped",
             "runner_name": None, "steps": []}
            for i, name in enumerate(sorted(a.NO_RELEASE_SKIPPED_JOBS))
        ]
        self.jobs.append({"name": "plan", "id": 999, "head_sha": self.source,
                          "run_id": RUN, "run_attempt": 1, "status": "completed",
                          "conclusion": "success", "runner_name": "synthetic runner",
                          "steps": [{"name": name, "status": "completed", "conclusion": "success"}
                                    for name in a.NO_RELEASE_PLAN_STEPS]})
        self.artifacts = []
        self.tags = [{"name": "v0.1.0-alpha.1", "commit": {"sha": self.before}},
                     {"name": "ocf-play-ledger/v1/intent-1", "commit": {"sha": "", "url": ""}}]
        self.job_total = None

    def read(self, path, *, pages=False):
        if path == f"actions/runs/{RUN}" and not pages:
            return self.row
        if path == f"actions/runs/{RUN}/attempts/1/jobs?per_page=100" and pages:
            return [{"jobs": self.jobs, "total_count": len(self.jobs) if self.job_total is None else self.job_total}]
        if path == f"actions/runs/{RUN}/artifacts?per_page=100" and pages:
            return [{"artifacts": self.artifacts, "total_count": len(self.artifacts)}]
        if path == "tags?per_page=100" and pages:
            return [self.tags]
        self.fail("Unexpected metadata read: " + path)

    def prove(self, source=None):
        return a.verified_no_release(RUN, source or self.source, self.event,
                                     read=self.read, repo=self.repo)

    def test_exact_additive_no_release(self):
        self.assertTrue(self.prove())

    def test_ordinary_mixed_and_forged_locale_never_skip(self):
        for source in (self.ordinary, self.mixed, self.bad_locale):
            with self.subTest(source=source):
                # No need for remote proof when the trusted guard rejects.
                self.assertFalse(self.prove(source))

    def test_wrong_event_and_run_identities_hold(self):
        for key, value in (("run_attempt", 2), ("event", "workflow_dispatch"),
                           ("conclusion", "failure"), ("status", "in_progress"),
                           ("head_branch", "other"), ("head_sha", self.ordinary),
                           ("workflow_id", 1), ("path", ".github/workflows/other.yml"),
                           ("head_repository", {"id": 1}), ("id", 123)):
            with self.subTest(key=key):
                before = self.event["workflow_run"][key]
                self.event["workflow_run"][key] = value
                with self.assertRaises(Hold):
                    self.prove()
                self.event["workflow_run"][key] = before
                before = self.row[key]
                self.row[key] = value
                with self.assertRaises(Hold):
                    self.prove()
                self.row[key] = before

    def test_event_action_and_repository_hold(self):
        for key, value in (("action", "requested"), ("repository", {"id": 1})):
            before = self.event[key]
            self.event[key] = value
            with self.assertRaises(Hold):
                self.prove()
            self.event[key] = before

    def test_missing_duplicate_partial_and_provenance_jobs_hold(self):
        original = copy.deepcopy(self.jobs)
        changes = [
            original[:-1],
            original + [original[-1]],
            [dict(j, conclusion="success") if j["name"] == "tag" else j for j in original],
            [dict(j, runner_name="ran") if j["name"] == "tag" else j for j in original],
            [dict(j, steps=[{}]) if j["name"] == "tag" else j for j in original],
            [dict(j, head_sha=self.ordinary) if j["name"] == "tag" else j for j in original],
            [dict(j, steps=[]) if j["name"] == "plan" else j for j in original],
            [dict(j, conclusion="cancelled") if j["name"] == "plan" else j for j in original],
            [dict(j, run_id=RUN+1) if j["name"] == "tag" else j for j in original],
            [dict(j, run_attempt=2) if j["name"] == "tag" else j for j in original],
        ]
        for rows in changes:
            self.jobs = rows
            with self.assertRaises(Hold):
                self.prove()
        self.jobs = original
        self.job_total = len(original) + 1
        with self.assertRaises(Hold):
            self.prove()

    def test_any_artifact_or_ordinary_tag_holds(self):
        self.artifacts = [{"name": "unexpected", "id": 1}]
        with self.assertRaises(Hold):
            self.prove()
        self.artifacts = []
        self.tags.append({"name": "v0.1.0-alpha.2", "commit": {"sha": self.source}})
        with self.assertRaises(Hold):
            self.prove()
        self.tags.pop()
        self.git("tag", "v0.1.0-alpha.2", self.source)
        try:
            with self.assertRaises(Hold):
                self.prove()
        finally:
            self.git("tag", "-d", "v0.1.0-alpha.2")
        self.tags.append(dict(self.tags[0]))
        with self.assertRaises(Hold):
            self.prove()
        self.tags.pop()
        self.tags[0]["commit"]["sha"] = ""
        with self.assertRaises(Hold):
            self.prove()
        self.tags = []
        with self.assertRaises(Hold):
            self.prove()

    def test_prepare_skip_marker_automatic_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            event = Path(tmp) / "event.json"
            event.write_text(json.dumps(self.event))
            stage = Path(tmp) / "stage"
            stage.mkdir()
            with patch.object(a, "context"), patch.object(a, "policy", return_value={}), \
                 patch.object(a, "verified_no_release", return_value=True) as proof, \
                 patch.object(a, "candidate", side_effect=Hold("strict candidate")) as candidate, \
                 patch.dict(os.environ, {"GITHUB_EVENT_NAME": "workflow_run",
                                         "GITHUB_SHA": self.source, "GITHUB_EVENT_PATH": str(event)}):
                self.assertIsNone(a.prepare(RUN, stage))
                proof.assert_called_once_with(RUN, self.source, self.event)
                candidate.assert_not_called()
                self.assertEqual(list(stage.iterdir()), [stage / "no-release.json"])
                self.assertEqual(json.loads((stage / "no-release.json").read_bytes()),
                                 {"schema": 1, "outcome": "verified-no-release-reconciliation",
                                  "source": self.source, "run_id": RUN})
                proof.reset_mock()
                with patch.dict(os.environ, {"GITHUB_EVENT_NAME": "workflow_dispatch"}):
                    with self.assertRaisesRegex(Hold, "strict candidate"):
                        a.prepare(RUN, stage)
                proof.assert_not_called()

    def test_workflow_gates_all_downstream_jobs(self):
        src = (a.ROOT / a.WORKFLOW).read_text()
        for job in ("preflight", "reserve", "delivery", "finalize"):
            block = re.split(r"\n  [a-z][a-z-]*:\n", src.split(f"  {job}:\n", 1)[1], maxsplit=1)[0]
            self.assertIn("if: needs.admit.outputs.candidate != ''", block)
        self.assertIn('"$stage/no-release.json" >/dev/null', src)
        self.assertIn('test "$GITHUB_EVENT_NAME" = workflow_run', src)


if __name__ == "__main__":
    unittest.main()
