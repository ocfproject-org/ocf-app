# SPDX-License-Identifier: Apache-2.0
"""Synthetic receipt-shape and source-stage fixtures only; cannot admit release."""
from importlib import import_module
from pathlib import Path
import hashlib
import json
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging/apple'))
sys.path.insert(0,str(ROOT/'packaging'))
gate=import_module('guided-delivery-admission')
ordinary=import_module('public-store-guided')


class AppleGuidedDeliveryTest(unittest.TestCase):
    def test_default_policy_holds_every_route_before_input_access(self):
        raw=(ROOT/gate.POLICY).read_bytes()
        for route in gate.ROUTES:
            with self.subTest(route=route), self.assertRaisesRegex(ValueError,'held'):
                gate.read_policy(raw,route)
        run=subprocess.run([sys.executable, str(ROOT/'packaging/apple/guided-delivery-admission.py'),
                            'stage','ios-testflight','/nonexistent-stage','/nonexistent-evidence'],capture_output=True,text=True)
        self.assertNotEqual(run.returncode,0)
        self.assertIn('held',run.stderr)
        self.assertNotIn('dart_defines',run.stdout)

    def fixture(self, folder, route):
        platform,kind,_=gate.ROUTES[route]
        d={'source':'1'*40,'build':355,'tag':'v0.1.0-alpha.355','candidate_archive_sha256':'2'*64,
           'frozen_history_sha256':'3'*64,'locale_receipt_sha256':'4'*64,'host_run':12,'host_job':34,'evidence':{}}
        # Explicit synthetic schema fixture, no real device, artifact or release claim.
        unmarked={'schema':1,'platform':platform,'marked':False,'nativeAvailable':False}
        marked={'schema':1,'platform':platform,'marked':True,'nativeAvailable':True,'privateDesignRestored':True,
                'ordinaryModuleControls':True,'flutterLifecycle':True,'physicalVerified':False,'distributionAuthorized':False,
                'pixels':[{'runtime':runtime,'width':128,'height':128,'colors':12,'nonDark':32,'opaque':128,'sha256':hashlib.sha256(str(i).encode()).hexdigest()} for i,runtime in enumerate(['stillwater']*4+['stillwater-light-box']*4+['stillwater-paths']*2)]}
        rows={'host.json':gate.host.verify(unmarked,marked,platform,d['source']),
              'content.json':{'source':d['source'],'channel':f'apple-{platform}-{kind}','version':'0.1.0-alpha.355','build':355,
                'locale_receipt_sha256':d['locale_receipt_sha256'],'frozen_history_sha256':d['frozen_history_sha256'],
                'runtime_files':13,'art_files':6,'common_content_files':18,'localized_note_files':4,
                'localized_files':len(gate.locale.load_pins()['localized']),'unchanged_english_files':len(gate.locale.load_pins()['english']),
                'exact_content_bytes_verified':True,'native_identity_or_signer_verified':False,'native_feature_mark_verified':False,
                'native_engine_exports_verified':False,'installed_runtime_verified':False,'physical_qualification_verified':False,
                'release_admission_verified':False,'publication_authorized':False,'content_scope':'actual-native-archive-asset-bytes','package_sha256':d['candidate_archive_sha256']}}
        for category, checks in gate.CHECKS.items():
            rows[category+'.json']={'schema':1,'kind':category,'source':d['source'],'route':route,'build':355,
                'candidate_archive_sha256':d['candidate_archive_sha256'],'raw_evidence_sha256':hashlib.sha256(category.encode()).hexdigest(),
                'checks':{name:True for name in checks},'platform':platform,
                'architectures':['arm64'] if platform=='ios' else ['arm64','x86_64'],
                'device_classes':['iphone','ipad'] if platform=='ios' else ['mac-arm64','mac-x86_64'],
                'host_run':12,'host_job':34,'xcode':'26.5','xcode_build':'17F42','sdk':'26.5','flutter':'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
                'locales':['en-US','es','pt-BR','fr','zh-Hans']}
        for name,row in rows.items():
            raw=gate.canonical(row); (folder/name).write_bytes(raw); d['evidence'][name]=gate.digest(raw)
        return d,rows

    def test_exact_receipt_pins_and_independent_device_scope(self):
        for route in ('ios-testflight','macos-developer-id','macos-store'):
            with self.subTest(route=route), tempfile.TemporaryDirectory() as temp:
                folder=Path(temp); d,rows=self.fixture(folder, route)
                self.assertEqual(gate.validate_evidence(d,route,folder),f'apple-{gate.ROUTES[route][0]}-production')
                # Alter a receipt without changing policy pin.
                raw=(folder/'physical.json').read_bytes(); (folder/'physical.json').write_bytes(raw+b' ')
                with self.assertRaisesRegex(ValueError,'bytes changed'): gate.validate_evidence(d,route,folder)
                # Even a matching pin cannot make a missing real device pass the closed shape.
                v=rows['physical.json'];v['device_classes']=[]; raw=gate.canonical(v);(folder/'physical.json').write_bytes(raw);d['evidence']['physical.json']=gate.digest(raw)
                with self.assertRaisesRegex(ValueError,'physical/locale scope mismatch'): gate.validate_evidence(d,route,folder)

    def test_context_cannot_reuse_adhoc_for_testflight_or_unprotected_dispatch(self):
        with tempfile.TemporaryDirectory() as temp:
            route='ios-testflight'; d,_=self.fixture(Path(temp),route)
            env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'workflow_dispatch',
                 'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
                 'GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/apple-testflight.yml@refs/heads/main',
                 'OCF_REVIEWED_SHA':d['source'],'OCF_APPLE_BUILD_NUMBER':'355','OCF_APPLE_VERSION':'1.0',
                 'OCF_APPROVED_WORKFLOW_SHA':'5'*40,'GITHUB_SHA':'5'*40,'GITHUB_RUN_ID':'9'}
            self.assertEqual(gate.check_context(d,route,env),'5'*40)
            with self.assertRaises(ValueError): gate.check_context(d,'ios-owner-adhoc',env)
            with self.assertRaises(ValueError): gate.check_context(d,route,{**env,'GITHUB_REF_PROTECTED':'false'})

    def test_public_store_paths_exact_marketing_and_held_behavior(self):
        raw=(ROOT/gate.POLICY).read_bytes()
        for route in gate.STORE_ROUTES:
            self.assertEqual(ordinary.run('stage',route,Path('/nonexistent'),raw,{}),[])
            self.assertEqual(ordinary.run('defines',route,Path('/nonexistent'),raw,{}),[])
            self.assertFalse(ordinary.run('verify',route,Path('/nonexistent'),raw,{})['guided_admitted'])
            d={'build':355}
            self.assertEqual(gate.binding(d,route)['version'],'1.0')
        self.assertEqual(gate.binding({'build':355},'ios-owner-adhoc')['version'],'0.1.0')
        bad=json.loads(raw);bad['routes']['ios-testflight']={'unexpected':True}
        with self.assertRaisesRegex(ValueError,'Held policy contains'):
            ordinary.run('stage','ios-testflight',Path('/nonexistent'),gate.canonical(bad),{})

    def test_actual_ordinary_entry_with_exact_reviewed_binding_uses_default_defines(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);route='ios-testflight';d,rows=self.fixture(root,route)
            control='5'*40
            policy={'schema':1,'admitted':True,'routes':{r:None for r in gate.ROUTES}}
            policy['routes'][route]=d;raw=gate.canonical(policy)
            channel='apple-ios-production';bind=gate.binding(d,route)
            stage=root/'stage';stage.mkdir(); info=stage/'ios/Runner/Info.plist'
            info.parent.mkdir(parents=True);info.write_bytes(plistlib.dumps({'CFBundleShortVersionString':'1.0'}))
            with patch.object(gate,'check_context',return_value=control) as context, \
                 patch.object(gate,'check_control') as check, patch.object(gate,'validate_evidence',return_value=channel) as evidence, \
                 patch.object(gate,'prepare_stage',return_value={'dart_defines':ordinary.defines(bind)}) as prepare:
                self.assertEqual(ordinary.run('stage',route,stage,raw,{}),ordinary.defines(bind))
                check.assert_called_once_with(control,d,raw,route);context.assert_called_once();evidence.assert_called_once();prepare.assert_called_once()
                # Native marketing mismatch refuses before source asset staging.
                info.write_bytes(plistlib.dumps({'CFBundleShortVersionString':'0.1.0'}))
                with self.assertRaisesRegex(ValueError,'marketing version'):
                    ordinary.run('stage',route,stage,raw,{})
                self.assertEqual(prepare.call_count,1)

    def test_actual_app_identity_and_both_compiled_digest_witnesses(self):
        for route in gate.STORE_ROUTES:
            with self.subTest(route=route), tempfile.TemporaryDirectory() as temp:
                app=Path(temp)/'OCF.app';p=app if route=='ios-testflight' else app/'Contents';p.mkdir(parents=True)
                bind=gate.binding({'build':355},route)
                (p/'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':bind['bundle'],'CFBundleShortVersionString':'1.0','CFBundleVersion':'355','CFBundleExecutable':'OCF'}))
                native=p/'OCF' if route=='ios-testflight' else p/'MacOS/OCF'
                dart=p/'Frameworks/App.framework/App' if route=='ios-testflight' else p/'Frameworks/App.framework/Versions/A/App'
                for binary in (native,dart):
                    binary.parent.mkdir(parents=True,exist_ok=True);binary.write_bytes(bind['digest'].encode())
                assets=ordinary.package_identity(app,route,bind)
                self.assertEqual(assets.name,'flutter_assets')
                dart.write_bytes(b'wrong binding')
                with self.assertRaisesRegex(ValueError,'compiled guided delivery binding'):
                    ordinary.package_identity(app,route,bind)

    def test_distinct_marked_source_refuses_host_proof_and_other_binding(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp); stage=root/'stage';stage.mkdir(); receipts=root/'receipts';receipts.mkdir()
            d,_=self.fixture(receipts,'ios-testflight')
            for name in ('pubspec.yaml',gate.assets.HOST):
                target=stage/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/name,target)
            for runtime in gate.assets.RUNTIMES:
                for name in (f'docs/third-party/{runtime}',f'android/app/src/stillwater/assets/{runtime}'):
                    target=stage/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copytree(ROOT/name,target)
            gate.assets.prepare(stage,host_proof=False)
            bind=gate.binding(d,'ios-testflight'); other=gate.binding(d,'ios-owner-adhoc'); self.assertNotEqual(bind['digest'],other['digest'])
            path=stage/gate.assets.HOST; path.write_text(path.read_text().replace(gate.assets.DELIVERY_MARK,gate.marker(bind)))
            self.assertEqual(gate.assets.verify(stage,stage,True,delivery_marker=gate.marker(bind)),13)
            rehearsal={**bind,'purpose':'owner-rehearsal'}
            with self.assertRaises(ValueError):gate.assets.verify(stage,stage,True,delivery_marker=gate.marker(rehearsal))
            with self.assertRaisesRegex(ValueError,'delivery marker mismatch'):gate.assets.verify(stage,stage,True)
            with self.assertRaises(ValueError):gate.assets.verify(stage,stage,True,delivery_marker=gate.marker(other))
            with self.assertRaises(ValueError):gate.assets.verify(stage,stage,True,host_proof=True,delivery_marker=gate.marker(bind))
            path.write_text(path.read_text().replace(gate.assets.PROOF_MARK,gate.assets.PROOF_MARK.replace('false','true')))
            with self.assertRaises(ValueError):gate.assets.verify(stage,stage,True,delivery_marker=gate.marker(bind))

    def test_stage_requires_exact_payload_before_writing_and_emits_only_normal_defines(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp); stage=root/'stage';stage.mkdir(); receipts=root/'receipts';receipts.mkdir()
            route='ios-testflight'; channel='apple-ios-production'; d,_=self.fixture(receipts,route)
            paths=['pubspec.yaml',gate.assets.HOST,'native/apple/GuidedVisualContract.swift',
                   'native/apple/GuidedVisualDocuments.swift','lib/guided_native_viewport.dart']
            for runtime in gate.assets.RUNTIMES:
                for directory in (f'docs/third-party/{runtime}',f'android/app/src/stillwater/assets/{runtime}'):
                    target=stage/directory;target.parent.mkdir(parents=True,exist_ok=True);shutil.copytree(ROOT/directory,target)
            for name in paths:
                target=stage/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/name,target)
            pins=gate.locale.load_pins(); all_bytes={name:('synthetic locale '+name).encode() for name in (*pins['localized'],*pins['english'])}
            pins={**pins,**{key:{name:gate.digest(all_bytes[name]) for name in pins[key]} for key in ('localized','english')}}
            receipt=gate.locale.receipt(pins,channel,d['source'],'0.1.0-alpha.355',355)
            raw=gate.locale.encode(receipt); d['locale_receipt_sha256']=gate.digest(raw)
            frozen=b'synthetic test notes'; d['frozen_history_sha256']=gate.digest(frozen)
            note_files={'synthetic-notes-'+str(i):b'synthetic localized note' for i in range(4)}
            for name,data in {**all_bytes,**note_files,gate.locale.RECEIPT:raw,'CHANGELOG.md':frozen}.items():
                p=stage/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
            with patch.object(gate.locale,'load_pins',return_value=pins),patch.object(gate.notes,'expected_packs',return_value=note_files):
                (stage/'CHANGELOG.md').write_bytes(b'wrong notes')
                with self.assertRaisesRegex(ValueError,'Wrong frozen'):gate.prepare_stage(stage,d,route,channel,read_source=lambda p:(ROOT/p).read_bytes())
                self.assertFalse((stage/gate.assets.ASSET).exists())
                (stage/'CHANGELOG.md').write_bytes(frozen)
                info=stage/'ios/Runner/Info.plist';info.parent.mkdir(parents=True)
                info.write_bytes(plistlib.dumps({'CFBundleShortVersionString':'1.0'}))
                bind=gate.binding(d,route)
                # Use the actual ordinary adapter -> real stage helper -> real
                # exact 13 public runtime assets, with synthetic qualification.
                with patch.object(ordinary,'admitted',return_value=(d,channel)), \
                     patch.object(gate,'git',side_effect=lambda *args:(ROOT/args[1].split(':',1)[1]).read_bytes()):
                    result=ordinary.run('stage',route,stage,b'synthetic policy',{})
                    self.assertEqual(result,['--dart-define=OCF_MAIN_GUIDED_VISUALS=true',f'--dart-define=OCF_APPLE_GUIDED_DELIVERY={bind["digest"]}','--dart-define=OCF_APPLE_GUIDED_DELIVERY_PURPOSE=delivery'])
                    self.assertEqual(ordinary.run('defines',route,stage,b'synthetic policy',{}),result)
                self.assertEqual(gate.assets.verify(stage,stage,True,delivery_marker=gate.marker(bind)),13)

    def test_existing_delivery_workflows_unmodified_and_old_gates_held(self):
        for _,_,workflow in gate.ROUTES.values():
            self.assertNotIn('guided-delivery-admission.py',(ROOT/'.github/workflows'/workflow).read_text())
        ios=(ROOT/'.github/workflows/apple-testflight.yml').read_text()
        signer=(ROOT/'packaging/apple/signing.sh').read_text()
        mac=(ROOT/'packaging/apple/mac-app-store-signing-core-v2.sh').read_text()
        self.assertIn('public-store-guided.py" stage ios-testflight',ios)
        self.assertIn('public-store-guided.py" defines ios-testflight',signer)
        self.assertIn('public-store-guided.py" verify ios-testflight',signer)
        self.assertIn('public-store-guided.py" stage macos-store',mac)
        self.assertIn('public-store-guided.py" verify macos-store',mac)
        self.assertIn('parser.exit(1,',(ROOT/'packaging/apple/production-readiness.py').read_text())
        self.assertIn('deliveryBinding != nil',(ROOT/gate.assets.HOST).read_text())
        self.assertIn('!guidedAppleHostProof, ["delivery", "owner-rehearsal"].contains(binding.purpose)',(ROOT/gate.assets.HOST).read_text())
        self.assertIn("appleGuidedDeliveryMatches(_appleDelivery, _appleDeliveryPurpose, native)",(ROOT/'lib/guided_native_viewport.dart').read_text())


if __name__=='__main__':unittest.main()
