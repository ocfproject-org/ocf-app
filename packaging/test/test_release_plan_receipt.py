# SPDX-License-Identifier: Apache-2.0
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from desktop_promotion import missing_assets, ownership_marker
from release_plan_receipt import frozen_plan

TAG = "v0.1.0-alpha.139"
SOURCE, ORIGINAL, LATE = ("a" * 40, "b" * 40, "c" * 40)
WIN = "ocf-preview_0.1.0-alpha.139_windows-x64.zip"
LIN = "ocf-preview_0.1.0-alpha.139_linux_amd64.deb"
DIGEST = "sha256:" + "1" * 64


def render(previous):
    fragments = "N and N+1" if previous == ORIGINAL else "N+1"
    return fragments.encode(), ("history: " + fragments).encode()


class FrozenReleasePlanTest(unittest.TestCase):
    def test_windows_first_late_linux_baseline_and_missing_asset_retry(self):
        previous, marker = frozen_plan(TAG, SOURCE, None, lambda: ORIGINAL, render)
        self.assertEqual(previous, ORIGINAL)
        self.assertNotEqual(render(ORIGINAL), render(LATE))
        body = f"Release notes\n{marker}\n{ownership_marker(SOURCE)}"
        again = frozen_plan(TAG, SOURCE, body, lambda: LATE, render)
        self.assertEqual(again, (ORIGINAL, marker))
        release = dict(tag_name=TAG, prerelease=True, body=body,
                       assets=[dict(name=WIN, digest=DIGEST, state="uploaded")])
        self.assertEqual(missing_assets(release, TAG, SOURCE, {WIN: DIGEST, LIN: DIGEST}),
                         [LIN])

    def test_stale_mismatched_duplicate_or_manual_receipts_fail_closed(self):
        _, marker = frozen_plan(TAG, SOURCE, None, lambda: ORIGINAL, render)
        for body in ("", "hand published", marker + "\n" + marker,
                     marker.replace(SOURCE, LATE), marker.replace(TAG, "v0.1.0-alpha.140")):
            with self.subTest(body=body), self.assertRaises(ValueError):
                frozen_plan(TAG, SOURCE, body, lambda: ORIGINAL, render)
        with self.assertRaisesRegex(ValueError, "no longer match"):
            frozen_plan(TAG, SOURCE, marker, lambda: ORIGINAL, lambda _prev: (b"change", b"notes"))


class DraftReservationTest(unittest.TestCase):
    def test_reserve_once_then_reuse_older_plan_on_partial_retry(self):
        from reserve_release_plan import reserve

        records = []
        creates = []

        def create(tag, body):
            creates.append(tag)
            created = dict(id=922, tag_name=tag, prerelease=True, body=body,
                           draft=True, assets=[])
            records.append(created)
            return created

        def find(tag):
            return [record for record in records if record["tag_name"] == tag]

        self.assertEqual(reserve(SOURCE, TAG, lambda: ORIGINAL, render, find, create)[0],
                         ORIGINAL)
        records[0]["draft"] = False
        records[0]["assets"].append(dict(name=WIN, digest=DIGEST, state="uploaded"))
        self.assertEqual(reserve(SOURCE, TAG, lambda: LATE, render, find, create)[0],
                         ORIGINAL)
        self.assertEqual(creates, [TAG])
        self.assertEqual([asset["name"] for asset in records[0]["assets"]], [WIN])

    def test_lagging_release_list_does_not_discard_created_draft(self):
        from reserve_release_plan import reserve

        lookups = []

        def find(tag):
            lookups.append(tag)
            return []

        def create(tag, body):
            return dict(id=923, tag_name=tag, prerelease=True, body=body,
                        draft=True, assets=[])

        previous, _, release_id = reserve(SOURCE, TAG, lambda: ORIGINAL, render, find, create)
        self.assertEqual((previous, release_id), (ORIGINAL, 923))
        self.assertEqual(lookups, [TAG])

    def test_notes_tampering_with_untouched_receipt_fails_closed(self):
        from reserve_release_plan import reserve

        records = []

        def create(tag, body):
            created = dict(id=922, tag_name=tag, prerelease=True, body=body,
                           draft=True, assets=[])
            records.append(created)
            return created

        def find(_tag):
            return records

        reserve(SOURCE, TAG, lambda: ORIGINAL, render, find, create)
        records[0]["body"] = records[0]["body"].replace("N and N+1", "different visible notes")
        with self.assertRaisesRegex(ValueError, "body differs"):
            reserve(SOURCE, TAG, lambda: LATE, render, find,
                    lambda *_: self.fail("Must not overwrite changed notes"))

    def test_foreign_or_duplicate_release_never_creates(self):
        from reserve_release_plan import reserve

        entry = dict(tag_name=TAG, prerelease=True, body="A hand-published release")
        for records in ([entry], [entry, entry]):
            with self.assertRaises(ValueError):
                reserve(SOURCE, TAG, lambda: ORIGINAL, render, lambda _tag: records,
                        lambda *_: self.fail("Can't replace an existing release"))

    def test_snapshot_replays_after_late_history_without_resampling(self):
        from reserve_release_plan import reserve

        records = []
        receipts = []
        bodies = []
        late_calls = []

        def create(tag, body):
            record = dict(id=925, tag_name=tag, prerelease=True, body=body, draft=True)
            records.append(record)
            return record

        def add_history(bundled):
            late_calls.append(1)
            return bundled + b"\nHistorical chapter"

        args = (SOURCE, TAG)
        first = reserve(*args, lambda: ORIGINAL, render, lambda _: records, create,
                        add_history=add_history, receive_bundled=receipts.append,
                        receive_body=bodies.append)
        second = reserve(*args, lambda: LATE, render, lambda _: records,
                         lambda *_: self.fail("Cannot recreate the release"),
                         add_history=lambda _: self.fail("Cannot resample public history"),
                         receive_bundled=receipts.append, receive_body=bodies.append)
        self.assertEqual(first, second)
        self.assertEqual(late_calls, [1])
        self.assertIn(b"ocf-bundled-changelog:v1", bodies[0])
        self.assertEqual(bodies, [records[0]["body"].encode()] * 2)
        self.assertEqual(receipts, [b"history: N and N+1\nHistorical chapter"] * 2)
