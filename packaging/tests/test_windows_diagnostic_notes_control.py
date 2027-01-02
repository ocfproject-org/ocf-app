# SPDX-License-Identifier: Apache-2.0
"""Verify real pinned product bytes; simulate only the normal premerge parent."""
import json,pathlib,subprocess,sys,unittest
from unittest.mock import patch
from contextlib import ExitStack
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
import guided_android_release_policy as G

class WindowsDiagnosticNotesControl(unittest.TestCase):
    def setup_graph(self,mock_parent=False):
        # The exact final PR head is a receipt-only commit; protected main's
        # eventual two-parent merge is verified directly with its real graph.
        anchor=G.command(ROOT,'log','--first-parent','-1','--format=%H','HEAD','--',G.WINDOWS_DIAGNOSTIC_RECEIPT).decode().strip()
        parents=G.repair_parents(ROOT,anchor)
        self.stack=ExitStack();self.addCleanup(self.stack.close)
        if len(parents)==2:
            head=parents[1];actual=anchor
        else:
            head=anchor;actual='8'*40
            self.assertEqual(len(parents),1)
        raw=G.blob(ROOT,head,G.WINDOWS_DIAGNOSTIC_RECEIPT)
        raw_parents,raw_tree,raw_blob=G.repair_parents,G.repair_tree,G.blob
        if actual!=anchor or mock_parent:
            self.stack.enter_context(patch.object(G,'repair_parents',side_effect=lambda r,s:([G.WINDOWS_DIAGNOSTIC_BASE,head] if not mock_parent else ['9'*40,head]) if s==actual else raw_parents(r,s)))
        if actual!=anchor:
            self.stack.enter_context(patch.object(G,'repair_tree',side_effect=lambda r,s:raw_tree(r,head if s==actual else s)))
            self.stack.enter_context(patch.object(G,'blob',side_effect=lambda r,s,p:raw_blob(r,head if s==actual else s,p)))
        return actual,raw,head

    def test_exact_real_product_and_merge(self):
        anchor,raw,head=self.setup_graph()
        result=G.windows_diagnostic_graph(ROOT,anchor,raw)
        self.assertEqual(result['head'],head)
        self.assertEqual(result['tree'],G.repair_tree(ROOT,head))
        self.assertEqual(len(G.changed_bytes(ROOT,G.WINDOWS_DIAGNOSTIC_BASE,G.WINDOWS_DIAGNOSTIC_PRODUCT)),13)

    def test_reject_wrong_merge_parent_or_product_pin(self):
        anchor,raw,head=self.setup_graph(mock_parent=True)
        with self.assertRaisesRegex(ValueError,'normal merge base'):G.windows_diagnostic_graph(ROOT,anchor,raw)
    def test_reject_altered_receipt_and_projection(self):
        anchor,raw,head=self.setup_graph()
        r=json.loads(raw);r['product_delta_sha256']='0'*64
        with self.assertRaises(ValueError):G.windows_diagnostic_graph(ROOT,anchor,json.dumps(r).encode())
        with patch.object(G,'APPLE_PROJECTION_NEW',{k:'0'*64 for k in G.APPLE_PROJECTION_NEW}):
            with self.assertRaisesRegex(ValueError,'preserve exact Apple product projection'):G.windows_diagnostic_graph(ROOT,anchor,raw)
        with patch.object(G,'WINDOWS_DIAGNOSTIC_PRODUCT_PATHS',G.WINDOWS_DIAGNOSTIC_PRODUCT_PATHS-{'packaging/play/ledger.py'}):
            with self.assertRaisesRegex(ValueError,'product bytes differ'):G.windows_diagnostic_graph(ROOT,anchor,raw)
    def test_prior_metadata_remains_not_a_product(self):
        mode,_,records=G.selected(ROOT,G.WINDOWS_DIAGNOSTIC_BASE)
        self.assertEqual(mode,G.PENDING)
        self.assertEqual(records['rolling_native'],G.WINDOWS_DIAGNOSTIC_PRIOR_NATIVE)
        self.assertEqual(records['windows_checkout_review']['pr'],645)
        self.assertNotEqual(records.get('metadata_only_source'),G.WINDOWS_DIAGNOSTIC_BASE)
        G.require_product_candidate(G.WINDOWS_DIAGNOSTIC_BASE,records)
