# SPDX-License-Identifier: Apache-2.0
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from desktop_promotion import missing_assets, ownership_marker, tag_for_main_push

SOURCE = "1" * 40
VERSION = "0.1.0-alpha.139"
TAG = "v" + VERSION
ENV = dict(GITHUB_ACTIONS="true", GITHUB_REPOSITORY="ocfproject-org/ocf-app",
           GITHUB_REF="refs/heads/main", GITHUB_EVENT_NAME="push", GITHUB_SHA=SOURCE)
OBJ = dict(type="commit", sha=SOURCE)
DIGEST = "sha256:" + "2" * 64
PACKAGE, RECEIPT = ("ocf-preview_0.1.0-alpha.139_linux_amd64.deb", "SHA256SUMS-linux.txt")


def release(*assets):
    return dict(tag_name=TAG, prerelease=True, body=ownership_marker(SOURCE), assets=assets)


def asset(name, **overrides):
    return dict(dict(name=name, state="uploaded", digest=DIGEST), **overrides)


class DesktopPromotionTest(unittest.TestCase):
    def test_exact_main_push(self):
        self.assertEqual(tag_for_main_push(ENV, SOURCE, VERSION, OBJ), TAG)

    def test_rehearsal_fork_and_manual_replay_rejected(self):
        for override in ({"GITHUB_REF": "refs/heads/feat/automatic-release-train"},
                         {"GITHUB_REPOSITORY": "fork/ocf-app"},
                         {"GITHUB_EVENT_NAME": "workflow_dispatch"},
                         {"GITHUB_SHA": "3" * 40}):
            with self.subTest(override=override), self.assertRaises(ValueError):
                tag_for_main_push(dict(ENV, **override), SOURCE, VERSION, OBJ)

    def test_moved_or_annotated_tag_rejected(self):
        for obj in (dict(OBJ, sha="3" * 40), dict(OBJ, type="tag")):
            with self.assertRaises(ValueError):
                tag_for_main_push(ENV, SOURCE, VERSION, obj)

    def test_resume_partial_upload_and_skip_complete_pair(self):
        expected = {PACKAGE: DIGEST, RECEIPT: DIGEST}
        self.assertEqual(missing_assets(release(asset(PACKAGE)), TAG, SOURCE, expected), [RECEIPT])
        self.assertEqual(missing_assets(release(asset(PACKAGE), asset(RECEIPT)),
                                        TAG, SOURCE, expected), [])

    def test_collision_duplicate_incomplete_and_invalid_digest_rejected(self):
        for assets in ([asset(PACKAGE, digest=None)], [asset(PACKAGE, state="starter")],
                       [asset(PACKAGE), asset(PACKAGE)]):
            with self.assertRaises(ValueError):
                missing_assets(release(*assets), TAG, SOURCE, {PACKAGE: DIGEST})
        with self.assertRaises(ValueError):
            missing_assets(release(), TAG, SOURCE, {PACKAGE: DIGEST[7:]})

    def test_foreign_and_stable_release_rejected(self):
        for values in ({"body": "Hand-published"}, {"prerelease": False},
                       {"tag_name": "v0.1.0-alpha.138"}):
            with self.assertRaises(ValueError):
                missing_assets(dict(release(), **values), TAG, SOURCE, {PACKAGE: DIGEST})
