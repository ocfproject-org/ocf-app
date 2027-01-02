# SPDX-License-Identifier: Apache-2.0
"""Verify real pinned product bytes; simulate only the normal premerge parent."""
import json,pathlib,subprocess,sys,unittest
from unittest.mock import patch
from contextlib import ExitStack
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
import guided_android_release_policy as G

class MetadataReadControl(unittest.TestCase):
    def setup_graph(self,mock_parent=False):
        # The exact final PR head is a receipt-only commit; protected main's
        # eventual two-parent merge is verified directly with its real graph.
        anchor=G.command(ROOT,'log','--first-parent','-1','--format=%H','HEAD','--',G.METADATA_READ_RECEIPT).decode().strip()
        parents=G.repair_parents(ROOT,anchor)
        self.stack=ExitStack();self.addCleanup(self.stack.close)
        if len(parents)==2:
            head=parents[1];actual=anchor
        else:
            head=anchor;actual='8'*40
            self.assertEqual(len(parents),1)
        raw=G.blob(ROOT,head,G.METADATA_READ_RECEIPT)
        raw_parents,raw_tree,raw_blob=G.repair_parents,G.repair_tree,G.blob
        if actual!=anchor or mock_parent:
            self.stack.enter_context(patch.object(G,'repair_parents',side_effect=lambda r,s:([G.METADATA_READ_BASE,head] if not mock_parent else ['9'*40,head]) if s==actual else raw_parents(r,s)))
        if actual!=anchor:
            self.stack.enter_context(patch.object(G,'repair_tree',side_effect=lambda r,s:raw_tree(r,head if s==actual else s)))
            self.stack.enter_context(patch.object(G,'blob',side_effect=lambda r,s,p:raw_blob(r,head if s==actual else s,p)))
        return actual,raw,head

    def test_exact_real_product_and_merge(self):
        anchor,raw,head=self.setup_graph()
        result=G.metadata_read_graph(ROOT,anchor,raw)
        self.assertEqual(result['head'],head)
        self.assertEqual(result['tree'],G.repair_tree(ROOT,head))
        self.assertEqual(len(G.changed_bytes(ROOT,G.METADATA_READ_BASE,G.METADATA_READ_PRODUCT)),6)

    def test_reject_wrong_merge_parent_or_product_pin(self):
        anchor,raw,head=self.setup_graph(mock_parent=True)
        with self.assertRaisesRegex(ValueError,'normal merge base'):G.metadata_read_graph(ROOT,anchor,raw)
    def test_reject_altered_receipt_and_projection(self):
        anchor,raw,head=self.setup_graph()
        r=json.loads(raw);r['product_delta_sha256']='0'*64
        with self.assertRaises(ValueError):G.metadata_read_graph(ROOT,anchor,json.dumps(r).encode())
        with patch.object(G,'APPLE_PROJECTION_NEW',{k:'0'*64 for k in G.APPLE_PROJECTION_NEW}):
            with self.assertRaisesRegex(ValueError,'preserve exact Apple product projection'):G.metadata_read_graph(ROOT,anchor,raw)
        with patch.object(G,'METADATA_READ_PRODUCT_PATHS',G.METADATA_READ_PRODUCT_PATHS-{'packaging/tests/test_guided_metadata_read_retry.py'}):
            with self.assertRaisesRegex(ValueError,'product bytes differ'):G.metadata_read_graph(ROOT,anchor,raw)
    def test_prior_metadata_remains_not_a_product(self):
        mode,_,records=G.selected(ROOT,G.METADATA_READ_BASE)
        self.assertEqual(mode,G.PENDING)
        self.assertEqual(records['rolling_native'],G.METADATA_READ_BASE)
        self.assertEqual(records['android_storage_review']['pr'],647)
        self.assertNotEqual(records.get('metadata_only_source'),G.METADATA_READ_BASE)
        G.require_product_candidate(G.METADATA_READ_BASE,records)

    def test_prior_failure_must_be_pre_reservation(self):
        run=53309785515; p=f'actions/runs/{run}/attempts/1'
        info={'id':run,'run_attempt':1,'path':'.github/workflows/app-release-candidates.yml','event':'push','head_branch':'main','head_sha':G.METADATA_READ_BASE,'status':'completed','conclusion':'failure','repository':{'full_name':G.REPO},'head_repository':{'full_name':G.REPO}}
        # A declared failure alone is insufficient. In particular a real tag
        # success cannot be treated as an unallocated candidate.
        jobs={'total_count':1,'jobs':[{'id':165101287803,'name':'tag','conclusion':'success','status':'completed','run_id':run,'run_attempt':1,'head_sha':G.METADATA_READ_BASE}]}
        with self.assertRaisesRegex(ValueError,'job results differ'):
            G.verify_metadata_read_failure(lambda q: {p:info,p+'/jobs?per_page=100':jobs}[q])
