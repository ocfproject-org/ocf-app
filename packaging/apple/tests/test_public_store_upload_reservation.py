import importlib.util
import json
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import patch

P=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('reservation',P/'public-store-upload-reservation.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
S='a'*40;C='b'*40;D='c'*64

class PublicReservation(unittest.TestCase):
    def env(self,platform):
        wf='apple-testflight.yml' if platform=='IOS' else 'apple-mac-app-store.yml'
        return {'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':m.REPO+'/.github/workflows/'+wf+'@refs/heads/main','GITHUB_SHA':C,'GITHUB_RUN_ID':'12','OCF_APPLE_VERSION':'1.0','OCF_APPLE_PUBLIC_STORE_VERSION':'1.0','OCF_APPROVED_WORKFLOW_SHA':C,'OCF_REVIEWED_SHA':S,'OCF_APPLE_BUILD_NUMBER':'365','OCF_PUBLIC_UPLOAD_REQUESTED':'true','OCF_PUBLIC_UPLOAD_ENABLED':'true','OCF_PUBLIC_COMPETING_UPLOAD_ENABLED':'false'}

    def test_exact_context_and_disabled_policy(self):
        for platform in m.WORKFLOWS:
            e=self.env(platform)
            self.assertEqual(m.context(platform,e),(C,S,'365'))
            for bad in ({'GITHUB_RUN_ATTEMPT':'2'},{'OCF_PUBLIC_UPLOAD_REQUESTED':'false'},{'OCF_PUBLIC_COMPETING_UPLOAD_ENABLED':'true'}):
                with self.assertRaises(ValueError):m.context(platform,e|bad)
            with self.assertRaises(ValueError):m.policy(platform,S,'365')
        cfg=json.loads((P/'public-store-upload-policy.json').read_text())
        cfg['platforms']['IOS'].update(admitted=True,source=S,build='365',exclusive_uploader=True,authority_receipt_sha256=D,known_burns=['363'])
        with tempfile.TemporaryDirectory() as t:
            f=Path(t)/'policy.json';f.write_text(json.dumps(cfg))
            self.assertEqual(m.policy('IOS',S,'365',f)['known_burns'],['363'])
            for bad in ({'exclusive_uploader':False},{'known_burns':['365']},{'authority_receipt_sha256':None}):
                original=cfg['platforms']['IOS'].copy()
                cfg['platforms']['IOS'].update(bad);f.write_text(json.dumps(cfg))
                with self.assertRaises(ValueError):m.policy('IOS',S,'365',f)
                cfg['platforms']['IOS']=original

    def test_independent_live_scope_and_review(self):
        e=json.loads((P/'mac-app-store-signed-proof-policy.json').read_text())['environment']
        def reader(path):
            if path.startswith('actions/runs?'):return {'total_count':0,'workflow_runs':[]}
            if path.endswith('deployment-branch-policies'):return {'total_count':1,'branch_policies':[{'id':e['branch_policy_id'],'name':'main','type':'branch'}]}
            return {'id':e['id'],'name':'apple-testflight','can_admins_bypass':False,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'branch_policy'},{'type':'required_reviewers','reviewers':[{'type':'User','reviewer':{'id':e['reviewer_id'],'login':e['required_reviewers'][0]}}]}]}
        m.independent_exclusive('IOS',12,reader)
        def competing(path):
            if path.startswith('actions/runs?'):return {'total_count':1,'workflow_runs':[{'path':'.github/workflows/apple-autonomous-qa.yml','id':13}]}
            return reader(path)
        with self.assertRaises(ValueError):m.independent_exclusive('IOS',12,competing)
        def incomplete(path):
            if path.startswith('actions/runs?'):return {'total_count':2,'workflow_runs':[]}
            return reader(path)
        with self.assertRaises(ValueError):m.independent_exclusive('IOS',12,incomplete)
        def bypass(path):
            r=reader(path)
            if path=='environments/apple-testflight':r['can_admins_bypass']=True
            return r
        with self.assertRaises(ValueError):m.independent_exclusive('IOS',12,bypass)

    def test_immutable_allocation_readback_and_no_repeat(self):
        expected=m.row('IOS',C,S,'365',12,D);obj='d'*40
        def command(*args,**kwargs):
            if args[0]=='fetch':return types.SimpleNamespace(stdout=b'')
            if args[:2]==('cat-file','-t'):return types.SimpleNamespace(stdout=b'blob\n')
            if args[:2]==('cat-file','blob'):return types.SimpleNamespace(stdout=m.canonical(expected))
            raise AssertionError(args)
        with patch.object(m,'refs',return_value={'363':'e'*40,'365':obj}),patch.object(m,'git',side_effect=command):
            self.assertEqual(m.readback('IOS',expected),['363'])
            with self.assertRaises(ValueError):m.reserve('IOS',expected)
            with self.assertRaises(ValueError):m.readback('IOS',expected|{'run':13})
        with patch.object(m,'refs',return_value={'365':obj,'366':'e'*40}),patch.object(m,'git',side_effect=command):
            with self.assertRaises(ValueError):m.readback('IOS',expected)

    def test_prior_burn_no_send_requires_exact_never_started_step(self):
        record=m.row('IOS',C,S,'363',10,D)
        def command(*args,**kwargs):
            if args[0]=='fetch':return types.SimpleNamespace(stdout=b'')
            if args[:2]==('cat-file','-t'):return types.SimpleNamespace(stdout=b'blob\n')
            return types.SimpleNamespace(stdout=m.canonical(record))
        def reader(path):
            if path.startswith('actions/runs/10/jobs'):
                return {'total_count':1,'jobs':[{'name':'candidate','run_id':10,'head_sha':C,'status':'completed','steps':[{'name':'Validate with Apple and upload the verified IPA','status':'completed','conclusion':'skipped'}]}]}
            return {'id':10,'head_sha':C,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'path':'.github/workflows/apple-testflight.yml','status':'completed'}
        with patch.object(m,'git',side_effect=command):
            self.assertTrue(m.no_send_prior('IOS','363','d'*40,reader))
            def started(path):
                data=reader(path)
                if 'jobs' in path:data['jobs'][0]['steps'][0]['conclusion']='failure'
                return data
            self.assertFalse(m.no_send_prior('IOS','363','d'*40,started))
            def wrong(path):
                data=reader(path)
                if 'jobs' not in path:data['run_attempt']=2
                return data
            with self.assertRaises(ValueError):m.no_send_prior('IOS','363','d'*40,wrong)

    def test_upload_orders_real_validation_and_one_send(self):
        root=P.parents[1]
        for name,plat,packet in [('signing.sh','IOS','ipa'),('mac-app-store-signing.sh','MAC_OS','pkg')]:
            src=(P/name).read_text().split('  upload)')[1].split('  cleanup)')[0]
            a=src.index('public-store-build-asc.py" "$key" preflight '+plat)
            b=src.index('altool --validate-app');c=src.index('public-store-upload-reservation.py" verify '+plat,a+1)
            d=src.index('altool --upload-app');e=src.index('await-eligible '+plat)
            self.assertTrue(a<b<c<d<e)
            self.assertEqual(src.count('altool --upload-app'),1)
            self.assertEqual(src.count('altool --validate-app'),1)
            self.assertEqual(src.count('preflight '+plat),1)
        for name in ('apple-testflight.yml','apple-mac-app-store.yml'):
            wf=(root/'.github/workflows'/name).read_text()
            reserve=wf.split('  reserve-once:\n')[1].split('  candidate:\n')[0]
            self.assertNotIn('environment:',reserve)
            self.assertNotIn('secrets.',reserve)
            self.assertIn('contents: write',reserve)
            self.assertIn('needs.reserve-once.result',wf)
            self.assertIn('environment: apple-testflight',wf)
