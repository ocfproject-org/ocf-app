import importlib.util
from pathlib import Path
import unittest
spec=importlib.util.spec_from_file_location('runtime',Path(__file__).resolve().parents[1]/'autonomous-qa-runtime.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class RuntimeTests(unittest.TestCase):
    def test_zero_steps_or_proven_skipped_only(self):
        base={'name':'candidate','status':'completed','conclusion':'cancelled','steps':[]}
        self.assertTrue(m.job_no_send(base))
        self.assertFalse(m.job_no_send(base|{"runner_name":"GitHub Actions"}))
        self.assertTrue(m.job_no_send(base|{'steps':[{'name':'Upload exact marked internal IPA','status':'completed','conclusion':'skipped','started_at':None}]}))
        self.assertFalse(m.job_no_send(base|{'steps':[{'name':'Upload exact marked internal IPA','status':'completed','conclusion':'failure','started_at':'2026-12-26T14:00:00Z'}]}))
        self.assertFalse(m.job_no_send(base|{'steps':[{'name':'Other step','status':'completed','conclusion':'failure'}]}))
        with self.assertRaises(ValueError):m.job_no_send(base|{'status':'queued'})
    def test_actual_accepted_upload_later_processing_failure_not_reupload(self):
        d='a'*64;job={'name':'candidate','status':'completed','conclusion':'success','steps':[{'name':'Upload exact marked internal IPA','status':'completed','conclusion':'success'}]}
        self.assertEqual(m.classify_acceptance(job,d,d,d),'PROCESSED')
        self.assertEqual(m.classify_acceptance(job,d,d,'PENDING'),'ACCEPTED_PROCESSING')
        self.assertEqual(m.classify_acceptance(job|{'conclusion':'failure'},d,d,''),'ACCEPTED_PROCESSING')
        self.assertEqual(m.classify_acceptance(job,d,'','PENDING'),'UNKNOWN')
        self.assertEqual(m.classify_acceptance(job|{'steps':[{'name':'Upload exact marked internal IPA','status':'completed','conclusion':'failure'}]},d,d,'PENDING'),'UNKNOWN')
if __name__=='__main__':unittest.main()
