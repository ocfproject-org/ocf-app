import importlib.util
from pathlib import Path
import unittest
p=Path(__file__).with_name('recovery_scope.py')
s=importlib.util.spec_from_file_location('scope',p);m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
S='a'*40;C='b'*40;D='d'*64;H='c'*40
class Recover(unittest.TestCase):
    def setUp(self):
        self.p={'schema':1,'admitted':True,'package':m.PACKAGE,'track':m.TRACK,'scope':m.SCOPE,'exclusive_release_operator':True,
                'authority_receipt_sha256':D,'migration_receipt_sha256':D,'historical_workflow_blobs':[H],'active_workflow_blob':C}
        self.c={'source':S,'control_source':C,'build':370,'tag':'v0.1.0-alpha.370','version':'0.1.0-alpha.370',
                'run_id':123,'release_id':234,'artifact_id':345,'artifact_sha256':D,'public_notes_sha256':D,
                'bundled_notes_sha256':D,'delivery_scope':m.SCOPE}
        self.i={'scope':m.SCOPE,'package':m.PACKAGE,'track':m.TRACK,'source':S,'tag':self.c['tag'],'build':370,
                'origin_run':123,'release_id':234,'writer':C,'delivery_run':456,'authority_receipt_sha256':D}
    def admit(self,entries={},**kwargs):
        callbacks=dict(ancestor=lambda *a:True,origin_verifier=lambda _:self.c,verify_queue=lambda _:True,history_verifier=lambda *a:369)|kwargs
        return m.admit_recovery(self.p,self.c,self.i,C,456,entries,**callbacks)
    def test_disabled_and_exact_continuity(self):
        with self.assertRaises(ValueError):m.policy()
        self.assertTrue(m.workflow_continuity(H,C,self.p));self.assertFalse(m.workflow_continuity(S,C,self.p))
        self.assertFalse(m.workflow_continuity(H,S,self.p))
    def test_exact_original_queue_fresh_unique_code(self):
        c=self.admit();row=m.recovery_record(c,456,{'maximum_code':369})
        self.assertEqual((row['schema'],row['delivery_scope'],row['source'],row['writer_source']),(3,m.SCOPE,S,C))
        self.assertEqual(row['origin_release_id'],234)
        for kw in ({'origin_verifier':lambda _:self.c|{'artifact_id':999}},{'verify_queue':lambda _:False},{'ancestor':lambda *a:False}):
            with self.assertRaises(ValueError):self.admit(**kw)
        with self.assertRaises(ValueError):self.admit({(371,'intent'):{}})
        with self.assertRaises(ValueError):self.admit({(370,'intent'):{}})
        with self.assertRaises(ValueError):m.recovery_record(c,456,{'maximum_code':371})
    def test_legacy_ordinary_delegated_exactly_and_schema3_not_ordinary(self):
        # The actual existing Play ledger remains the legacy authority.
        import ledger
        original={'schema':2,'phase':'intent','delivery_scope':'ordinary','source':S,'writer_source':S,
                  'package':m.PACKAGE,'track':m.TRACK,'build':370,'release_run_id':123,'workflow_run_id':456,
                  'candidate_sha256':D,'preflight_sha256':D}
        before=m.canonical(original)
        self.assertIs(m.validate_record(original,ledger.record),original)
        self.assertEqual(m.canonical(original),before)
        with self.assertRaises(ValueError):m.validate_record(original|{'writer_source':C},ledger.record)
        observed=[]
        self.assertIs(m.validate_record(original,lambda x:observed.append(x) or x),original)
        self.assertIs(observed[0],original)
        row=m.recovery_record(self.admit(),456,{'maximum_code':369})
        with self.assertRaises(ValueError):m.validate_record(row|{'delivery_scope':'ordinary'},lambda _:None)
        with self.assertRaises(ValueError):m.validate_record(row|{'writer_source':S},lambda _:None)
