# SPDX-License-Identifier: Apache-2.0
import json,pathlib,sys,unittest
from contextlib import ExitStack
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
import guided_android_release_policy as G

class TvNativeSuccessorControl(unittest.TestCase):
    def graph(self,wrong_base=False):
        anchor=G.command(ROOT,'log','--first-parent','-1','--format=%H','HEAD','--',G.TV_REVIEW_RECEIPT).decode().strip()
        parents=G.repair_parents(ROOT,anchor);self.stack=ExitStack();self.addCleanup(self.stack.close)
        if len(parents)==2:head=parents[1];actual=anchor
        else:self.assertEqual(len(parents),1);head=anchor;actual='8'*40
        raw=G.blob(ROOT,head,G.TV_REVIEW_RECEIPT);rp,rt,rb=G.repair_parents,G.repair_tree,G.blob
        if actual!=anchor or wrong_base:
            self.stack.enter_context(patch.object(G,'repair_parents',side_effect=lambda r,s:([G.TV_REVIEW_BASE,head] if not wrong_base else ['9'*40,head]) if s==actual else rp(r,s)))
        if actual!=anchor:
            self.stack.enter_context(patch.object(G,'repair_tree',side_effect=lambda r,s:rt(r,head if s==actual else s)))
            self.stack.enter_context(patch.object(G,'blob',side_effect=lambda r,source,path:rb(r,head if source==actual else source,path)))
        return actual,raw,head
    def test_exact_reviewed_product_actual_evidence(self):
        anchor,raw,head=self.graph();r=G.tv_successor_graph(ROOT,anchor,raw)
        self.assertEqual(r['head'],head);self.assertEqual(r['tree'],G.repair_tree(ROOT,head))
        self.assertEqual(r['evidence']['source'],G.TV_REVIEW_PROOF_SOURCE)
        self.assertNotEqual(r['evidence']['sdk_artifact']['id'],r['evidence']['archive_artifact']['id'])
    def test_reject_wrong_product_merge(self):
        anchor,raw,_=self.graph(wrong_base=True)
        with self.assertRaisesRegex(ValueError,'normal merge base'):G.tv_successor_graph(ROOT,anchor,raw)
    def test_reject_malformed_receipt_or_unreviewed_product(self):
        anchor,raw,_=self.graph();r=json.loads(raw);r['product_delta_sha256']='0'*64
        with self.assertRaises(ValueError):G.tv_successor_graph(ROOT,anchor,json.dumps(r).encode())
        with patch.object(G,'TV_REVIEW_PRODUCT_PATHS',G.TV_REVIEW_PRODUCT_PATHS-{'native/engine.h'}):
            with self.assertRaisesRegex(ValueError,'reviewed product bytes differ'):G.tv_successor_graph(ROOT,anchor,raw)
    def test_unsigned_proof_never_becomes_signed_or_physical(self):
        anchor,raw,_=self.graph();r=G.tv_successor_graph(ROOT,anchor,raw);e=dict(r['evidence']);a=json.loads(e['archive_receipt']);a['physical_device_verified']=True;e['archive_receipt']=json.dumps(a);e['archive_receipt_sha256']=G.sha(e['archive_receipt'].encode())
        with self.assertRaisesRegex(ValueError,'overclaims'):G.tv_source_evidence(json.dumps(e).encode())
    def test_real_historical_base_still_uses_prior_native(self):
        mode,_,records=G.selected(ROOT,G.TV_REVIEW_BASE)
        self.assertEqual(mode,G.PENDING);self.assertEqual(records['rolling_native'],G.TV_REVIEW_BASE);self.assertEqual(records['windows_checkout_review']['pr'],645)
