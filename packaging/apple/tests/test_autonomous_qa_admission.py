import importlib.util
from pathlib import Path
import tempfile
import json
import unittest

spec=importlib.util.spec_from_file_location('admission',Path(__file__).resolve().parents[1]/'autonomous-qa-admission.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
D='a'*64;S='a'*40

class AdmissionTests(unittest.TestCase):
    def setUp(self):
        self.cfg={'schema':1,'admitted':True,'standing_policy':{'epoch':D,'owner_receipt_sha256':D,'exclusive_uploader':True,'audience':'INTERNAL_ONLY','active':True,'environment_id':32217001899,'branch_policy_id':72734280},'baseline':{'app_record':'123','bundle':'org.ocfproject.ocf','team':'B4N594FPL6','platform':'IOS','version':'0.1.0','maximum_allocated':285,'completed':{},'uploads':[],'evidence_sha256':D},'ledger':{'immutable_rule':2,'pinned_rules':{'direct_blob_immutability_proof':D},'capability_receipt_sha256':D},'candidate':{'source':S,'tag':'v0.1.0-alpha.286','build':286,'release_receipt_sha256':D,'ci_receipt_sha256':D,'runner_receipt_sha256':D,'runner_label':'macos-26-intel','ci_head':S,'ci_check_ids':[1,2,3],'runner_job_id':1}}
        self.env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','OCF_AUTONOMOUS_QA_ENABLED':'true','OCF_AUTONOMOUS_QA_UPLOAD_ENABLED':'true','OCF_INTERNAL_QA_SCOPE':'owner-only-ios-autonomous','OCF_REVIEWED_SHA':S,'OCF_APPLE_VERSION':'0.1.0','OCF_APPLE_BUILD_NUMBER':'286','OCF_APPROVED_WORKFLOW_SHA':S,'GITHUB_SHA':S,'GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/apple-autonomous-qa.yml@refs/heads/main','GITHUB_RUN_ID':'1'}
    def read(self,cfg):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'policy.json';p.write_text(json.dumps(cfg));return a.read_policy(p)
    def dynamic(self,change=None,env_change=None):
        candidate=self.cfg['candidate']|(change or {});env=self.env|{'OCF_AUTONOMOUS_CANDIDATE_RECEIPT':json.dumps(candidate,sort_keys=True,separators=(',',':'))}|(env_change or {})
        policy=self.read(self.cfg|{'candidate':None});policy['candidate']=a.candidate_receipt(env,policy['baseline']);return policy,env
    def test_default_unadmitted_hold_and_actual_standing_policy_shape(self):
        with self.assertRaises(ValueError):self.read({'schema':1,'admitted':False,'standing_policy':None,'baseline':None,'ledger':None,'candidate':None})
        import json
        current=json.loads(a.POLICY.read_text());self.assertIsNone(current['candidate']);self.assertTrue(current['standing_policy']['exclusive_uploader'])
        if current['ledger']['pinned_rules']['direct_blob_immutability_proof'] is None:
            with self.assertRaises(ValueError):a.read_policy()
        else:self.assertTrue(a.read_policy()['admitted'])
    def test_exact_standing_candidate_context(self):
        cfg,env=self.dynamic();self.assertEqual(a.check_context(cfg,env),S)
        for patch in ({'GITHUB_RUN_ATTEMPT':'2'},{'GITHUB_REF':'refs/heads/other'},{'OCF_AUTONOMOUS_QA_UPLOAD_ENABLED':'false'},{'OCF_APPLE_BUILD_NUMBER':'285'},{'OCF_APPLE_BUNDLE_ID':'org.ocfproject.ocfPreview'}):
            with self.assertRaises(ValueError):a.check_context(cfg,env|patch)
    def test_missing_evidence_wrong_audience_or_static_candidate_rejected(self):
        base=self.cfg|{'candidate':None}
        for change in ({'admitted':False},{'baseline':None},{'ledger':None},{'standing_policy':self.cfg['standing_policy']|{'audience':'APP_STORE_ELIGIBLE'}},{'candidate':self.cfg['candidate']}):
            with self.assertRaises(ValueError):self.read(base|change)
        for change in ({'build':285},{'runner_label':'macos-15'},{'ci_check_ids':[1]},{'ci_check_ids':[1,1,2]},{'source':'b'*40},{'tag':'v0.2.0-alpha.286'},{'extra':'unexpected'},{'runner_receipt_sha256':'forged'},{'ci_receipt_sha256':'forged'}):
            with self.assertRaises(ValueError):self.dynamic(change)
        with self.assertRaises(ValueError):self.dynamic(env_change={'OCF_AUTONOMOUS_CANDIDATE_RECEIPT':'{}'})
        raw=json.dumps(self.cfg['candidate'],sort_keys=True,separators=(',',':'));dup=raw[:-1]+',"build":286}'
        with self.assertRaises(ValueError):self.dynamic(env_change={'OCF_AUTONOMOUS_CANDIDATE_RECEIPT':dup})
        with self.assertRaises(ValueError):self.dynamic(env_change={'OCF_AUTONOMOUS_CANDIDATE_RECEIPT':'x'*4097})
        with self.assertRaises(ValueError):self.read(base|{'standing_policy':self.cfg['standing_policy']|{'active':False}})
        with self.assertRaises(ValueError):self.read(base|{'baseline':self.cfg['baseline']|{'version':'0.2.0'}})
    def test_actual_dedicated_environment_drift_refused(self):
        from types import SimpleNamespace
        standing=self.cfg['standing_policy']
        env={'id':32217001899,'name':'apple-internal-qa-autonomous','can_admins_bypass':False,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'branch_policy'}]}
        branch={'total_count':1,'branch_policies':[{'id':72734280,'name':'main','type':'branch'}]}
        def run(e,b):
            def fake(args,**kwargs):
                self.assertIn('Cache-Control: no-cache, no-store',args);self.assertIn('?ocf_probe=',args[-1]);return SimpleNamespace(returncode=0,stdout=json.dumps(b if '/deployment-branch-policies?' in args[-1] else e).encode())
            return fake
        a.verify_dedicated_environment(standing,run(env,branch))
        for changed in (env|{'can_admins_bypass':True},env|{'id':1},env|{'protection_rules':[{'type':'required_reviewers'}]}):
            with self.assertRaises(ValueError):a.verify_dedicated_environment(standing,run(changed,branch))
        with self.assertRaises(ValueError):a.verify_dedicated_environment(standing,run(env,branch|{'branch_policies':[{'id':72734280,'name':'other','type':'branch'}]}))
    def test_next_release_reuses_same_standing_policy_without_main_edit(self):
        cfg,env=self.dynamic({'source':'b'*40,'build':287,'tag':'v0.1.0-alpha.287'}, {'OCF_REVIEWED_SHA':'b'*40,'OCF_APPLE_BUILD_NUMBER':'287'})
        self.assertEqual(a.check_context(cfg,env),S)
        self.assertEqual(cfg['standing_policy'],self.cfg['standing_policy'])
        self.assertEqual(self.read(self.cfg|{'candidate':None})['candidate'],None)

if __name__=='__main__':unittest.main()
