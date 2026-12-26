import importlib.util
from pathlib import Path
import hashlib
import json
import copy
import unittest
spec=importlib.util.spec_from_file_location('ci',Path(__file__).resolve().parents[1]/'autonomous-qa-ci.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
S='a'*40
class CiTests(unittest.TestCase):
    def setUp(self):
        self.checks=[{'id':i,'name':name,'head_sha':S,'status':'completed','conclusion':'success','app':{'id':15368}} for i,name in enumerate(sorted(m.REQUIRED),1)]
        self.log=f'step\t2026-12-26T14:00:00Z AUTONOMOUS_UNSIGNED_DEVICE_CAPABILITY_PASS {S} 286 macos-26-intel XCODE_26_5_17F42\n'.encode()
        self.cfg={'candidate':{'ci_head':S,'ci_check_ids':[1,2,3],'ci_receipt_sha256':m.digest([{k:r[k] for k in ('id','name','head_sha','status','conclusion')} for r in self.checks]),'source':S,'build':286,'runner_label':'macos-26-intel','runner_job_id':4,'runner_receipt_sha256':hashlib.sha256(self.log).hexdigest()}}
    def read(self,path,raw=False):
        if path=='rules/branches/main':return [{'type':'required_status_checks','parameters':{'required_status_checks':[{'context':n,'integration_id':15368} for n in m.REQUIRED]}}]
        if path.startswith('check-runs/'):return self.checks[int(path.rsplit('/',1)[1])-1]
        if path=='actions/jobs/4':return {'id':4,'name':'device-package','status':'completed','conclusion':'success','labels':['macos-26-intel'],'runner_name':'GitHub Actions','run_id':5,'head_sha':S}
        if path=='actions/runs/5':return {'path':m.RUNNER_WORKFLOW,'status':'completed','conclusion':'success','head_sha':S,'head_branch':'main','event':'workflow_dispatch'}
        if path=='actions/jobs/4/logs':return self.log
        raise ValueError('Unexpected fixture path')
    def test_exact_actual_ci_and_runner(self):
        m.verify_checks(self.cfg,self.read);m.verify_runner(self.cfg,self.read,lambda sha:self.assertEqual(sha,S))
        self.checks[0]['conclusion']='failure'
        with self.assertRaises(ValueError):m.verify_checks(self.cfg,self.read)
        self.checks[0]['conclusion']='success';self.checks[0]['head_sha']='b'*40
        with self.assertRaises(ValueError):m.verify_checks(self.cfg,self.read)
    def test_forged_check_id_runner_label_and_receipt(self):
        self.checks[0]['id']=999
        with self.assertRaises(ValueError):m.verify_checks(self.cfg,self.read)
        self.checks[0]['id']=1
        self.cfg['candidate']['ci_receipt_sha256']='b'*64
        with self.assertRaises(ValueError):m.verify_checks(self.cfg,self.read)
        original=self.cfg['candidate']['runner_label'];self.cfg['candidate']['runner_label']='macos-26'
        with self.assertRaises(ValueError):m.verify_runner(self.cfg,self.read,lambda sha:None)
        self.cfg['candidate']['runner_label']=original;self.cfg['candidate']['runner_receipt_sha256']='b'*64
        with self.assertRaises(ValueError):m.verify_runner(self.cfg,self.read,lambda sha:None)
    def test_runner_log_source_and_terminal_not_echo(self):
        self.log=f'echo "AUTONOMOUS_UNSIGNED_DEVICE_CAPABILITY_PASS {S} 286 macos-26-intel XCODE_26_5_17F42"\n'.encode();self.cfg['candidate']['runner_receipt_sha256']=hashlib.sha256(self.log).hexdigest()
        with self.assertRaises(ValueError):m.verify_runner(self.cfg,self.read,lambda sha:self.assertEqual(sha,S))
    def test_exact_289_historical_log_unavailable_live_steps_only(self):
        proof=json.loads(m.LEGACY_289_PROOF.read_text());cfg={'candidate':proof['candidate']};job=proof['runner_job'];run=proof['runner_run']
        def read(path,raw=False):
            if path.endswith('/logs'):raise ValueError('read-only runner token cannot read cross-run log')
            if path.startswith('actions/jobs/'):return job
            if path.startswith('actions/runs/'):return run
            raise ValueError('unexpected')
        m.verify_runner(cfg,read,lambda sha:proof['runner_workflow_blob'])
        for changed in ({'build':290},{'source':'b'*40},{'runner_receipt_sha256':'b'*64},{'ci_receipt_sha256':'b'*64}):
            with self.assertRaises(ValueError):m.verify_runner({'candidate':cfg['candidate']|changed},read,lambda sha:proof['runner_workflow_blob'])
        with self.assertRaises(ValueError):m.verify_runner(cfg,read,lambda sha:'b'*40)
        job['steps'][4]['conclusion']='failure'
        with self.assertRaises(ValueError):m.verify_runner(cfg,read,lambda sha:proof['runner_workflow_blob'])
        job['steps'][4]['conclusion']='success';job['steps'][4]['name']='forged'
        with self.assertRaises(ValueError):m.verify_runner(cfg,read,lambda sha:proof['runner_workflow_blob'])
    def test_accessible_wrong_raw_log_never_uses_historical_fallback(self):
        proof=json.loads(m.LEGACY_289_PROOF.read_text());cfg={'candidate':proof['candidate']}
        def read(path,raw=False):
            if path.endswith('/logs'):return b'wrong accessible bytes'
            if path.startswith('actions/jobs/'):return proof['runner_job']
            if path.startswith('actions/runs/'):return proof['runner_run']
            raise ValueError('unexpected')
        with self.assertRaises(ValueError):m.verify_runner(cfg,read,lambda sha:proof['runner_workflow_blob'])
    def test_future_unavailable_log_refused(self):
        def read(path,raw=False):
            if path.endswith('/logs'):raise ValueError('unavailable')
            return self.read(path,raw)
        with self.assertRaises(ValueError):m.verify_runner(self.cfg,read,lambda sha:'b'*40)
if __name__=='__main__':unittest.main()
