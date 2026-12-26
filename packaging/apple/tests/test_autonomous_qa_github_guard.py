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
        guard.verify_rulesets(self.creation,self.immutable)
        for patch in ({'id':1},{'enforcement':'disabled'},{'target':'branch'},{'bypass_actors':[{'actor_id':15368}]},{'rules':[{'type':'deletion'}]},{'conditions':{'ref_name':{'include':['~ALL'],'exclude':[]}}}):
            with self.assertRaises(ValueError):guard.verify_rulesets(self.creation,self.immutable|patch)
        for patch in ({'bypass_actors':[]},{'bypass_actors':self.creation['bypass_actors']+[{'actor_id':1}]},{'rules':[{'type':'creation'},{'type':'update'}]}):
            with self.assertRaises(ValueError):guard.verify_rulesets(self.creation|patch,self.immutable)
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
        c=self.creation|{'updated_at':'2026-12-26T12:00:00Z'}; i=self.immutable|{'updated_at':'2026-12-26T12:01:00Z'}
        public=lambda r:{key:value for key,value in r.items() if key!='bypass_actors'}
        guard.verify_pinned_public_rules(public(c),public(i),c,i)
        for changed in (public(c)|{'updated_at':'2026-12-26T12:10:00Z'},public(c)|{'enforcement':'disabled'},c|{'bypass_actors':[]}):
            with self.assertRaises(ValueError):guard.verify_pinned_public_rules(changed,public(i),c,i)
        with self.assertRaises(ValueError):guard.verify_pinned_public_rules(public(c),public(i),c,i|{'bypass_actors':[{'actor_type':'Integration','actor_id':1}]})
    def test_no_rule_read_is_no_admission(self):
        with self.assertRaises(ValueError):guard.verify_remote_protection(1,2,lambda *_a,**_k:SimpleNamespace(returncode=1,stdout=b''))

if __name__=='__main__':unittest.main()
