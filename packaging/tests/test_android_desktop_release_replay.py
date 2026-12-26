# SPDX-License-Identifier: Apache-2.0
"""Exact nonpublishing desktop replay guard; runs in the existing policy suite."""
import copy
import hashlib
import importlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

PACKAGING = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PACKAGING))
from bundled_history_snapshot import freeze_bundled_changelog
from desktop_promotion import ownership_marker
from release_plan_receipt import frozen_plan

replay = importlib.import_module("desktop-release-replay")
WORKFLOW = PACKAGING.parent / ".github/workflows/app-release-candidates.yml"


class DesktopReplayTest(unittest.TestCase):
    tag = "v0.1.0-alpha.288"
    source, previous = "a" * 40, "b" * 40
    public, bundled = b"Exact public notes\n", b"Exact frozen bundled notes\n"

    def setUp(self):
        self.ref = {"ref": f"refs/tags/{self.tag}", "object": {"type": "commit", "sha": self.source}}
        _, self.plan = frozen_plan(self.tag, self.source, None, lambda: self.previous,
                                   lambda _: (self.public, self.bundled))
        self.snapshot = freeze_bundled_changelog(self.bundled, self.plan)
        v = self.tag[1:]
        assets = [{"name": n, "id": i, "state": "uploaded", "size": 100,
                   "digest": "sha256:" + "e" * 64} for i, n in enumerate((
            f"ocf-preview_{v}_linux_amd64.deb", f"ocf-preview_{v}_windows-x64.zip",
            "SHA256SUMS-linux.txt", "SHA256SUMS-windows.txt"), 1)]
        self.release = {"id": 1, "tag_name": self.tag, "target_commitish": self.source,
                        "draft": False, "prerelease": True, "published_at": "2026-12-26T00:00:00Z",
                        "body": "\n".join((ownership_marker(self.source), self.plan, self.snapshot)),
                        "assets": assets}

    def invoke(self, release=None, ref=None, history=None):
        return replay.verify_desktop_release(self.tag, self.source, self.ref if ref is None else ref,
                      [self.release if release is None else release],
                      [self.source, "c" * 40, self.previous] if history is None else history,
                      lambda prev: self.public if prev == self.previous else b"wrong baseline")

    def test_exact_two_public_pairs_and_frozen_previous(self):
        self.assertEqual(self.invoke(), {"previous": self.previous,
                         "bundled-sha256": hashlib.sha256(self.bundled).hexdigest(),
                         "bundled-plan": self.plan, "bundled-snapshot": self.snapshot})

    def test_missing_duplicate_malformed_or_unuploaded_desktop_asset(self):
        for mutation in (lambda a: a.pop(), lambda a: a.append(a[0]),
                         lambda a: a[0].update(id=a[1]["id"]), lambda a: a[0].update(digest=None),
                         lambda a: a[0].update(state="new"), lambda a: a[0].update(size=0)):
            release = copy.deepcopy(self.release)
            mutation(release["assets"])
            with self.assertRaisesRegex(ValueError, "missing or ambiguous"):
                self.invoke(release)

    def test_draft_moved_tag_incomplete_snapshot_fail(self):
        for release in ({**self.release, "draft": True, "published_at": None},
                        {**self.release, "body": self.release["body"].replace(self.snapshot, "")}):
            with self.assertRaises(ValueError): self.invoke(release)
        with self.assertRaises(ValueError):
            self.invoke(ref={**self.ref, "object": {"type": "commit", "sha": self.previous}})
        with self.assertRaises(ValueError): self.invoke(history=[self.source])

    def test_missing_source_capability_helper_and_pins_fail_closed(self):
        import json
        with tempfile.TemporaryDirectory() as tmp:
            repo=Path(tmp); pkg=repo/"packaging"; pkg.mkdir()
            cap=pkg/"ordinary-release-capabilities.json"
            cap.write_text(json.dumps({"schema": 1, "desktop_regular_locale": "es-pt-BR-fr-v2", "linux_renderer": "measured-v1"}))
            def git(command, **kwargs):
                if "status" in command: return ""
                if "rev-list" in command: return self.source + "\n" + self.previous
                return self.source
            with patch.object(replay.subprocess, "check_output", side_effect=git):
                with self.assertRaisesRegex(ValueError, "required exact ordinary"):
                    replay.exact_source(repo,self.source,self.tag)
                for name in ("prepare-linux-projectm.sh","check-linux-measured-engine.sh","rehearse-linux-prerelease.sh","build-windows-preview.ps1","with-ordinary-desktop-source.py","verify-release-candidate.py","render-github-prerelease-notes.py"):
                    (pkg/name).touch()
                with self.assertRaises(OSError): replay.exact_source(repo,self.source,self.tag)
                seen=[]
                with patch.object(replay.runpy, "run_path", return_value={
                    "load_pins": lambda: {"fixture": True},
                    "receipt": lambda pins, channel, source, version, build: seen.append((pins, channel, source, version, build)),
                }):
                    self.assertEqual(replay.exact_source(repo,self.source,self.tag), [self.source,self.previous])
                self.assertEqual([r[1] for r in seen], ["github-linux-deb", "github-windows-preview"])
                self.assertTrue(all(r[2:]==(self.source,self.tag[1:],288) for r in seen))
                cap.write_text('{}')
                with self.assertRaisesRegex(ValueError,"predates admitted"):
                    replay.exact_source(repo,self.source,self.tag)

    def test_actual_workflow_routes_desktop_only_and_keeps_publish_push_only(self):
        s = WORKFLOW.read_text()
        block = lambda name: re.search(rf"^  {name}:\n(.*?)(?=^  [a-z-]+:|\Z)", s, re.M | re.S)[1]
        notes = block("desktop-replay-notes")
        self.assertIn("github.event_name == 'workflow_dispatch'", notes)
        self.assertIn("contents: read", notes)
        self.assertNotIn("contents: write", notes)
        self.assertIn("desktop-release-replay.py", notes)
        self.assertIn("env -u GH_TOKEN -u GITHUB_TOKEN python3", notes)
        for job in ("linux", "windows", "verify-desktop"):
            body = block(job)
            self.assertIn("desktop-replay-notes", body)
            self.assertIn("REQUIRE_DESKTOP_LOCALES: ${{ needs.plan.outputs.desktop-replay == 'true' ||", body)
            self.assertIn("needs.desktop-replay-notes.outputs.bundled-sha256", body)
            self.assertIn("needs.desktop-replay-notes.result == 'success'", body)
        self.assertIn("needs.plan.outputs.desktop-replay != 'true'", block("android"))
        self.assertIn("test \"$verified\" -eq 2", block("verify-desktop"))
        for job in ("tag", "freeze-plan", "publish-desktop", "windows-setup"):
            self.assertIn("github.event_name == 'push'", block(job))

    def test_actual_shell_guard_rejects_conflicting_modes_before_release_api(self):
        s=WORKFLOW.read_text(); start=s.index('          desktop_replay=false\n'); end=s.index('          if [[ "$GITHUB_REF" !=',start)
        script = "set -euo pipefail\n" + "\n".join(line[10:] for line in s[start:end].splitlines()) + "\nprintf '%s\\n' \"$desktop_replay\""
        with tempfile.TemporaryDirectory() as tmp:
            fake = Path(tmp) / "git"; fake.write_text('#!/bin/sh\nprintf "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\\n"\n'); fake.chmod(0o755)
            env = {**os.environ, "PATH": tmp + os.pathsep + os.environ["PATH"],
                   "DESKTOP_RELEASE_TAG": self.tag, "GITHUB_EVENT_NAME": "workflow_dispatch",
                   "GITHUB_REF": "refs/heads/main", "INPUT_SOURCE": "", "LINUX_DIAGNOSTIC": "false",
                   "ANDROID_PREVIEW": "false", "ANDROID_DRAFT_ID": "", "ANDROID_BODY_SHA": ""}
            run = lambda **mutate: subprocess.run(["bash", "-c", script], env={**env, **mutate}, capture_output=True, text=True)
            self.assertEqual(run().stdout.strip(), "true")
            self.assertEqual(run(DESKTOP_RELEASE_TAG="").stdout.strip(), "false")
            for key, value in (("GITHUB_EVENT_NAME", "push"), ("GITHUB_REF", "refs/heads/fix/release-test"),
                               ("DESKTOP_RELEASE_TAG", "main"), ("INPUT_SOURCE", self.source),
                               ("LINUX_DIAGNOSTIC", "true"), ("ANDROID_PREVIEW", "true"),
                               ("ANDROID_DRAFT_ID", "3"), ("ANDROID_BODY_SHA", "f" * 64)):
                with self.subTest(key=key): self.assertNotEqual(run(**{key: value}).returncode, 0)
