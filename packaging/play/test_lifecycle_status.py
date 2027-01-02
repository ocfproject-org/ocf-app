# SPDX-License-Identifier: Apache-2.0
from copy import deepcopy
import json
import unittest
from unittest.mock import MagicMock, patch
from urllib.error import HTTPError

import ledger
import lifecycle_status as s
from publisher import Hold, PUB, REVIEW, NOT_SENT, ProviderHTTP, UNSPECIFIED


def pair(build=336):
    intent=dict(schema=2,phase="intent",package=s.PACKAGE,track=s.TRACK,
                build=build,source="a"*40,writer_source="a"*40,
                release_run_id=100,workflow_run_id=101,candidate_sha256="b"*64,
                preflight_sha256="c"*64,delivery_scope="ordinary")
    done={**intent,"phase":"done","signed_sha256":"d"*64,
          "provider_receipt_sha256":"e"*64,"commit_accepted":True}
    return {(build,"intent"):intent,(build,"done"):done}

def release(build,state):
    return {"track":"alpha","activeArtifacts":[{"versionCode":build}],
            "releaseLifecycleState":state}

class Reader:
    def __init__(self, value):
        self.value=value
        self.calls=[]
    def lifecycle(self, track):
        self.calls.append(track)
        if isinstance(self.value,Exception):
            raise self.value
        return deepcopy(self.value)


class StatusTests(unittest.TestCase):
    def setUp(self):
        self.entries=pair()
        self.refs=patch.object(ledger,"refs",return_value=self.entries).start()
        self.identity=patch.object(ledger,"current_identity",
                 return_value={"status":"completed","conclusion":"success"}).start()
        self.addCleanup(patch.stopall)
        self.accepted=s.accepted_from_verified_ledger(336)

    def test_receipt_verified_before_status(self):
        self.assertEqual(self.accepted.build,336)
        self.refs.assert_called_once()
        self.identity.assert_called_once_with(self.entries[(336,"intent")])
        self.entries.pop((336,"done"))
        with self.assertRaisesRegex(Hold,"receipt missing"):
            s.accepted_from_verified_ledger(336)

    def test_ignored_newer_unresolved_intent_for_status_only(self):
        self.entries[(337,"intent")]=pair(337)[(337,"intent")]
        self.assertEqual(s.accepted_from_verified_ledger(336),self.accepted)

    def test_wrong_done_and_failed_run(self):
        self.entries[(336,"done")]["source"]="f"*40
        self.entries[(336,"done")]["writer_source"]="f"*40
        with self.assertRaisesRegex(Hold,"does not bind"):
            s.accepted_from_verified_ledger(336)
        self.refs.return_value=pair()
        self.identity.return_value={"status":"completed","conclusion":"failure"}
        with self.assertRaisesRegex(Hold,"not verified successful"):
            s.accepted_from_verified_ledger(336)

    def test_exact_get_no_edit_or_write_surface(self):
        reader=s.AlphaLifecycleReader(self.accepted,"a"*40)
        response=MagicMock()
        response.__enter__.return_value=response
        response.read.return_value=json.dumps({"releases":[release(336,PUB)]}).encode()
        reader.opener=MagicMock()
        reader.opener.open.return_value=response
        result=s.observe(self.accepted,reader)
        request=reader.opener.open.call_args.args[0]
        self.assertEqual(request.full_url,s.URL)
        self.assertEqual(request.get_method(),"GET")
        self.assertIsNone(request.data)
        self.assertTrue(result["availability_verified"])
        self.assertEqual(1,reader.opener.open.call_count)
        for method in ("insert","delete","commit","upload","set_track","call"):
            self.assertFalse(hasattr(reader,method))
        with self.assertRaises(Hold):
            reader.lifecycle("production")
        self.assertEqual(1,reader.opener.open.call_count)

    def test_reader_requires_verified_receipt_and_binding(self):
        forged=s.Accepted(336,"a"*40,101,"d"*64,"e"*64)
        with self.assertRaisesRegex(Hold,"Verified accepted receipt required"):
            s.AlphaLifecycleReader(forged,"a"*40)
        reader=s.AlphaLifecycleReader(self.accepted,"a"*40)
        self.refs.return_value=pair(337)
        other=s.accepted_from_verified_ledger(337)
        reader.opener=MagicMock()
        with self.assertRaisesRegex(Hold,"different accepted receipt"):
            s.observe(other,reader)
        reader.opener.open.assert_not_called()

    def test_review_and_exact_matches(self):
        reader=Reader([release(332,PUB),release(336,REVIEW)])
        got=s.observe(self.accepted,reader)
        self.assertEqual(got["lifecycle_state"],REVIEW)
        self.assertFalse(got["availability_verified"])
        self.assertEqual(reader.calls,["alpha"])
        self.assertEqual(s.observe(self.accepted,Reader([release(332,PUB)]))["observation"],"NOT_VISIBLE")

    def test_absence_or_denial_keeps_prior_timestamp_not_current(self):
        published=s.observe(self.accepted,Reader([release(336,PUB)]))
        # Fixed timestamps avoid dependence on local clock resolution.
        published["observed_at_utc"]="2026-01-01T00:00:00+00:00"
        for rows in ([], ProviderHTTP("read",403)):
            current=s.observe(self.accepted,Reader(rows))
            current["observed_at_utc"]="2026-01-02T00:00:00+00:00"
            view=s.summarize(self.accepted,current,[published],verify_prior=lambda claim:claim==published)
            self.assertFalse(view["current"]["availability_verified"])
            self.assertEqual(view["last_verified_publication"],published)
        with self.assertRaisesRegex(Hold,"not authenticated"):
            s.summarize(self.accepted,current,[published],verify_prior=lambda claim:False)

    def test_unknown_or_ambiguous_not_inferred_published(self):
        for value in ([release(336,PUB),release(336,PUB)], [release(336,PUB)]*20,
                      [release(336,UNSPECIFIED)], ProviderHTTP("read",403)):
            with self.subTest(value=type(value)):
                result=s.observe(self.accepted,Reader(value))
                self.assertEqual(result["observation"],"UNKNOWN")
                self.assertFalse(result["availability_verified"])
        result=s.observe(self.accepted,Reader([release(336,NOT_SENT)]))
        self.assertEqual(result["lifecycle_state"],NOT_SENT)
        self.assertFalse(result["availability_verified"])

    def test_wrong_receipt_or_future_untrusted_history_stops(self):
        current=s.observe(self.accepted,Reader([]))
        current["observed_at_utc"]="2026-01-02T00:00:00+00:00"
        wrong={**current,"done_sha256":"0"*64,"observed_at_utc":"2026-01-01T00:00:00+00:00"}
        with self.assertRaisesRegex(Hold,"identity differs"):
            s.summarize(self.accepted,current,[wrong],verify_prior=lambda e:True)
        with self.assertRaisesRegex(Hold,"not earlier"):
            s.summarize(self.accepted,current,[current],verify_prior=lambda e:True)
        wrong={**current,"availability_verified":True}
        with self.assertRaisesRegex(Hold,"Inconsistent availability"):
            s.summarize(self.accepted,wrong,[],verify_prior=lambda e:True)


if __name__=="__main__":
    unittest.main()
