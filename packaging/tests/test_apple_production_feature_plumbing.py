# SPDX-License-Identifier: Apache-2.0
"""Synthetic local fixtures only; no source admission, signing or UI claims."""
from hashlib import sha256
from importlib import import_module
import io
import json
import zipfile
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch,Mock
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'packaging/apple'),str(ROOT/'packaging'),str(ROOT/'packaging/tests')]
P=import_module('production-feature-plumbing')
G=import_module('guided-delivery-admission')

class ExactProductionFeatureFlags(unittest.TestCase):
    def fixture(self,root,*,sources=False,guided=False,route='macos-store'):
        flags={r:{'sources':False,'guided':False} for r in P.ROUTES}
        flags[route]={'sources':sources,'guided':guided}
        raw=P.canonical({'schema':1,'routes':flags});manifest=root/P.CAP
        manifest.parent.mkdir(parents=True);manifest.write_bytes(raw)
        helper=root/P.SELF;helper.write_bytes(Path(P.__file__).read_bytes())
        def read_source(path,optional=False):
            if optional and not (root/path).exists():return None
            return (root/path).read_bytes()
        return read_source
    def sdk(self,root,platform='macos'):
        stage=root/P.STAGE;xc=stage/'OCFAppleSourceTransport.xcframework';xc.mkdir(parents=True)
        notices=root/P.NOTICES;notices.mkdir(parents=True)
        (xc/'Info.plist').write_bytes(b'synthetic artifact');(notices/'icu.txt').write_bytes(b'synthetic notice')
        raw=P.canonical({'sdk_revision':P.SDK,'vcpkg_revision':P.VCPKG,'websocket_upload':False,'public_static_icu':True,
                          'slices':{'macosx:arm64':{},'macosx:x86_64':{}} if platform=='macos' else {'iphoneos:arm64':{}},
                          'xcframework_files':{'Info.plist':sha256(b'synthetic artifact').hexdigest()},'notice_files':{'icu.txt':sha256(b'synthetic notice').hexdigest()}})
        (stage/'receipt.json').write_bytes(raw);return raw
    def run_plan(self,root,r,read_source,stage=True):return P.plan(root,r,'1'*40,'2'*40,400,read_source,{},stage=stage)
    def test_source_manifest_held_historical_missing_and_injected(self):
        for r in P.ROUTES:
            self.assertEqual(P.source_manifest((ROOT/P.CAP).read_bytes(),r),{'sources':False,'guided':False})
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);missing=lambda path,optional=False:None
            self.assertEqual(self.run_plan(root,'macos-store',missing)['dart_defines'],P.UNMARKED)
            read=self.fixture(root)
            with self.assertRaisesRegex(ValueError,'injected'):self.run_plan(root,'macos-store',missing)
            self.assertEqual(self.run_plan(root,'macos-store',read)['dart_defines'],P.UNMARKED)
            pinned=(root/P.CAP).read_bytes();(root/P.CAP).write_bytes(pinned+b' ')
            with self.assertRaisesRegex(ValueError,'differ'):self.run_plan(root,'macos-store',lambda path,optional=False:pinned if path==P.CAP else read(path))
    def test_only_exact_source_flag_and_complete_sdk_receipt(self):
        for r in P.ROUTES:
            with self.subTest(r=r),tempfile.TemporaryDirectory() as d:
                root=Path(d);read=self.fixture(root,sources=True,route=r)
                with self.assertRaises((ValueError,OSError)):self.run_plan(root,r,read)
                raw=self.sdk(root,P.ROUTES[r][0]);result=self.run_plan(root,r,read)
                self.assertTrue(result['sources']);self.assertFalse(result['guided']);self.assertFalse(result['distribution_authorized']);self.assertEqual(result['sdk_receipt_sha256'],sha256(raw).hexdigest())
                self.assertEqual(result['dart_defines'],['--dart-define=OCF_APPLE_AUDIO_SOURCES=true','--dart-define=OCF_MAIN_GUIDED_VISUALS=false'])
                (root/P.NOTICES/'icu.txt').write_bytes(b'changed')
                with self.assertRaisesRegex(ValueError,'digest mismatch'):self.run_plan(root,r,read)
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);read=self.fixture(root,sources=True,route='macos-store');self.sdk(root,'ios')
            with self.assertRaisesRegex(ValueError,'device/universal'):self.run_plan(root,'macos-store',read)
    def test_guided_flag_cannot_stage_without_existing_full_gate(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);read=self.fixture(root,guided=True)
            with self.assertRaisesRegex(ValueError,'held'):self.run_plan(root,'macos-store',read)
            bind={'digest':'a'*64};args=['--dart-define=OCF_MAIN_GUIDED_VISUALS=true','--dart-define=OCF_APPLE_GUIDED_DELIVERY='+bind['digest'],'--dart-define=OCF_APPLE_GUIDED_DELIVERY_PURPOSE=delivery']
            gate=Mock();gate.binding.return_value=bind;gate.prepare_stage.return_value={'binding':bind,'publication_authorized':False,'dart_defines':args}
            with patch.object(P,'guided_inputs',return_value=(gate,{},'apple-macos-production')):
                val=self.run_plan(root,'macos-store',read);self.assertEqual(val['dart_defines'],[P.UNMARKED[0]]+args);gate.prepare_stage.assert_called_once_with(root,{},'macos-store','apple-macos-production',read_source=read)
                v=self.run_plan(root,'macos-store',read,stage=False);self.assertEqual(val,v);gate.assets.verify.assert_called_once()
            gate.prepare_stage.return_value['dart_defines']=args+['--unexpected'];
            with patch.object(P,'guided_inputs',return_value=(gate,{},'apple-macos-production')),self.assertRaisesRegex(ValueError,'Unexpected guided defines'):self.run_plan(root,'macos-store',read)
    def test_explicit_store_marketing_requires_all_exact_reviewed_evidence(self):
        old=import_module('test_apple_guided_delivery').AppleGuidedDeliveryTest()
        with tempfile.TemporaryDirectory() as d:
            folder=Path(d);route='macos-store';record,rows=old.fixture(folder,route);legacy=G.binding(record,route)
            record['native_marketing_version']='1.0'
            record['evidence_archive']={'artifact_id':91,'run_id':92,'head_sha':'a'*40,'sha256':'b'*64}
            with self.assertRaises(ValueError):G.validate_evidence(record,route,folder)
            for category in G.CHECKS:
                name=category+'.json';rows[name]['native_marketing_version']='1.0';raw=G.canonical(rows[name]);(folder/name).write_bytes(raw);record['evidence'][name]=G.digest(raw)
            self.assertEqual(G.validate_evidence(record,route,folder),'apple-macos-production')
            self.assertEqual(G.binding(record,route)['version'],'1.0');self.assertNotEqual(G.binding(record,route)['digest'],legacy['digest'])
            data={'schema':1,'admitted':True,'routes':{r:record if r==route else None for r in G.ROUTES}}
            self.assertEqual(G.read_policy(G.canonical(data),route),record)
            data['routes']['macos-developer-id']=record
            with self.assertRaisesRegex(ValueError,'Unexpected explicit'):G.read_policy(G.canonical(data),'macos-developer-id')
            env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/apple-mac-app-store.yml@refs/heads/main','OCF_REVIEWED_SHA':record['source'],'OCF_APPLE_BUILD_NUMBER':'355','OCF_APPLE_VERSION':'1.0','OCF_APPROVED_WORKFLOW_SHA':'5'*40,'GITHUB_SHA':'5'*40,'GITHUB_RUN_ID':'9'}
            with self.assertRaisesRegex(ValueError,'marketing context'):G.check_context(record,route,env)
            env['OCF_APPLE_PUBLIC_STORE_VERSION']='1.0';self.assertEqual(G.check_context(record,route,env),'5'*40)
    def test_exact_artifact_retrieval_and_cache_with_no_generic_evidence_path(self):
        gate=Mock();gate.FILES={'host.json','review.json'};gate.validate_evidence.return_value='apple-macos-production'
        route='macos-store';d={'source':'2'*40,'build':400}
        blob=io.BytesIO()
        with zipfile.ZipFile(blob,'w') as z:
            for name in gate.FILES:z.writestr(name,b'fixture')
        raw=blob.getvalue();digest=sha256(raw).hexdigest();d['evidence_archive']={'artifact_id':91,'run_id':92,'head_sha':'a'*40,'sha256':digest}
        identity={'id':91,'name':'ocf-apple-guided-delivery-evidence-'+route+'-'+d['source']+'-400','expired':False,'size_in_bytes':len(raw),'digest':'sha256:'+digest,'workflow_run':{'id':92,'head_sha':'a'*40,'repository_id':P.REPO_ID,'head_repository_id':P.REPO_ID}}
        with tempfile.TemporaryDirectory() as tmp:
            get=Mock(side_effect=lambda path:raw if path.endswith('/zip') else P.canonical(identity));root=Path(tmp)
            self.assertEqual(P.verify_guided_evidence_archive(gate,d,route,root,get=get),'apple-macos-production')
            self.assertEqual(P.verify_guided_evidence_archive(gate,d,route,root,get=get),'apple-macos-production')
            self.assertEqual(sum(x.args[0].endswith('/zip') for x in get.call_args_list),1)
            identity['workflow_run']['head_repository_id']=100
            with self.assertRaisesRegex(ValueError,'artifact metadata differs'):P.verify_guided_evidence_archive(gate,d,route,root,get=get)
            identity['workflow_run']['head_repository_id']=P.REPO_ID
            (root/('ocf-apple-guided-evidence-'+digest+'.zip')).write_bytes(b'wrong')
            with self.assertRaisesRegex(ValueError,'Cached guided evidence'):P.verify_guided_evidence_archive(gate,d,route,root,get=get)
        malicious=io.BytesIO()
        with zipfile.ZipFile(malicious,'w') as z:z.writestr('../host.json',b'fixture');z.writestr('review.json',b'fixture')
        with tempfile.TemporaryDirectory() as tmp,self.assertRaisesRegex(ValueError,'member mismatch'):P.extract_guided_evidence(malicious.getvalue(),gate.FILES,Path(tmp))

    def test_ordinary_wiring_and_only_separate_signed_ui(self):
        ios=(ROOT/'packaging/apple/signing.sh').read_text();mac=(ROOT/'packaging/apple/mac-app-store-signing-core-v2.sh').read_text();wf=(ROOT/'.github/workflows/apple-testflight.yml').read_text()
        self.assertLess(wf.index('stage ios-testflight'),wf.index('flutter pub get --enforce-lockfile',wf.index('stage ios-testflight')))
        self.assertLess(ios.index('args ios-testflight'),ios.index('flutter build ipa'))
        self.assertLess(ios.index('flutter build ipa'),ios.index('verify ios-testflight'))
        self.assertLess(mac.index('stage macos-store'),mac.index('flutter build macos'))
        self.assertLess(mac.index('codesign --verify --deep --strict "$packaged"'),mac.index('signed-mac-sources-ui/prove.sh'))
        self.assertIn('case "$sources_state" in',mac)
        proof=ROOT/'packaging/apple/signed-mac-sources-ui';swift=(proof/'SignedMacSourcesUITests.swift').read_text();runner=(proof/'prove.sh').read_text()
        self.assertIn('XCUIApplication(url: url)',swift);self.assertEqual(swift.count('app.terminate()'),3);self.assertIn('Save selected sources',swift);self.assertNotIn('"Browse"',swift)
        self.assertIn('codesign --verify --deep --strict "$app"',runner);self.assertNotIn('codesign --sign',runner);self.assertNotIn('flutter build',runner);self.assertNotIn('altool',runner)
        ET.parse(proof/'Proof.xcodeproj/xcshareddata/xcschemes/SignedMacSourcesUITests.xcscheme')

if __name__=='__main__':unittest.main()
