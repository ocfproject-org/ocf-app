import importlib.util
from pathlib import Path
import unittest

spec=importlib.util.spec_from_file_location('readiness',Path(__file__).resolve().parents[1]/'autonomous-qa-asc.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class ReconcileTests(unittest.TestCase):
    def make_reader(self,mode='both',builds=None,uploads=None):
        def read(_key,path,params):
            if path=='/v1/apps':return [{'id':'123','attributes':{'bundleId':'org.ocfproject.ocf'}}]
            if path.endswith('betaGroups'):return []
            if path=='/v1/builds':return builds or []
            if path.endswith('/relationships/buildUploads'):
                if mode=='both':raise m.asc.ScopeMismatch('fixture')
                if mode=='generic':raise ValueError('generic API failure')
                return []
            if path.endswith('/buildUploads'):
                if mode!='success':raise m.asc.ScopeMismatch('fixture')
                return uploads or []
            raise ValueError('unexpected path')
        return read
    def invoke(self,read,processed=None):return m.reconcile(None,expected_app='123',version='0.1.0',baseline_rows={},baseline_uploads=[],processed=processed or {},read_list=read)
    def test_exact_dual_scope_rejection_and_success(self):
        self.assertEqual(self.invoke(self.make_reader()),([], 'BOTH_EXACT_SCOPE_MISMATCHES'))
        self.assertEqual(self.invoke(self.make_reader('success')),([], 'AUTHORITATIVE_RECONCILED'))
        with self.assertRaises(ValueError):self.invoke(self.make_reader('generic'))
    def test_real_api_pending_collision_overrides_exclusive_ledger(self):
        row={'type':'buildUploads','attributes':{'platform':'IOS','cfBundleShortVersionString':'0.1.0','cfBundleVersion':'284'}}
        with self.assertRaises(ValueError):self.invoke(self.make_reader('success',uploads=[row]))
    def test_completed_audience_and_exact_baseline(self):
        build={'type':'builds','attributes':{'version':'286','buildAudienceType':'INTERNAL_ONLY','processingState':'VALID','expired':False}}
        with self.assertRaises(ValueError):self.invoke(self.make_reader(builds=[build]))
        processed={286:{'event':'PROCESSED','audience':'INTERNAL_ONLY'}}
        self.assertEqual(self.invoke(self.make_reader(builds=[build]),processed),([286],'BOTH_EXACT_SCOPE_MISMATCHES'))
        for bad in ('APP_STORE_ELIGIBLE',None):
            broken={'type':'builds','attributes':build['attributes']|{'buildAudienceType':bad}}
            with self.assertRaises(ValueError):self.invoke(self.make_reader(builds=[broken]),processed)
        with self.assertRaises(ValueError):self.invoke(self.make_reader(),processed)

if __name__=='__main__':unittest.main()
