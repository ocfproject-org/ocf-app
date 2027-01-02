# SPDX-License-Identifier: Apache-2.0
"""Deterministic chronology and exact history regressions; no provider or signer."""
import hashlib
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from bundled_history_snapshot import freeze_bundled_changelog
from desktop_promotion import ownership_marker
from public_release_history import insert_public_history
from release_order import (Pending, Snapshot, allow_first_publication, freeze_admission,
                           frozen_chapters, original_run, older_publication_settled,
                           tag_rows, release_rows, verify_public_history, wait_before_freeze)

# Exact public source identities for the .318-.321 concurrency regression.
# Synthetic notes model their chronology; actual public receipt replay is read-only.
SOURCES = {
    317: "1e447e2bb8e98f9b34e63195d70bde1e5f4bdff3",
    318: "2c5319be0e70acd1de740a129069c76684df7f7a",
    319: "679ce47e18c449c6bc3e0eee71182bf76dc25bf2",
    320: "31d448f37bd7fd00c0eaf15d9ab9b7600ef7be68",
    321: "64920cd66a32473d829285663ccfe1f45f999348",
    322: "f" * 40,
}
RUNS = {318: 52067202591, 319: 52067224488, 320: 52067714806, 321: 52067777462}
TAG = lambda n: f"v0.1.0-alpha.{n}"
VERSION = lambda n: TAG(n)[1:]


def chapter(n):
    return f"## {VERSION(n)} — public prerelease\n\nTest release.\n\nFixes\n\n- Verified correction {n}.\n"


def release(n, *, draft=False, history=()):
    source, prior = SOURCES[n], SOURCES.get(n - 1, "a" * 40)
    notes = (f"# OCF App {VERSION(n)}\n\nTest release.\n\n## Fixes\n\n"
             f"- Verified correction {n}.\n"
             f"\nSource: {source}\nPrevious release source: {prior}\n")
    bundled = "\n".join(chapter(i) for i in (n, *history)).encode()
    marker = (f"<!-- ocf-release-plan:v1 {TAG(n)} {source} {prior} "
              f"{hashlib.sha256(notes.encode()).hexdigest()} {hashlib.sha256(bundled).hexdigest()} -->")
    body = notes + "\n" + ownership_marker(source) + "\n" + marker + "\n"
    body += freeze_bundled_changelog(bundled, marker) + "\n"
    return {"id": n, "tag_name": TAG(n), "draft": draft, "prerelease": True,
            "published_at": None if draft else "2026-12-27T06:00:00Z", "body": body}


def state(n, *, tags=(317, 318, 319, 320, 321), published=(), drafts=()):
    rows = [release(i) for i in published] + [release(i, draft=True) for i in drafts]
    return Snapshot(SOURCES[n], TAG(n), {TAG(i): SOURCES[i] for i in tags},
                    {r["tag_name"]: r for r in rows}, list(reversed(SOURCES.values())))


def run(n, status="completed", conclusion="failure", attempt=1):
    return {"id": RUNS[n], "status": status, "conclusion": conclusion,
            "run_attempt": attempt, "path": ".github/workflows/app-release-candidates.yml",
            "event": "push", "head_branch": "main", "head_sha": SOURCES[n],
            "repository": {"id": 1481042039}, "head_repository": {"id": 1481042039}}


def jobs(conclusion):
    return [{"total_count": 1, "jobs": [{"id": 99, "name":
            "Publish only verified desktop installers from main", "conclusion": conclusion}]}]


class ReleaseOrderTests(unittest.TestCase):
    def test_actual_318_319_320_delayed_publication_regression(self):
        # .321 froze with .317 visible; all three earlier chapters published
        # later. The frozen existing .321 remains immutable and the guard holds.
        final = state(321, published=(317, 318, 319, 320))
        old = release(321, history=(317,))
        self.assertEqual(frozen_chapters(final, old),
                         ([VERSION(320), VERSION(319), VERSION(318)], []))
        with self.assertRaisesRegex(ValueError, "Frozen release history differs"):
            verify_public_history(final, old)
        # A new ordered freeze selects the settled actual earlier notes only.
        newer = release(321, history=(320, 319, 318, 317))
        self.assertEqual(frozen_chapters(final, newer), ([], []))
        verify_public_history(final, newer)
        self.assertEqual(old, release(321, history=(317,)))  # no in-place re-freeze

    def test_newest_waits_until_all_reserved_older_original_runs_settle(self):
        pending = state(321, published=(317,), drafts=(318, 319, 320))
        with patch("release_order.original_run", return_value=run(318, "in_progress", None)):
            self.assertFalse(freeze_admission(pending, 1))
        # First two publications already visible, final earlier run active.
        pending = state(321, published=(317, 318, 319), drafts=(320,))
        with patch("release_order.original_run", return_value=run(320, "queued", None)):
            self.assertFalse(freeze_admission(pending, 1))
        settled = state(321, published=(317, 318, 319, 320))
        with patch("release_order.original_run", side_effect=AssertionError("already public")):
            self.assertTrue(freeze_admission(settled, 1))

    def test_terminal_failed_older_gap_remains_a_gap(self):
        s = state(321, published=(317, 318, 319), drafts=(320,))
        def api(path, *, paginate=False):
            if path.startswith("actions/runs/"):
                return jobs("failure")
            self.assertEqual(path, "releases/320")
            return s.releases[TAG(320)]
        with patch("release_order.original_run", return_value=run(320)), patch("release_order.gh", side_effect=api):
            self.assertTrue(freeze_admission(s, 1))
        self.assertNotIn(VERSION(320), [e.version for e in s.older_public()])

    def test_terminal_success_or_successful_publish_job_waits_for_actual_public_receipt(self):
        s = state(321, published=(317, 318, 319), drafts=(320,))
        with patch("release_order.original_run", return_value=run(320, conclusion="success")):
            self.assertFalse(older_publication_settled(s))
        with patch("release_order.original_run", return_value=run(320)), patch("release_order.gh", return_value=jobs("success")):
            self.assertFalse(older_publication_settled(s))

    def test_prior_attempt_success_is_not_erased_by_failed_retry(self):
        s = state(321, published=(317, 318, 319), drafts=(320,))
        def api(path, *, paginate=False):
            self.assertIn("/attempts/1/", path)
            return jobs("success")
        with patch("release_order.original_run", return_value=run(320, attempt=2)), patch("release_order.gh", side_effect=api):
            self.assertFalse(older_publication_settled(s))

    def test_direct_draft_read_public_but_aggregate_lag_is_pending(self):
        s = state(321, published=(317, 318, 319), drafts=(320,))
        def api(path, *, paginate=False):
            return jobs("failure") if path.startswith("actions/runs/") else release(320)
        with patch("release_order.original_run", return_value=run(320)), patch("release_order.gh", side_effect=api):
            self.assertFalse(older_publication_settled(s))

    def test_late_original_or_retry_cannot_reserve_older_draft(self):
        later = state(318, published=(317,), tags=(317, 318, 319, 320, 321))
        for attempt in (1, 2):
            with self.assertRaisesRegex(ValueError, "newer reserved main tag"):
                freeze_admission(later, attempt)
        retry = state(318, published=(317,), drafts=(318,))
        with self.assertRaisesRegex(ValueError, "newer reserved main tag"):
            freeze_admission(retry, 2)
        # Original already-frozen desktop build can finish before higher freeze.
        self.assertTrue(freeze_admission(retry, 1))

    def test_older_success_or_failure_cannot_publish_after_higher_frozen(self):
        for higher_public in (False, True):
            s = state(318, published=(317, 321) if higher_public else (317,),
                      drafts=(318,) if higher_public else (318, 321))
            oldest = release(318, draft=True, history=(317,))
            s.releases[TAG(318)] = oldest
            for attempt in (1, 2, 3):
                with self.assertRaisesRegex(ValueError, "newer exact release is already frozen"):
                    allow_first_publication(s, oldest, attempt)
        # A later reservation waiting for the first original is not a freeze.
        earlier = state(318, published=(317,), drafts=(318,))
        earlier.releases[TAG(318)] = release(318, draft=True, history=(317,))
        allow_first_publication(earlier, earlier.releases[TAG(318)], 1)
        with self.assertRaisesRegex(ValueError, "newer reserved release"):
            allow_first_publication(earlier, release(318, draft=True, history=(317,)), 2)

    def test_already_public_asset_append_never_revises_history(self):
        s = state(318, published=(317, 318, 321))
        row = s.releases[TAG(318)]
        self.assertTrue(freeze_admission(s, 2))
        self.assertIsNone(allow_first_publication(s, row, 2))
        self.assertEqual(row, s.releases[TAG(318)])

    def test_first_publication_holds_missing_prior_history_even_without_newer_tag(self):
        s = state(321, published=(317, 318, 319, 320), drafts=(321,))
        s.releases[TAG(321)] = release(321, draft=True, history=(317,))
        with self.assertRaisesRegex(ValueError, "Frozen release history differs"):
            allow_first_publication(s, s.releases[TAG(321)], 1)
        s.releases[TAG(321)] = release(321, draft=True, history=(320, 319, 318, 317))
        allow_first_publication(s, s.releases[TAG(321)], 1)

    def test_exact_tag_inventory_no_missing_duplicate_or_wrong_object(self):
        ref = f"refs/tags/{TAG(321)}"
        row = {"ref": ref, "object": {"type": "commit", "sha": SOURCES[321]}}
        wire = f"{SOURCES[321]}\t{ref}"
        self.assertEqual(tag_rows([[row]], wire), {TAG(321): SOURCES[321]})
        with self.assertRaises(Pending):
            tag_rows([[row]], "")
        with self.assertRaises(ValueError):
            tag_rows([[row], [row]], wire)
        with self.assertRaises(ValueError):
            tag_rows([[{**row, "object": {"type": "tag", "sha": SOURCES[321]}}]], wire)
        with self.assertRaises(Pending):
            release_rows([[release(321)], [release(321)]], {TAG(321): SOURCES[321]})

    def test_original_run_unique_full_identity_and_pagination(self):
        exact = run(320)
        with patch("release_order.gh", return_value=[{"total_count": 1, "workflow_runs": [exact]}]):
            self.assertEqual(original_run(SOURCES[320]), exact)
        for malformed in ({**exact, "head_sha": "a" * 40}, {**exact, "event": "workflow_dispatch"},
                          {**exact, "head_repository": {"id": 1}}):
            with patch("release_order.gh", return_value=[{"total_count": 1, "workflow_runs": [malformed]}]):
                with self.assertRaises(ValueError):
                    original_run(SOURCES[320])
        with patch("release_order.gh", return_value=[{"total_count": 1, "workflow_runs": []}]):
            with self.assertRaises(Pending):
                original_run(SOURCES[320])

    def test_wait_is_bounded_and_no_stale_metadata_pass(self):
        s = state(321, published=(317, 318, 319, 320))
        with patch("release_order.snapshot", side_effect=(Pending("moving"), s)):
            self.assertEqual(wait_before_freeze(SOURCES[321], TAG(321), 1,
                                               monotonic=lambda: 0, sleep=lambda _: None), s)
        with patch("release_order.snapshot", side_effect=Pending("moving")):
            times = iter((0, 0, 2100, 2100))
            with self.assertRaisesRegex(ValueError, "Timed out"):
                wait_before_freeze(SOURCES[321], TAG(321), 1,
                                   monotonic=lambda: next(times), sleep=lambda _: None)

    def test_workflow_does_not_cancel_newest_or_mutate_existing_play_writer(self):
        root = Path(__file__).resolve().parents[2]
        text = (root / ".github/workflows/app-release-candidates.yml").read_text()
        self.assertIn('paths-ignore: ["CHANGELOG.md"]', text)
        self.assertNotIn("ocf-ordinary-main-release-order", text)
        self.assertIn("public-history-complete:", text)
        part = text.split("  public-history-complete:\n", 1)[1]
        self.assertIn("needs: [plan, freeze-plan, publish-desktop]", part)
        condition=next(line for line in part.splitlines() if line.startswith('    if:'))
        self.assertIn('!cancelled()',condition) # explicit status avoids inherited skipped-ancestor success()
        for prerequisite in ('plan','freeze-plan','publish-desktop'):
            self.assertIn(f"needs.{prerequisite}.result == 'success'",condition)
        self.assertIn("needs.plan.outputs.changelog-only != 'true'",condition)
        self.assertIn("github.ref == 'refs/heads/main'",condition)
        self.assertIn('github.ref_protected',condition)
        self.assertNotIn('always()',condition)
        self.assertIn("contents: read", part)
        self.assertNotIn("contents: write", part)
        self.assertNotIn("id-token:", part)
        self.assertNotIn("secrets.", part)
        freeze = (root / "packaging/reserve_release_plan.py").read_text()
        self.assertLess(freeze.index("ordered = wait_before_freeze"), freeze.index("previous, marker, release_id = reserve("))
        publish = (root / "packaging/publish_verified_desktop.py").read_text()
        self.assertLess(publish.index("wait_first_publication(args.source"), publish.index('gh("--method", "PATCH"'))


class GitHubOutputStreamTest(unittest.TestCase):
    def test_wait_and_fetch_diagnostics_never_enter_github_outputs(self):
        """Reproduce an older-release wait with the real stdout receipt path."""
        import contextlib
        import hashlib
        import io
        import json
        import os
        import tempfile
        from types import SimpleNamespace
        from unittest.mock import patch
        import sys
        import release_order
        import reserve_release_plan as plan

        candidate_tag = TAG(318)
        candidate_source, previous_source = SOURCES[318], SOURCES[317]
        version = candidate_tag[1:]
        ordered = SimpleNamespace(releases={}, older_public=lambda: [],
                                  tag=candidate_tag, inapp_window=False)
        expected_bundled = f"## {version} — public prerelease\n\nTest release.\n\nFixes\n\n- Verified fix.\n"
        env = {"GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": "ocfproject-org/ocf-app",
               "GITHUB_REF": "refs/heads/main", "GITHUB_EVENT_NAME": "push",
               "GITHUB_SHA": candidate_source, "GITHUB_RUN_ATTEMPT": "1"}
        stdout, stderr = io.StringIO(), io.StringIO()

        def wait(source, tag, attempt):
            return release_order.wait_before_freeze(source, tag, attempt,
                                                    monotonic=lambda: 0,
                                                    sleep=lambda _: None)

        def gh(*args):
            if args[0] == "api" and args[1] == "--method":
                self.assertEqual(args[2], "POST")
                body = next(arg.removeprefix("body=") for arg in args if arg.startswith("body="))
                return json.dumps(dict(id=926, tag_name=candidate_tag, prerelease=True, body=body,
                                       draft=True, assets=[]))
            return json.dumps({"object": {"type": "commit", "sha": candidate_source}})

        def fetch(args, *, check, stdout=None):
            self.assertEqual(args, ["git", "fetch", "--tags", "origin"])
            self.assertTrue(check)
            # Even if a fetch implementation emits a diagnostic on stdout,
            # the wrapper must redirect it to human-readable stderr.
            print("fetch diagnostic", file=stdout)

        def render_notes(_repo, _previous, _source, _version, *, bundled=False):
            return expected_bundled if bundled else "Reviewed public notes\n"
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "bundled.md"
            argv = ["reserve_release_plan.py", "--source", candidate_source, "--version", version,
                    "--previous", previous_source, "--github-outputs", "--bundled-output", str(output)]
            with patch.dict(os.environ, env, clear=True), patch.object(sys, "argv", argv), \
                 patch.object(plan, "wait_before_freeze", side_effect=wait), \
                 patch.object(release_order, "snapshot", return_value=ordered), \
                 patch.object(release_order, "freeze_admission", side_effect=(False, True)), \
                 patch.object(plan, "gh", side_effect=gh), \
                 patch.object(plan.notes, "render", side_effect=render_notes), \
                 patch.object(plan.planner, "published_baseline", return_value=previous_source), \
                 patch.object(plan.subprocess, "run", side_effect=fetch), \
                 contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
                plan.main()
            self.assertEqual(output.read_text(), expected_bundled)

        fields = {}
        for line in stdout.getvalue().splitlines():
            self.assertIn("=", line, "GitHub output parser requires a key=value receipt")
            name, value = line.split("=", 1)
            self.assertNotIn(name, fields)
            fields[name] = value
        self.assertEqual(set(fields), {"previous", "release-id", "body-sha256",
                                       "bundled-sha256", "bundled-plan", "bundled-snapshot"})
        self.assertEqual(fields["previous"], previous_source)
        self.assertEqual(fields["release-id"], "926")
        self.assertEqual(fields["bundled-sha256"], hashlib.sha256(expected_bundled.encode()).hexdigest())
        self.assertIn("Waiting for exact older release publication or terminal gap", stderr.getvalue())
        self.assertIn("fetch diagnostic", stderr.getvalue())
        self.assertNotIn("Waiting for", stdout.getvalue())
        self.assertNotIn("fetch diagnostic", stdout.getvalue())


if __name__ == "__main__":
    unittest.main()
