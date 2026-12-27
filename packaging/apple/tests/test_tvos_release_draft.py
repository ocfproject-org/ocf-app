# SPDX-License-Identifier: Apache-2.0
"""No-network, no-secret TV protected release fixtures; no fake signed native result."""
import copy
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[3]
DRAFT=ROOT/'packaging/apple/tvos-release-draft'
sys.path.insert(0,str(DRAFT));sys.dont_write_bytecode=True
import admission as a
import provider as p
import payload as q

H='a'*64;S='b'*40;W='c'*40
NOW=dt.datetime(2026,12,27,tzinfo=dt.timezone.utc)

def admitted():
    d=a.read_policy();d.update(admitted=True,upload_admitted=True,version_record_id="fixture-v1",environment_id=111,environment_branch_policy_id=222,final_privacy_review_sha256=H,
        candidate={'source':S,'build':'17','unsigned_artifact_sha256':H,'unsigned_run':1,'unsigned_job':2,'unsigned_head':S,'unsigned_artifact':3,'unsigned_receipt_sha256':H,'native_product_head':S,'native_product_run':7,'native_product_job':8,'native_product_artifact':9,'native_product_artifact_sha256':H},
        profile_admission={'type':'TVOS_APP_STORE','state':'ACTIVE','uuid':'11111111-1111-1111-1111-111111111111','cms_sha256':H,'certificate_sha256':hashlib.sha256(b'fixture cert not valid').hexdigest(),'provider_receipt_sha256':H},
        signed_proof={'source':S,'build':'17','workflow':W,'run':4,'job':5,'receipt_sha256':H,'artifact':6,'artifact_sha256':H});return d

def environment(mode='upload'):
    return {'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':a.REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch',
            'GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':a.REPO+'/'+a.WORKFLOW+'@refs/heads/main','OCF_TVOS_SIGNING_ENABLED':'true','OCF_TVOS_UPLOAD_ENABLED':'true',
            'OCF_TVOS_SOURCE_SHA':S,'OCF_TVOS_BUILD':'17','OCF_TVOS_VERSION':'1.0','GITHUB_SHA':W,'OCF_APPROVED_WORKFLOW_SHA':W,'GITHUB_RUN_ID':'900','OCF_TVOS_MODE':mode}

def profiles():
    return {'UUID':admitted()['profile_admission']['uuid'],'TeamIdentifier':[a.TEAM],'ApplicationIdentifierPrefix':[a.TEAM],'Platform':['tvOS'],
            'CreationDate':NOW-dt.timedelta(days=1),'ExpirationDate':NOW+dt.timedelta(days=1),'DeveloperCertificates':[b'fixture cert not valid'],
            'Entitlements':{'application-identifier':q.APPID,'com.apple.developer.team-identifier':a.TEAM,'get-task-allow':False,'beta-reports-active':True,'keychain-access-groups':[a.TEAM+'.*']}}

def history(builds=(),uploads=(),groups=(),version=None):
    def read(key,path,params):
        if path=='/v1/apps':return [{'id':a.APP,'attributes':{'bundleId':a.BUNDLE}}]
        if path.endswith('/appStoreVersions'):
            assert params['filter[platform]']=='TV_OS' and params['filter[versionString]']=='1.0'
            return [{'id':'fixture-v1','attributes':version or {'platform':a.PLATFORM,'versionString':a.VERSION,'appStoreState':'PREPARE_FOR_SUBMISSION','releaseType':'AFTER_APPROVAL'}}]
        if path.endswith('/betaGroups'):return list(groups)
        if path=='/v1/builds':
            assert params['filter[preReleaseVersion.platform]']=='TV_OS';return list(builds)
        if path.endswith('/buildUploads'):
            assert params['filter[platform]']=='TV_OS';return list(uploads)
        raise AssertionError(path)
    return read

def build(n,state='VALID',audience=a.AUDIENCE):return {'attributes':{'version':n,'processingState':state,'buildAudienceType':audience,'expired':False}}
def upload(n,platform=a.PLATFORM):return {'attributes':{'platform':platform,'cfBundleShortVersionString':a.VERSION,'cfBundleVersion':n,'state':{'state':'PROCESSING'}}}

class TVSource(unittest.TestCase):
    def test_default_policy_dormant(self):
        with self.assertRaises(ValueError):a.context(environment(),a.read_policy(),True)
        self.assertFalse((ROOT/a.WORKFLOW).exists());self.assertFalse((ROOT/a.CANDIDATE_PROOF).exists())
        self.assertFalse(a.read_policy()['admitted']);self.assertFalse(a.read_policy()['upload_admitted'])
    def test_exact_context_and_proof(self):
        self.assertEqual(a.context(environment(),admitted(),True)['build'],'17')
        self.assertEqual(a.context(environment('proof'),admitted())['source'],S)
        for k in environment():
            e=environment();e[k]='bad'
            with self.subTest(k=k),self.assertRaises(ValueError):a.context(e,admitted(),True)
        for k,v in [('candidate',None),('signed_proof',None),('upload_admitted',False),('admitted',False),('version','0.1.0'),('team','other'),('platform','IOS'),('final_privacy_review_sha256',None),('profile_admission',None)]:
            d=admitted();d[k]=v
            with self.subTest(k=k),self.assertRaises(ValueError):a.context(environment(),d,True)
    def test_actual_metadata_roles_and_evidence_fixture(self):
        d=admitted();c=d['candidate'];e=environment()
        table={
            'environments/'+a.ENV:{'id':111,'name':a.ENV,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'branch_policy'}]},
            'environments/'+a.ENV+'/deployment-branch-policies':{'total_count':1,'branch_policies':[{'id':222,'name':'main','type':'branch'}]},
            'actions/runs/1':{'head_sha':S,'path':a.CANDIDATE_PROOF,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'conclusion':'success','status':'completed'},
            'actions/jobs/2':{'run_id':1,'name':'unsigned-archive','conclusion':'success','steps':[{'name':'Archive exact native device payload and compile actual layered assets (no signing)','conclusion':'success'}]},
            'actions/artifacts/3':{'digest':'sha256:'+H,'name':'tvos-distribution-unsigned-archive-evidence','expired':False,'workflow_run':{'id':1}},
            'actions/runs/7':{'head_sha':S,'path':a.CANDIDATE_PROOF,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'conclusion':'success','status':'completed'},
            'actions/jobs/8':{'run_id':7,'name':'product-native','conclusion':'success','steps':[{'name':'Build actual native tvOS product and run real Simulator remote tests','conclusion':'success'}]},
            'actions/artifacts/9':{'digest':'sha256:'+H,'name':'tvos-native-product-evidence','expired':False,'workflow_run':{'id':7}},
            'actions/runs/4':{'head_sha':W,'path':a.WORKFLOW,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'conclusion':'success','status':'completed'},
            'actions/jobs/5':{'run_id':4,'name':'signed-candidate','conclusion':'success','steps':[{'name':n,'conclusion':'success'} for n in ('Build and verify private signed tvOS candidate','Require signed proof witness without uploading','Destroy private signing state')]},
            'actions/artifacts/6':{'name':'tvos-private-signed-proof-receipt','digest':'sha256:'+H,'expired':False,'workflow_run':{'id':4}},
        }
        unsigned={'source':S,'review_only':True,'store_upload_allowed':False,'product':{'CFBundleIdentifier':a.BUNDLE,'CFBundleSupportedPlatforms':['AppleTVOS']}}
        signed={'source':S,'workflow':W,'run':4,'mode':'proof','app':a.APP,'platform':a.PLATFORM,'version':a.VERSION,'build':'17','signed_archive_verified':True,'signed_payload_verified':True,'provider_upload_verified':False,'ipa_sha256':H}
        def fixture_git(*args):
            raw=(W if args==('rev-parse','HEAD') else 'https://github.com/'+a.REPO if args==('remote','get-url','origin') else S).encode()
            return subprocess.CompletedProcess([],0,stdout=raw)
        with patch.object(a,'policy_receipts'),patch.object(a,'artifact_receipt',side_effect=lambda i,*_:unsigned if i==3 else signed),patch.object(a,'git',side_effect=fixture_git):
            a.metadata(d,c,e,True,read=table.__getitem__)
            for path,key,bad in [('environments/'+a.ENV,'id',999),('actions/runs/1','head_branch','other'),('actions/jobs/2','conclusion','failure'),('actions/artifacts/3','expired',True),('actions/jobs/8','steps',[]),('actions/artifacts/9','digest','sha256:bad'),('actions/runs/4','run_attempt',2),('actions/jobs/5','steps',[]),('actions/artifacts/6','expired',True)]:
                fake=copy.deepcopy(table);fake[path][key]=bad
                with self.subTest(path=path,key=key),self.assertRaises(ValueError):a.metadata(d,c,e,True,read=fake.__getitem__)
    def test_ledger_exact_platform_and_version(self):
        row=a.row(environment(),admitted());self.assertEqual(a.ref(row),'refs/tags/ocf-apple-ledger/v1/tv-upload-app-6852250373-1.0-17')
        self.assertEqual(row['platform'],'TV_OS');self.assertEqual(row['source'],S)
        with patch.object(a,'git',return_value=subprocess.CompletedProcess([],0,stdout=(('a'*40)+'\t'+a.ref(row)+'\n').encode())):
            with self.assertRaises(ValueError):a.previous_burns(row)
        with patch.object(a,'git',return_value=subprocess.CompletedProcess([],0,stdout=(('a'*40)+'\t'+a.ref(row).replace('-17','-18')+'\n').encode())):
            with self.assertRaises(ValueError):a.previous_burns(row)
    def test_provider_rejects_wrong_platform_collision_scope_and_unresolved_burn(self):
        p.preflight(None,'17',history(builds=[build('16')]),prior={'16'},version_id='fixture-v1')
        with self.assertRaises(ValueError):p.preflight(None,'17',history(),version_id='wrong')
        for kwargs in ({'builds':[build('17')]},{'uploads':[upload('17')]},{'uploads':[upload('16','IOS')]},{'groups':[{'attributes':{'hasAccessToAllBuilds':True}}]}, {'version':{'platform':'IOS'}}):
            with self.subTest(kwargs=kwargs),self.assertRaises(ValueError):p.preflight(None,'17',history(**kwargs))
        with self.assertRaises(ValueError):p.preflight(None,'17',history(),prior={'16'})
        with self.assertRaises(ValueError):p.preflight(None,'17',history(builds=[build('16','PROCESSING')]),prior={'16'})
        with self.assertRaises(ValueError):p.preflight(None,'17',lambda *_: (_ for _ in ()).throw(p.asc.ScopeMismatch('fixture denial')))
        with self.assertRaises(ValueError):p.scope_entry('/v1/apps/123/buildUploads')
        self.assertTrue(p.scope_entry(f'/v1/apps/{a.APP}/buildUploads',{'filter[platform]':'TV_OS'}).startswith('GET '))
    def test_provider_reconcile_only_valid_correct_audience(self):
        self.assertFalse(p.reconcile(None,'17',history(uploads=[upload('17')])))
        self.assertFalse(p.reconcile(None,'17',history(builds=[build('17','PROCESSING')])))
        self.assertTrue(p.reconcile(None,'17',history(builds=[build('17')],uploads=[upload('17')])))
        for b in (build('17','FAILED'),build('17','VALID','INTERNAL_ONLY')):
            with self.assertRaises(ValueError):p.reconcile(None,'17',history(builds=[b]))
    def test_profile_cms_semantics(self):
        profile=profiles();cfg=admitted()['profile_admission'];q.check_profile(profile,cfg,NOW)
        for k,v in [('Platform',['iOS']),('UUID','bad'),('TeamIdentifier',['OTHER']),('ProvisionedDevices',['fake']),('ProvisionsAllDevices',True),('ExpirationDate',NOW),('DeveloperCertificates',[b'wrong'])]:
            bad=copy.deepcopy(profile);bad[k]=v
            with self.subTest(k=k),self.assertRaises(ValueError):q.check_profile(bad,cfg,NOW)
        bad=copy.deepcopy(profile);bad['Entitlements']['application-identifier']=a.TEAM+'.*'
        with self.assertRaises(ValueError):q.check_profile(bad,cfg,NOW)
    def test_actual_entitlements_deny_extra_capability(self):
        e=profiles()['Entitlements'];actual={**e,'keychain-access-groups':[q.APPID]};q.check_entitlements(actual,e)
        for k,v in [('get-task-allow',True),('aps-environment','production'),('com.apple.developer.associated-domains',['applinks:example.test']),('keychain-access-groups',[a.TEAM+'.other'])]:
            with self.subTest(k=k),self.assertRaises(ValueError):q.check_entitlements({**actual,k:v},e)
    def test_candidate_identity_and_shared_target(self):
        i={'CFBundleIdentifier':a.BUNDLE,'CFBundleShortVersionString':a.VERSION,'CFBundleVersion':'17','CFBundleExecutable':q.NAME,'UIDeviceFamily':[3],'CFBundleSupportedPlatforms':['AppleTVOS'],'CFBundleDisplayName':'Open Consciousness Functions','CFBundleIcons':{'CFBundlePrimaryIcon':'App Icon'}};q.check_info(i,'17')
        with self.assertRaises(ValueError):q.check_info({**i,'UIDeviceFamily':[1]},'17')
        d=ROOT/'tvos/distribution';u=(d/'OCFTVDistribution.xcodeproj/project.pbxproj').read_text();s=(d/'OCFTVSigned.xcodeproj/project.pbxproj').read_text()
        # Same file references and native inputs: only target UUID/project and guard/signing policy differ.
        self.assertEqual(re.findall(r'path = "?([^;]*?\.(?:swift|wav|flac|png|json|xcprivacy|xcassets))"?;',u),re.findall(r'path = "?([^;]*?\.(?:swift|wav|flac|png|json|xcprivacy|xcassets))"?;',s))
        self.assertIn('check-build-context.sh',u);self.assertIn('check-signed-context.sh',s)
        self.assertIn('CODE_SIGNING_ALLOWED = NO;',u);self.assertIn('CODE_SIGNING_ALLOWED = YES;',s)
        self.assertEqual((d/'SignedRelease.xcconfig').read_text().count('#include "Release.xcconfig"'),1)
        scheme=ET.parse(d/'OCFTVSigned.xcodeproj/xcshareddata/xcschemes/OCFTVSigned.xcscheme').getroot();self.assertEqual(scheme.find('BuildAction/BuildActionEntries/BuildActionEntry').get('buildForRunning'),'NO')
        result=subprocess.run(['bash',str(d/'check-signed-context.sh')],env={},capture_output=True);self.assertNotEqual(result.returncode,0)
    def test_workflow_draft_and_secret_boundaries(self):
        text=(DRAFT/'apple-tvos-store-autonomous.yml.in').read_text();sign=(DRAFT/'signing.sh').read_text()
        self.assertIn('workflow_dispatch:',text);self.assertNotIn('pull_request:',text);self.assertNotIn('push:',text)
        self.assertIn('github.ref_protected',text);self.assertIn('github.run_attempt == 1',text)
        self.assertNotIn('secrets.',text.split('  reserve-once:')[1].split('  signed-candidate:')[0]);self.assertIn('secrets.APPLE_TVOS_APP_STORE_PROVISIONING_PROFILE_BASE64',text)
        self.assertEqual(sign.count('altool --upload-app'),1);self.assertIn('admission.py" reserved',sign);self.assertNotIn('-allowProvisioningUpdates',sign)
        self.assertNotIn('upload-artifact',sign);self.assertIn('signed-receipt.json',text)
        self.assertIn('if: always()',text);self.assertIn('Destroy private signing state',text)
        proof=(DRAFT/'apple-tvos-protected-candidate-proof.yml.in').read_text()
        self.assertNotIn('secrets.',proof);self.assertNotIn('environment:',proof);self.assertIn('github.ref_protected',proof);self.assertIn('tvos-product-rehearsal.sh',proof);self.assertIn('tvos-distribution-archive-proof.sh',proof)

if __name__=='__main__':unittest.main()
