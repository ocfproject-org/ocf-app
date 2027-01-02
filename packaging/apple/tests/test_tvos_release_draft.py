# SPDX-License-Identifier: Apache-2.0
"""No-network, no-secret TV protected release fixtures; no fake signed native result."""
import copy
import datetime as dt
import hashlib
import json
import io
import struct
import zipfile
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
    d=a.read_policy();d.update(admitted=True,proof_only=False,upload_admitted=True,version_record_id="fixture-v1",environment_id=111,environment_branch_policy_id=222,final_privacy_review_sha256=H,
        candidate={'source':S,'build':'17','unsigned_artifact_sha256':H,'unsigned_run':1,'unsigned_job':2,'unsigned_head':S,'unsigned_artifact':3,'unsigned_receipt_sha256':H,'native_product_head':S,'native_product_run':1,'native_product_job':8,'native_product_artifact':9,'native_product_artifact_sha256':H},
        profile_admission={'type':'TVOS_APP_STORE','state':'ACTIVE','uuid':'11111111-1111-1111-1111-111111111111','cms_sha256':H,'certificate_sha256':hashlib.sha256(b'fixture cert not valid').hexdigest(),'provider_receipt_sha256':H,'provider_profile_id':'fixture-profile'},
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
    def test_prior_no_send_provider_preflight_has_existing_read_token(self):
        # The provider helper now rechecks actual prior GitHub metadata and
        # immutable reservation *inside* this read-only step. The token from
        # the earlier admission step does not carry over.
        template=(DRAFT/'apple-tvos-store-autonomous.yml.in').read_text()
        history=template.split('      - name: Authoritative TV provider GET history, never infer absence from denial\n')[1].split('  reserve-once:')[0]
        self.assertIn('GH_TOKEN: ${{ github.token }}',history)
        job=template.split('  provider-preflight:\n')[1].split('  reserve-once:')[0]
        self.assertIn('contents: read',job);self.assertIn('actions: read',job)
        self.assertNotIn('contents: write',job)
        if a.read_policy().get('proof_only') is False:
            self.assertEqual((ROOT/a.WORKFLOW).read_text(),template)
    def test_actual_policy_private_proof_only(self):
        d=a.read_policy();c=a.check_policy(d)
        if d.get('proof_only') is False:
            self.assertTrue(d['upload_admitted']);self.assertEqual(d['pending_upload_history_policy'],'OPTIONAL_EXACT_SCOPE_MISMATCH')
            self.assertEqual(a.check_policy(d,True),c)
            self.assertEqual((ROOT/a.WORKFLOW).read_bytes(),(DRAFT/'apple-tvos-store-autonomous.yml.in').read_bytes())
            review=(DRAFT/'activation-review.json').read_bytes();self.assertEqual(a.sha(review),d['proof_activation_review_sha256'])
            self.assertEqual(json.loads(review)['after'],{k:a.sha(subprocess.check_output(['git','-C',str(ROOT),'show','c6cc3e0135b320c51fc517aa805368953fdb840c:'+k])) for k in a.SIGNED_CONTROL_FILES})
            with patch.object(a,'git',return_value=subprocess.CompletedProcess([],0,stdout=subprocess.check_output(['git','-C',str(ROOT),'show',c['source']+':tvos/distribution/PrivacyInfo.xcprivacy']))):
                a.policy_receipts(d,c)
            return
        self.assertTrue(d['proof_only']);self.assertFalse(d['upload_admitted'])
        self.assertIsNone(d['final_privacy_review_sha256'])
        self.assertTrue((ROOT/a.WORKFLOW).is_file());self.assertTrue((ROOT/a.CANDIDATE_PROOF).is_file())
        with self.assertRaises(ValueError):a.check_policy(d,True)
        e=environment('proof');e.update(OCF_TVOS_SOURCE_SHA=c['source'],OCF_TVOS_BUILD=c['build'],OCF_TVOS_UPLOAD_ENABLED='')
        self.assertEqual(a.context(e,d),c)
        with self.assertRaises(ValueError):a.context({**e,'OCF_TVOS_UPLOAD_ENABLED':'true'},d)
        manifest=(ROOT/'tvos/distribution/PrivacyInfo.xcprivacy').read_bytes()
        with patch.object(a,'previous_burns',return_value=set(json.loads((DRAFT/'proof-build-review.json').read_text())['ledger_burns'])), patch.object(a,'git',return_value=subprocess.CompletedProcess([],0,stdout=manifest)):
            a.policy_receipts(d,c)
        privacy=json.loads((DRAFT/'proof-privacy-review.json').read_text())
        build=json.loads((DRAFT/'proof-build-review.json').read_text())
        for bad in ({**build,'pending_uploads':[]},{**build,'reservation_created':True},
                    {**build,'provider_upload_allowed':True},{**build,'build':'999'},
                    {**build,'ledger_burns':['342']}):
            with self.assertRaises(ValueError):a.verify_proof_reviews(d,c,privacy,bad)
        with patch.object(a,'previous_burns',return_value={'1'}), self.assertRaises(ValueError):
            a.verify_proof_reviews(d,c,privacy,build)
        with self.assertRaises(ValueError):a.verify_proof_reviews(d,c,{**privacy,'final_privacy_approved':True},build)
        active=(ROOT/a.WORKFLOW).read_text()
        self.assertNotIn('pull_request:',active);self.assertNotIn('push:',active)
        self.assertNotIn('contents: write',active);self.assertNotIn('secrets.APPLE_UPLOAD_',active)
        self.assertNotIn('signing.sh upload',active);self.assertNotIn('admission.py reserve',active)
        self.assertNotIn('inputs.mode',active)
        self.assertIn('OCF_TVOS_MODE: proof',active)
        self.assertEqual(active.count('github.ref_protected'),2)
        self.assertEqual(active.count('persist-credentials: false'),2)
        self.assertEqual(active.count('environment: apple-tvos-store-autonomous'),1)
        self.assertEqual(active.count('APPLE_TVOS_STORE_UPLOAD_ENABLED !='),2)
        self.assertEqual(set(re.findall(r'secrets\.([A-Z0-9_]+)',active)),{
            'APPLE_DISTRIBUTION_P12_BASE64','APPLE_DISTRIBUTION_P12_PASSWORD',
            'APPLE_TVOS_APP_STORE_PROVISIONING_PROFILE_BASE64'})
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
            'environments/'+a.ENV:{'id':111,'name':a.ENV,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'branch_policy'}],'can_admins_bypass':False},
            'environments/'+a.ENV+'/deployment-branch-policies':{'total_count':1,'branch_policies':[{'id':222,'name':'main','type':'branch'}]},
            'actions/runs/1':{'head_sha':S,'path':a.CANDIDATE_PROOF,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'conclusion':'success','status':'completed'},
            'actions/jobs/2':{'run_id':1,'name':'unsigned-archive','conclusion':'success','steps':[{'name':'Archive exact native device payload and compile actual layered assets (no signing)','conclusion':'success'}]},
            'actions/artifacts/3':{'digest':'sha256:'+H,'name':'tvos-distribution-unsigned-archive-evidence','expired':False,'workflow_run':{'id':1}},
            'actions/jobs/8':{'run_id':1,'name':'product-native','conclusion':'success','steps':[{'name':'Build actual native tvOS product and run real Simulator remote tests','conclusion':'success'}]},
            'actions/artifacts/9':{'digest':'sha256:'+H,'name':'tvos-native-product-evidence','expired':False,'workflow_run':{'id':1}},
            'actions/runs/4':{'head_sha':W,'path':a.WORKFLOW,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'conclusion':'success','status':'completed'},
            'actions/jobs/5':{'run_id':4,'name':'signed-candidate','conclusion':'success','steps':[{'name':n,'conclusion':'success'} for n in ('Build and verify private signed tvOS candidate','Require signed proof witness without uploading','Destroy private signing state')]},
            'actions/artifacts/6':{'name':'tvos-private-signed-proof-receipt','digest':'sha256:'+H,'expired':False,'workflow_run':{'id':4}},
        }
        unsigned={'source':S,'review_only':True,'store_upload_allowed':False,'signing_identity_verified':False,'version':'0.0.2','build':'2','product':{'CFBundleIdentifier':a.BUNDLE,'CFBundleSupportedPlatforms':['AppleTVOS']}}
        signed={'source':S,'workflow':W,'run':4,'mode':'proof','app':a.APP,'platform':a.PLATFORM,'version':a.VERSION,'build':'17','signed_archive_verified':True,'signed_payload_verified':True,'provider_upload_verified':False,'ipa_sha256':H}
        def fixture_git(*args):
            raw=(W if args==('rev-parse','HEAD') else 'https://github.com/'+a.REPO if args==('remote','get-url','origin') else S).encode()
            return subprocess.CompletedProcess([],0,stdout=raw)
        with patch.object(a,'policy_receipts'),patch.object(a,'artifact_receipt',side_effect=lambda i,*_:unsigned if i==3 else signed),patch.object(a,'native_artifact') as native,patch.object(a,'git',side_effect=fixture_git):
            a.metadata(d,c,e,True,read=table.__getitem__)
            native.assert_called_once_with(9,H,S)
            for path,key,bad in [('environments/'+a.ENV,'id',999),('environments/'+a.ENV,'can_admins_bypass',True),('actions/runs/1','head_branch','other'),('actions/jobs/2','conclusion','failure'),('actions/artifacts/3','expired',True),('actions/jobs/8','steps',[]),('actions/artifacts/9','digest','sha256:bad'),('actions/runs/4','run_attempt',2),('actions/jobs/5','steps',[]),('actions/artifacts/6','expired',True)]:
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
    def test_optional_pending_scope_mismatch_is_not_empty_or_generic_permission_bypass(self):
        def denied(base, target='/buildUploads', exc=p.asc.ScopeMismatch):
            def read(key,path,params):
                if path.endswith(target): raise exc('fixture denial')
                return base(key,path,params)
            return read
        opt={'allow_pending_scope_mismatch': True}
        fixture=denied(history(builds=[build('16')]))
        with self.assertRaises(p.asc.ScopeMismatch):p.preflight(None,'17',fixture)
        self.assertEqual(p.preflight(None,'17',fixture,prior={'16'},**opt),'EXACT_SCOPE_UNAVAILABLE')
        self.assertIsNone(p.records(None,fixture,**opt)[1])
        self.assertEqual(p.preflight(None,'17',history(),**opt),'API_VERIFIED')
        for bad in (denied(history(),exc=ValueError),denied(history(),target='/v1/builds'),
                    denied(history(),target='/betaGroups'),denied(history(),target='/appStoreVersions'),
                    denied(history(builds=[build('17')])) ,history(uploads=[upload('17')])):
            with self.subTest(bad=bad),self.assertRaises(ValueError):p.preflight(None,'17',bad,**opt)
        with self.assertRaises(ValueError):p.preflight(None,'17',denied(history()),prior={'16'},**opt)
        self.assertFalse(p.reconcile(None,'17',denied(history()),**opt))
        self.assertFalse(p.reconcile(None,'17',denied(history(builds=[build('17','PROCESSING')])),**opt))
        self.assertTrue(p.reconcile(None,'17',denied(history(builds=[build('17')])),**opt))
        for bad in (build('17','FAILED'),build('17','VALID','INTERNAL_ONLY')):
            with self.assertRaises(ValueError):p.reconcile(None,'17',denied(history(builds=[bad])),**opt)
        with self.assertRaises(ValueError):a.check_policy({**admitted(),'pending_upload_history_policy':'IGNORE_ALL_ERRORS'},True)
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
        proof=(ROOT/a.CANDIDATE_PROOF).read_text()
        self.assertNotIn('secrets.',proof);self.assertNotIn('environment:',proof);self.assertNotIn('contents: write',proof)
        self.assertNotIn('pull_request:',proof);self.assertNotIn('push:',proof);self.assertNotIn('altool',proof)
        self.assertEqual(proof.count('github.ref_protected'),3);self.assertEqual(proof.count('github.run_attempt == 1'),3)
        self.assertEqual(proof.count('inputs.reviewed_product_sha == github.sha'),3)
        self.assertEqual(proof.count('persist-credentials: false'),3);self.assertEqual(proof.count('needs: source-checks'),2)
        self.assertIn('tvos-product-rehearsal.sh',proof);self.assertIn('tvos-distribution-archive-proof.sh',proof)
        self.assertIn('tvos-product-offline-audio.py',proof)
    def test_exact_reviewed_upload_activation_without_repeating_unchanged_signed_proof(self):
        proof=admitted()['signed_proof'];files=a.SIGNED_CONTROL_FILES
        before={k:b'unchanged' for k in files};after=dict(before)
        before[files[0]]=b'OCF_TVOS_MODE: proof'
        before[files[1]]=b'set -e\n  source)\nsource\n  upload)\nold upload\n  cleanup)\ncleanup'
        after[files[0]]=b'active reviewed upload template';after[files[1]]=before[files[1]].replace(b'old upload',b'new upload')
        after[files[3]]=b'optional pending observation';after[files[4]]=b'exact activation admission'
        def receipt(bf,af):
            row={'status':'REVIEWED_UPLOAD_ONLY_ACTIVATION','source':proof['source'],'proof_workflow':proof['workflow'],
                 'proof_run':proof['run'],'proof_job':proof['job'],'build':proof['build'],
                 'before':{k:a.sha(v) for k,v in bf.items()},'after':{k:a.sha(v) for k,v in af.items()}}
            raw=a.canonical(row);return {'proof_activation_review_sha256':a.sha(raw)},raw
        def run(bf,af,policy=None,raw=None,template=None):
            if policy is None:policy,raw=receipt(bf,af)
            def read(*args,**kwargs):
                ref,path=args[1].split(':',1)
                if path==a.ACTIVATION_REVIEW: value=raw
                elif path==a.UPLOAD_TEMPLATE: value=af[files[0]] if template is None else template
                else: value=(bf if ref==proof['workflow'] else af)[path]
                return subprocess.CompletedProcess([],0,stdout=value)
            with patch.object(a,'git',side_effect=read):a.verify_signed_control(policy,proof,'new')
        run(before,after)
        with self.assertRaises(ValueError):run(before,after,policy={},raw=b'{}')
        policy,raw=receipt(before,after)
        with self.assertRaises(ValueError):run(before,{**after,files[3]:b'unreviewed'},policy,raw)
        with self.assertRaises(ValueError):run(before,{**after,files[2]:b'changed payload verifier'})
        with self.assertRaises(ValueError):run(before,{**after,files[1]:after[files[1]].replace(b'source\n',b'changed construction\n')})
        with self.assertRaises(ValueError):run(before,after,template=b'not reviewed template')
        with self.assertRaises(ValueError):run({**before,files[0]:b'not proof mode'},after)
        # Provider validation must precede the one send; only reservation/IPA
        # match is repeated after validation may create its own pending record.
        shell=(DRAFT/'signing.sh').read_text().split('  upload)')[1].split('  cleanup)')[0]
        middle=shell.split('altool --validate-app')[1].split('altool --upload-app')[0]
        self.assertNotIn('provider.py',middle);self.assertIn('admission.py',middle);self.assertIn('verify_hash',middle)

    def test_exact_native_candidate_pair(self):
        for k,v in [('native_product_head','f'*40),('unsigned_head','d'*40),('native_product_run',7),('native_product_job',2),('native_product_artifact',3)]:
            d=admitted();d['candidate'][k]=v
            with self.subTest(k=k),self.assertRaises(ValueError):a.check_policy(d)
    def test_actual_profile_receipt_shape(self):
        prof=admitted()['profile_admission']
        evidence={'profile_type':'TVOS_APP_STORE','profile_state':'ACTIVE','profile_uuid':prof['uuid'],
                  'provider_profile_id':prof['provider_profile_id'],'bundle':a.BUNDLE,'team':a.TEAM,
                  'certificate_sha256':prof['certificate_sha256'],'cms_sha256':prof['cms_sha256'],
                  'provider_bytes_identical':True,'platform':['tvOS'],'expiry':'2027-12-25T22:36:25Z'}
        a.verify_profile_receipt(evidence,prof)
        for k,v in [('provider_bytes_identical',False),('profile_type','IOS_APP_STORE'),('profile_state','INVALID'),
                    ('provider_profile_id','other'),('platform',['iOS']),('profile_uuid','other'),('cms_sha256','bad')]:
            with self.subTest(k=k),self.assertRaises(ValueError):a.verify_profile_receipt({**evidence,k:v},prof)
    def test_native_evidence_archive(self):
        def fixture(source=S, failed=0, missing=False, wrong_hash=False, wrong_dimensions=False):
            file=io.BytesIO()
            # Synthetic header only. Not an actual screenshot, no native claim.
            image=b'\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR'+struct.pack('>II',1920,1080)+b'fixture'
            routes=sorted(a.NATIVE_SCREENSHOTS)
            if missing:routes.pop()
            with zipfile.ZipFile(file,'w') as z:
                z.writestr('source.txt',source+'\n')
                z.writestr('test-summary.json',json.dumps({'passedTests':4,'failedTests':failed,'skippedTests':0}))
                z.writestr('product-receipt.txt','PASS native device SDK, actual Simulator fixture')
                rows=[]
                for n,name in enumerate(routes):
                    filename=f'fixture{n}.png'
                    z.writestr('screenshots/'+filename,image)
                    rows.append(f'{name} {"1280x720" if wrong_dimensions else "1920x1080"} {"0"*64 if wrong_hash else a.sha(image)} {filename}')
                z.writestr('screenshot-receipts.txt','\n'.join(rows)+'\n')
            file.seek(0);return file
        a.verify_native_archive(fixture(),S)
        for kwargs in ({'source':'f'*40},{'failed':1},{'missing':True},{'wrong_hash':True},{'wrong_dimensions':True}):
            with self.subTest(kwargs=kwargs),self.assertRaises(ValueError):a.verify_native_archive(fixture(**kwargs),S)

if __name__=='__main__':unittest.main()


class StandingTVTests(unittest.TestCase):
    def test_queue_mode_does_not_accept_missing_origin_identity(self):
        p=a.read_policy();e=environment('upload');e['OCF_ORIGIN_RELEASE_RUN_ID']='100'
        with self.assertRaises(ValueError):a.context(e,p,True)
    def test_reviewed_ordinary_privacy_binds_actual_manifest_info_and_floor(self):
        manifest=b'new reviewed required reason data';info=b'new reviewed local transfer description'
        c={'source':S,'build':'17'}
        row={'schema':1,'status':'REVIEWED_TV_ORDINARY_PRIVACY','qualified_source':S,
             'privacy_manifest_sha256':a.sha(manifest),'info_plist_sha256':a.sha(info),
             'unsigned_archive_receipt_sha256':H,'native_sources_receipt_sha256':H,'guided_receipt_sha256':H}
        raw=a.canonical(row);floor={'qualified_source':S,'receipt_sha256':a.sha(raw)}
        with patch.object(a,'git',return_value=subprocess.CompletedProcess([],0,stdout=info)):
            a.reviewed_ordinary_privacy(c,manifest,floor,raw)
            for candidate,b,receipt in [(c,manifest+b'x',raw),(c,manifest,raw+b' '),(c,manifest,a.canonical({**row,'qualified_source':W}))]:
                with self.assertRaises(ValueError):a.reviewed_ordinary_privacy(candidate,b,floor,receipt)
        with patch.object(a,'git',return_value=subprocess.CompletedProcess([],0,stdout=b'changed')):
            with self.assertRaises(ValueError):a.reviewed_ordinary_privacy(c,manifest,floor,raw)

    def test_standing_metadata_rejects_missing_native_proof_or_competing_sender(self):
        p=a.read_policy();c={'source':'a'*40,'build':'365','queue':{}};env={'GITHUB_SHA':'b'*40,'GITHUB_RUN_ID':'101'}
        def read(path):
            if path=='environments/'+a.ENV:return {'name':a.ENV,'id':p['environment_id'],'can_admins_bypass':False,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'branch_policy'}]}
            if path.endswith('/deployment-branch-policies'):return {'total_count':1,'branch_policies':[{'id':p['environment_branch_policy_id'],'name':'main','type':'branch'}]}
            if path.startswith('actions/runs?status='):return {'total_count':0,'workflow_runs':[]}
            if path.endswith('/jobs?filter=latest&per_page=100'):return {'total_count':0,'jobs':[]}
            raise AssertionError(path)
        with patch.object(a,'policy_receipts'),patch.object(a,'git',return_value=subprocess.CompletedProcess([],0,stdout=b'same privacy')):
            a.standing_metadata(p,c,env,read,native=False)
            with self.assertRaises(ValueError):a.standing_metadata(p,c,env,read,native=True)
            def competing(path):
                if path.startswith('actions/runs?status='):return {'total_count':1,'workflow_runs':[{'id':999,'path':a.WORKFLOW}]}
                return read(path)
            with self.assertRaises(ValueError):a.standing_metadata(p,c,env,competing,native=False)
