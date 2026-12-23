# SPDX-License-Identifier: Apache-2.0
import copy
import hashlib
from importlib import import_module
from pathlib import Path
import sys
import unittest

PACKAGING = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PACKAGING))
from bundled_history_snapshot import PREFIX as SNAPSHOT, freeze_bundled_changelog
from desktop_promotion import ownership_marker
from release_plan_receipt import PREFIX, frozen_plan

replay = import_module("replay-preview-release").replay


class ReplayPreviewReleaseTest(unittest.TestCase):
    tag = "v0.1.0-alpha.228"
    source = "a" * 40
    previous = "b" * 40
    newer_baseline = "c" * 40
    public = b"Exact public notes\n"
    bundled = b"Exact preserved bundled history\n"

    def setUp(self):
        self.ref = {"ref": f"refs/tags/{self.tag}",
                    "object": {"type": "commit", "sha": self.source}}
        _, self.plan = frozen_plan(
            self.tag, self.source, None, lambda: self.previous,
            lambda _: (self.public, self.bundled),
        )
        self.snapshot = freeze_bundled_changelog(self.bundled, self.plan)
        self.body = "\n".join((ownership_marker(self.source), self.plan, self.snapshot))
        self.release = {"id": 8, "tag_name": self.tag, "target_commitish": self.source,
                        "published_at": "2026-12-19T22:55:52Z", "draft": False,
                        "prerelease": True, "body": self.body}

    def invoke(self, *, releases=None, tag=None, history=None, public=None,
               release_id=None, body_sha256=None):
        return replay(
            self.tag, self.source, self.ref if tag is None else tag,
            [self.release] if releases is None else releases,
            [self.source, self.newer_baseline, self.previous] if history is None else history,
            lambda previous: (self.public if public is None else public)
            if previous == self.previous else b"Wrong baseline",
            release_id=release_id, body_sha256=body_sha256,
        )

    def test_preserves_frozen_prior_over_newer_release_and_exact_bytes(self):
        self.assertEqual(self.invoke(), (self.previous, self.bundled, self.public))

    def test_missing_and_duplicate_release(self):
        for entries in ([], [self.release, self.release]):
            with self.subTest(entries=len(entries)), self.assertRaisesRegex(ValueError, "exactly one"):
                self.invoke(releases=entries)

    def test_rejects_draft_or_not_final(self):
        for field, invalid in (("draft", True), ("published_at", None), ("id", 0),
                               ("target_commitish", self.previous), ("prerelease", False)):
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "final"):
                self.invoke(releases=[{**self.release, field: invalid}])

    def draft_receipt(self, body=None):
        body = self.body if body is None else body
        draft = {**self.release, "draft": True, "published_at": None, "body": body}
        return draft, hashlib.sha256(body.encode()).hexdigest()

    def test_authenticated_final_draft_replays_without_published_date(self):
        draft, digest = self.draft_receipt()
        self.assertEqual(
            self.invoke(releases=[draft], release_id=draft["id"], body_sha256=digest),
            (self.previous, self.bundled, self.public),
        )

    def test_draft_requires_exact_id_and_independently_frozen_body(self):
        draft, digest = self.draft_receipt()
        for pin, message in (
            ({}, "pinned final"),
            ({"release_id": draft["id"]}, "both an exact"),
            ({"body_sha256": digest}, "both an exact"),
            ({"release_id": draft["id"] + 1, "body_sha256": digest}, "Release ID"),
            ({"release_id": draft["id"], "body_sha256": "e" * 64}, "body does not match"),
        ):
            with self.subTest(pin=pin), self.assertRaisesRegex(ValueError, message):
                self.invoke(releases=[draft], **pin)

    def test_pinned_draft_does_not_bypass_ownership_plan_or_snapshot(self):
        for partial, message in (
            (self.body.replace(ownership_marker(self.source), ""), "ownership marker"),
            (self.body.replace(self.plan, ""), "matching frozen plan"),
            (self.body.replace(self.plan, self.plan + "\n" + self.plan), "matching frozen plan"),
            (self.body.replace(self.snapshot, ""), "bounded bundled changelog"),
            (self.body.replace(self.snapshot, f"{SNAPSHOT} !!! -->"), "Malformed bundled"),
        ):
            draft, digest = self.draft_receipt(partial)
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                self.invoke(releases=[draft], release_id=draft["id"], body_sha256=digest)
        draft, digest = self.draft_receipt()
        wrong_tag = {**self.ref, "object": {"type": "commit", "sha": self.previous}}
        with self.assertRaisesRegex(ValueError, "Preview tag"):
            self.invoke(releases=[draft], tag=wrong_tag, release_id=draft["id"], body_sha256=digest)

    def test_wrong_ref_or_ref_commit(self):
        wrong_ref = {**self.ref, "ref": "refs/heads/main"}
        wrong_commit = copy.deepcopy(self.ref)
        wrong_commit["object"]["sha"] = self.previous
        wrong_type = copy.deepcopy(self.ref)
        wrong_type["object"]["type"] = "tag"
        for tag in (wrong_ref, wrong_commit, wrong_type):
            with self.subTest(tag=tag), self.assertRaisesRegex(ValueError, "Preview tag"):
                self.invoke(tag=tag)

    def test_missing_duplicate_or_wrong_source_plan(self):
        owner = ownership_marker(self.source)
        for extra in ("", self.plan + "\n" + self.plan, self.plan.replace(self.source, "f" * 40)):
            body = "\n".join((owner, extra, self.snapshot))
            with self.subTest(extra=extra), self.assertRaisesRegex(ValueError, "matching frozen plan"):
                self.invoke(releases=[{**self.release, "body": body}])

    def test_duplicate_ownership(self):
        with self.assertRaisesRegex(ValueError, "ownership marker"):
            self.invoke(releases=[{**self.release, "body": self.body + "\n" + ownership_marker(self.source)}])

    def test_wrong_previous_or_public_bytes(self):
        with self.assertRaisesRegex(ValueError, "older first-parent"):
            self.invoke(history=[self.source, self.newer_baseline])
        with self.assertRaisesRegex(ValueError, "public notes"):
            self.invoke(public=b"Bad public notes")

    def test_missing_duplicate_malformed_or_wrong_snapshot(self):
        owner = ownership_marker(self.source)
        other_bundled = b"Different APK notes\n"
        _, other_plan = frozen_plan(
            self.tag, self.source, None, lambda: self.previous,
            lambda _: (self.public, other_bundled),
        )
        scenarios = (
            ("", "bounded bundled changelog"),
            (self.snapshot + "\n" + self.snapshot, "bounded bundled changelog"),
            (f"{SNAPSHOT} !!! -->", "Malformed bundled"),
            (freeze_bundled_changelog(other_bundled, other_plan), "match frozen plan"),
        )
        for snapshot, message in scenarios:
            body = "\n".join((owner, self.plan, snapshot))
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                self.invoke(releases=[{**self.release, "body": body}])

    def test_reject_valid_digest_only_replaced_by_incorrect_receipt(self):
        bad = self.plan.replace(hashlib.sha256(self.bundled).hexdigest(), "0" * 64)
        self.assertTrue(bad.startswith(PREFIX))
        with self.assertRaisesRegex(ValueError, "match frozen plan"):
            self.invoke(releases=[{**self.release, "body": self.body.replace(self.plan, bad)}])


if __name__ == "__main__":
    unittest.main()
