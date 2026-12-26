import importlib.util
from pathlib import Path
import tempfile
import json
import unittest

spec=importlib.util.spec_from_file_location('admission',Path(__file__).resolve().parents[1]/'autonomous-qa-admission.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
D='a'*64;S='a'*40

class AdmissionTests(unittest.TestCase):
    def setUp(self):
        self.cfg={'schema':1,'admitted':True,'standing_policy':{'epoch':D,'owner_receipt_sha256':D,'exclusive_uploader':True,'audience':'INTERNAL_ONLY','active':True},'baseline':{'app_record':'123','bundle':'org.ocfproject.ocf','team':'B4N594FPL6','platform':'IOS','version':'0.1.0','maximum_allocated':285,'completed':{},'uploads':[],'evidence_sha256':D},'ledger':{'creation_rule':1,'immutable_rule':2,'pinned_rules':None,'capability_receipt_sha256':D},'candidate':{'source':S,'tag':'v0.1.0-alpha.286','build':286,'release_receipt_sha256':D,'ci_receipt_sha256':D,'runner_receipt_sha256':D,'runner_label':'macos-26-intel','ci_head':S,'ci_check_ids':[1,2,3],'runner_job_id':1}}
        self.env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','OCF_AUTONOMOUS_QA_ENABLED':'true','OCF_AUTONOMOUS_QA_UPLOAD_ENABLED':'true','OCF_INTERNAL_QA_SCOPE':'owner-only-ios-autonomous','OCF_REVIEWED_SHA':S,'OCF_APPLE_VERSION':'0.1.0','OCF_APPLE_BUILD_NUMBER':'286','OCF_APPROVED_WORKFLOW_SHA':S,'GITHUB_SHA':S,'GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/apple-autonomous-qa.yml@refs/heads/main','GITHUB_RUN_ID':'1'}
    def read(self,cfg):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'policy.json';p.write_text(json.dumps(cfg));return a.read_policy(p)
    def test_actual_default_hold(self):
        with self.assertRaises(ValueError):a.read_policy()
    def test_exact_standing_candidate_context(self):
        self.assertEqual(a.check_context(self.read(self.cfg),self.env),S)
        for patch in ({'GITHUB_RUN_ATTEMPT':'2'},{'GITHUB_REF':'refs/heads/other'},{'OCF_AUTONOMOUS_QA_UPLOAD_ENABLED':'false'},{'OCF_APPLE_BUILD_NUMBER':'285'},{'OCF_APPLE_BUNDLE_ID':'org.ocfproject.ocfPreview'}):
            with self.assertRaises(ValueError):a.check_context(self.cfg,self.env|patch)
    def test_missing_evidence_wrong_audience_or_candidate_rejected(self):
        for change in ({'admitted':False},{'baseline':None},{'ledger':None},{'standing_policy':self.cfg['standing_policy']|{'audience':'APP_STORE_ELIGIBLE'}},{'candidate':self.cfg['candidate']|{'build':285}},{'candidate':self.cfg['candidate']|{'runner_label':'macos-15'}}):
            with self.assertRaises(ValueError):self.read(self.cfg|change)

if __name__=='__main__':unittest.main()
