# SPDX-License-Identifier: Apache-2.0
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import publisher as p


class Fixture:
    def __init__(self):
        self.calls = []
        self.existing = [{"track": "alpha", "releases": [{"name": "0.1.0-alpha.288",
                         "versionCodes": ["288"], "status": "completed", "inAppUpdatePriority": 2}]},
                         {"track": "production", "releases": []}]
        self.aabs = [{"versionCode": 288, "sha256": "a" * 64}]
        self.other_apks = []
        self.pending = {}
        self.committed = False
        self.upload_error = False
        self.commit_error = False
        self.wrong_hash = False
        self.stage_drift = False
        self.expected = None
    def insert(self):
        self.calls.append("insert")
        return "edit1"
    def delete(self, edit):
        self.calls.append("delete")
    def tracks(self, edit):
        return copy.deepcopy(self.existing)
    def bundles(self, edit):
        return copy.deepcopy(self.aabs)
    def apks(self, edit):
        return copy.deepcopy(self.other_apks)
    def lifecycle(self, track):
        if track in self.pending:
            return self.pending[track]
        if track == "alpha":
            return [{"track": track,
                     "activeArtifacts": [{"versionCode": 289 if self.committed else 288}],
                     "releaseLifecycleState": p.PUB}]
        return []
    def upload(self, edit, path):
        self.calls.append("upload")
        if self.upload_error:
            raise p.Hold("Uncertain response")
        return {"versionCode": 289, "sha256": "0" * 64 if self.wrong_hash else p.sha_file(path)}
    def set_track(self, edit, doc):
        self.calls.append("set_track")
        self.expected = copy.deepcopy(doc)
        return copy.deepcopy(doc)
    def get_track(self, edit):
        item = copy.deepcopy(self.expected)
        if self.stage_drift:
            item["releases"][0]["releaseNotes"][0]["text"] = "different"
        return item
    def validate(self, edit):
        self.calls.append("validate")
        return {"id": edit}
    def commit(self, edit):
        self.calls.append("commit")
        if self.commit_error:
            raise p.Hold("Unknown commit result")
        self.committed = True
        return {"id": edit}


class PublisherTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.bundle = Path(self.temp.name) / "signed.aab"
        self.bundle.write_bytes(b"synthetic fixture only")
        self.notes = [{"language": lang, "text": "test"} for lang in ("en-US","es-419","pt-BR","fr-FR","zh-CN")]
        self.client = Fixture()
        delays = patch.object(p, "OBSERVE_DELAYS", (0, 0, 0, 0))
        delays.start()
        self.addCleanup(delays.stop)
    def tearDown(self):
        self.temp.cleanup()
    def plan(self):
        return p.preflight(self.client, 289, 288)
    def send(self, plan):
        return p.deliver(self.client, 289, 288, "0.1.0-alpha.289", self.bundle,
                         p.sha_file(self.bundle), self.notes, plan)

    def test_completed_target_same_audience_one_upload_and_commit(self):
        plan = self.plan()
        self.assertEqual(self.client.calls, ["insert","delete"])
        result = self.send(plan)
        self.assertEqual(self.client.calls, ["insert","delete","insert","upload","set_track","validate","commit"])
        self.assertEqual(self.client.expected, {"track":"alpha", "releases":[{
            "name":"0.1.0-alpha.289", "status":"completed", "versionCodes":["289"],
            "releaseNotes":self.notes,"inAppUpdatePriority":2}]})
        self.assertTrue(result["availability_verified"])
        self.assertEqual(result["signed_sha256"], p.sha_file(self.bundle))

    def test_remote_duplicate_and_higher_code_block(self):
        for version in (289, 299):
            with self.subTest(version=version):
                self.client.aabs.append({"versionCode":version,"sha256":"b"*64})
                with self.assertRaisesRegex(p.Hold, "not monotone"):
                    self.plan()
                self.client.aabs.pop()
        self.assertNotIn("upload", self.client.calls)

    def test_any_other_apk_higher_blocks(self):
        self.client.other_apks.append({"versionCode": 300})
        with self.assertRaises(p.Hold):
            self.plan()

    def test_unapproved_track_absent_blocks(self):
        self.client.existing.pop(0)
        with self.assertRaisesRegex(p.Hold, "not returned"):
            self.plan()

    def test_draft_partial_or_halted_never_overwritten(self):
        for status in ("draft", "inProgress", "halted"):
            self.client.existing[0]["releases"][0]["status"] = status
            with self.assertRaisesRegex(p.Hold, "noncompleted"):
                self.plan()
        self.assertNotIn("upload", self.client.calls)

    def test_pending_review_or_rejection_on_other_track_blocks(self):
        for status in ("RELEASE_LIFECYCLE_STATE_IN_REVIEW","RELEASE_LIFECYCLE_STATE_DRAFT",
                       "RELEASE_LIFECYCLE_STATE_NOT_APPROVED","RELEASE_LIFECYCLE_STATE_APPROVED_NOT_PUBLISHED"):
            self.client.pending["production"] = [{"track":"production", "activeArtifacts":[],
                                                   "releaseLifecycleState":status}]
            with self.assertRaisesRegex(p.Hold, "Pending review"):
                self.plan()

    def test_active_track_not_visible_to_lifecycle_holds(self):
        self.client.pending["alpha"]=[]
        with self.assertRaisesRegex(p.Hold,"publication not verified"):
            self.plan()

    def test_provider_change_after_preflight_no_upload(self):
        plan = self.plan()
        self.client.existing[0]["releases"][0]["inAppUpdatePriority"] = 3
        with self.assertRaisesRegex(p.Hold, "state changed"):
            self.send(plan)
        self.assertEqual(self.client.calls[-2:], ["insert","delete"])

    def test_uncertain_upload_never_retried_or_discarded(self):
        plan = self.plan()
        self.client.upload_error=True
        with self.assertRaises(p.Hold):
            self.send(plan)
        self.assertEqual(self.client.calls.count("upload"),1)
        self.assertEqual(self.client.calls.count("delete"),1)
        self.assertNotIn("commit",self.client.calls)

    def test_wrong_upload_digest_never_commits(self):
        plan=self.plan()
        self.client.wrong_hash=True
        with self.assertRaisesRegex(p.Hold,"response differs"):
            self.send(plan)
        self.assertNotIn("set_track",self.client.calls)

    def test_provider_stage_changed_never_commits(self):
        plan=self.plan()
        self.client.stage_drift=True
        with self.assertRaisesRegex(p.Hold,"release notes"):
            self.send(plan)
        self.assertNotIn("commit",self.client.calls)

    def test_uncertain_commit_no_retry_or_delete(self):
        plan=self.plan()
        self.client.commit_error=True
        with self.assertRaises(p.Hold):
            self.send(plan)
        self.assertEqual(self.client.calls.count("commit"),1)
        self.assertEqual(self.client.calls.count("delete"),1)

    def test_accepted_not_visible_not_available(self):
        plan=self.plan()
        old=self.client.lifecycle
        self.client.lifecycle=lambda track: [] if self.client.committed and track=="alpha" else old(track)
        result=self.send(plan)
        self.assertFalse(result["availability_verified"])
        self.assertTrue(result["commit_accepted"])
        self.assertEqual(result["provider_lifecycle"],"ACCEPTED_PROCESSING_NOT_YET_VISIBLE")

    def test_lifecycle_denied_preflight_holds_without_inference(self):
        original = self.client.lifecycle
        def read(track):
            if track == "production":
                raise p.ProviderHTTP("read release lifecycle", 403)
            return original(track)
        self.client.lifecycle = read
        with self.assertRaisesRegex(p.Hold, "non-Alpha lifecycle unobservable.*publication status unknown"):
            self.plan()
        self.assertEqual(self.client.calls, ["insert", "delete"])
        inspection = p.inspect(self.client)
        self.assertFalse(inspection["api_tracks_bundles_apks_lifecycle_read"])
        self.assertIsNone(inspection["pending_release_exists"])
        self.assertEqual(inspection["requested_existing_alpha"]["lifecycle_observations"],
                         [{"build": 288, "state": p.PUB}])
        self.assertEqual(inspection["unreadable_lifecycle_track_count"], 1)
        self.assertEqual(inspection["non_alpha_lifecycle_error_counts"], {"ACCESS_DENIED": 1})
        self.assertNotIn("production", repr(inspection))

    def test_alpha_denied_unknown_not_not_sent(self):
        self.client.lifecycle = lambda track: (_ for _ in ()).throw(p.ProviderHTTP("lifecycle", 403))
        inspection = p.inspect(self.client)
        self.assertIsNone(inspection["requested_existing_alpha"]["lifecycle"])
        self.assertEqual(inspection["requested_existing_alpha"]["lifecycle_error"], "ACCESS_DENIED")
        self.assertIsNone(inspection["pending_release_exists"])
        with self.assertRaisesRegex(p.Hold, "Alpha lifecycle unobservable"):
            self.plan()

    def test_accepted_commit_survives_lifecycle_403(self):
        plan = self.plan()
        original = self.client.lifecycle
        def read(track):
            if self.client.committed:
                raise p.ProviderHTTP("read release lifecycle", 403)
            return original(track)
        self.client.lifecycle = read
        result = self.send(plan)
        self.assertTrue(result["commit_accepted"])
        self.assertFalse(result["availability_verified"])
        self.assertEqual(result["provider_lifecycle"], "ACCEPTED_LIFECYCLE_ACCESS_DENIED")
        self.assertIsNone(result["provider_raw_lifecycle"])
        self.assertEqual(result["lifecycle_observation_attempts"], 1)
        self.assertEqual(self.client.calls.count("commit"), 1)
        self.assertEqual(self.client.calls.count("upload"), 1)

    def test_stale_not_sent_reconciles_to_published(self):
        plan = self.plan()
        original = self.client.lifecycle
        sequence = iter([p.NOT_SENT, p.NOT_SENT, p.PUB])
        def read(track):
            if self.client.committed:
                return [{"track": track, "activeArtifacts":[{"versionCode":289}],
                         "releaseLifecycleState":next(sequence)}]
            return original(track)
        self.client.lifecycle = read
        result = self.send(plan)
        self.assertTrue(result["availability_verified"])
        self.assertEqual(result["provider_raw_lifecycle"], p.PUB)
        self.assertEqual(result["lifecycle_observation_attempts"], 3)
        self.assertEqual(self.client.calls.count("commit"), 1)

    def test_persistent_immediate_not_sent_not_manual_action(self):
        plan = self.plan()
        original = self.client.lifecycle
        def read(track):
            if self.client.committed:
                return [{"track":track,"activeArtifacts":[{"versionCode":289}],
                         "releaseLifecycleState":p.NOT_SENT}]
            return original(track)
        self.client.lifecycle = read
        result = self.send(plan)
        self.assertEqual(result["provider_lifecycle"], "ACCEPTED_REVIEW_NOT_YET_CONFIRMED")
        self.assertEqual(result["provider_raw_lifecycle"], p.NOT_SENT)
        self.assertFalse(result["availability_verified"])
        self.assertEqual(result["lifecycle_observation_attempts"], 4)

    def test_transient_reads_recover_but_not_mutations(self):
        sequence = iter([p.ProviderHTTP("read", 503), p.ProviderTransport("timeout"),
                         [{"track":"alpha","activeArtifacts":[{"versionCode":289}],"releaseLifecycleState":p.REVIEW}]])
        def read(track):
            value = next(sequence)
            if isinstance(value, Exception):
                raise value
            return value
        self.client.lifecycle = read
        result = p.observe_commit(self.client, 289)
        self.assertEqual(result["provider_lifecycle"], p.REVIEW)
        self.assertFalse(result["availability_verified"])
        self.assertEqual(result["lifecycle_observation_attempts"], 3)
        self.assertFalse(self.client.calls)

    def test_exact_build_and_duplicate_or_saturated_response(self):
        other = {"track":"alpha","activeArtifacts":[{"versionCode":288}],"releaseLifecycleState":p.PUB}
        exact = {"track":"alpha","activeArtifacts":[{"versionCode":289}],"releaseLifecycleState":p.PUB}
        for observed, expected in [([other], "ACCEPTED_PROCESSING_NOT_YET_VISIBLE"),
                                   ([exact, exact], "ACCEPTED_LIFECYCLE_INVALID_OR_INCOMPLETE_RESPONSE"),
                                   ([exact] + [other]*19, "ACCEPTED_LIFECYCLE_INVALID_OR_INCOMPLETE_RESPONSE")]:
            self.client.lifecycle = lambda track: observed
            result = p.observe_commit(self.client, 289)
            self.assertEqual(result["provider_lifecycle"], expected)
            self.assertFalse(result["availability_verified"])

    def test_commit_never_cancels_review(self):
        obj=p.Publisher("a"*50)
        with patch.object(obj,"call",return_value={"id":"test"}) as call:
            obj.commit("test")
        call.assert_called_once_with("commit closed Alpha release","POST","/edits/test:commit",
                                     query={"changesInReviewBehavior":"ERROR_IF_IN_REVIEW", "changesNotSentForReview":"false"})

    def test_non_alpha_update_rejected_before_api(self):
        obj=p.Publisher("a"*50)
        with patch.object(obj,"call") as call:
            with self.assertRaises(p.Hold):
                obj.set_track("test",{"track":"production"})
        call.assert_not_called()

    def test_inspection_never_commits(self):
        result=p.inspect(self.client)
        self.assertEqual(result["maximum_visible_code"],288)
        self.assertEqual(result["requested_existing_alpha"]["id"],"alpha")
        self.assertTrue(result["api_tracks_bundles_apks_lifecycle_read"])
        self.assertNotIn("production",repr(result))
        self.assertEqual(self.client.calls,["insert","delete"])


if __name__ == "__main__":
    unittest.main()
