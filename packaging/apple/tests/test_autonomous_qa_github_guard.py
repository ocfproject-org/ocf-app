import copy
import importlib.util
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest

spec=importlib.util.spec_from_file_location('guard',Path(__file__).resolve().parents[1]/'autonomous-qa-github-guard.py');guard=importlib.util.module_from_spec(spec);spec.loader.exec_module(guard)
S='a'*40

class GuardTest(unittest.TestCase):
    def setUp(self):
        common={'target':'tag','enforcement':'active','conditions':{'ref_name':{'include':[guard.PATTERN],'exclude':[]}}}
        self.creation=common|{'id':1,'rules':[{'type':'creation'}],'bypass_actors':[{'actor_id':15368,'actor_type':'Integration','bypass_mode':'always'}]}
        self.immutable=copy.deepcopy(common)|{'id':2,'rules':[{'type':'update','parameters':{'update_allows_fetch_and_merge':False}},{'type':'deletion'}],'bypass_actors':[]}
    def test_exact_rules_and_weakened_variants(self):
        guard.verify_immutable_rule(self.immutable)
        for patch in ({'enforcement':'disabled'},{'target':'branch'},{'bypass_actors':[{'actor_id':15368}]},{'rules':[{'type':'deletion'}]},{'conditions':{'ref_name':{'include':['~ALL'],'exclude':[]}}}):
            with self.assertRaises(ValueError):guard.verify_immutable_rule(self.immutable|patch)
    def test_attestation_exact_scope_and_fail_closed(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'row.json';p.write_text(json.dumps({'writer_workflow':S},sort_keys=True,separators=(',',':')))
            def run(args,**kw):
                self.assertIn('--deny-self-hosted-runners',args)
                for flag,value in (('--source-ref','refs/heads/main'),('--signer-workflow',guard.WORKFLOW),('--source-digest',S),('--signer-digest',S),('--repo',guard.REPO)):
                    self.assertEqual(args[args.index(flag)+1],value)
                return SimpleNamespace(returncode=0,stdout=b'[{"verificationResult":{}}]')
            guard.verify_attestation(p,S,run)
            for code,data in ((1,b'[]'),(0,b'[]')):
                with self.assertRaises(ValueError):guard.verify_attestation(p,S,lambda *_a,**_k:SimpleNamespace(returncode=code,stdout=data))
            with self.assertRaises(ValueError):guard.verify_attestation(p,'b'*40,run)
            p.write_text('{"writer_workflow": "'+S+'"}')
            with self.assertRaises(ValueError):guard.verify_attestation(p,S,run)
    def test_read_only_public_rule_receipt_omits_actors_but_detects_changes(self):
        baseline=self.immutable|{'updated_at':'2026-12-26T09:01:00.123-05:00'}
        public={key:value for key,value in baseline.items() if key!='bypass_actors'};public['updated_at']='2026-12-26T14:01:00.123Z'
        public['rules']=[{'type':'update'},{'type':'deletion'}]
        guard.verify_pinned_public_rule(public,baseline)
        for changed in (public|{'updated_at':'2026-12-26T14:10:00Z'},public|{'enforcement':'disabled'},public|{'bypass_actors':[{'actor_id':1}]}):
            with self.assertRaises(ValueError):guard.verify_pinned_public_rule(changed,baseline)
        with self.assertRaises(ValueError):guard.verify_pinned_public_rule(public,baseline|{'bypass_actors':[{'actor_type':'Integration','actor_id':1}]})
    def test_no_rule_read_is_no_admission_and_nonce_used(self):
        def run(args,**kw):
            self.assertIn('Cache-Control: no-cache, no-store',args);self.assertIn('?ocf_probe=',args[-1]);return SimpleNamespace(returncode=1,stdout=b'')
        with self.assertRaises(ValueError):guard.verify_remote_pinned_protection(self.immutable,run)
