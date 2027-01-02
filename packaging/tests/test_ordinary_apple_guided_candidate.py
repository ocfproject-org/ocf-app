# SPDX-License-Identifier: Apache-2.0
"""Synthetic phase-separation regressions; no actual Store/physical claims."""
from importlib import import_module
import io
import json
from pathlib import Path
import sys
import subprocess
import tempfile
import unittest
from unittest.mock import Mock,patch
import zipfile

ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'packaging/apple'),str(ROOT/'packaging'),str(ROOT/'packaging/tests')]
O=import_module('ordinary-guided-store-candidate')
P=import_module('production-feature-plumbing')
G=import_module('guided-delivery-admission')
S=import_module('ordinary-apple-sources-proof')


def source_fixture(platform):
    source='e'*40;ios=platform=='ios';state=S.STATES[platform];sdk={'sdk_revision':S.SDK,'vcpkg_revision':S.VCPKG,'websocket_upload':False,'public_static_icu':True,'slices':{'iphonesimulator:arm64' if ios else 'macosx:arm64':{}},'xcframework_files':{'Info.plist':'a'*64},'notice_files':{'notice':'b'*64}}
    privacy={'source':source,'platform':platform,'sdk_revision':S.SDK,'actual_linked_apple_sources_sdk':True,'additional_reason_review_required':[],'manifest_tracking_declared':False,'network_collection_verified':False,'privacy_labels_ready_for_store':False}
    diag={'schema':1,'actual_app_present':True,'ad_hoc_signature':True,'console_user_matches_process':True,'entitlements_readable':True,'gui_user_context_present':True,'has_application_identifier':False,'has_embedded_profile':False,'has_keychain_access_groups':False,'signature_metadata_readable':True}
    zbuf=io.BytesIO()
    with zipfile.ZipFile(zbuf,'w') as z:
        z.writestr('apple-source-sdk-receipt.json' if ios else 'host-sdk-receipt.json',json.dumps(sdk));z.writestr('apple-source-privacy-receipt.json' if ios else 'host-privacy-receipt.json',json.dumps(privacy))
        if ios:z.writestr('apple-source-receipt.txt',source+' ios actual host SDK initialization, fixed invalid-link response, private backup channel, synthetic local selected-file FLAC/decoded PCM and exact notices passed; no remote share or transfer, no signing/publication.\n')
        else:z.writestr('macos-keychain-context.json',json.dumps(diag))
    raw=zbuf.getvalue();result='success' if ios else 'failure';steps={'Verify exact source, notices and pinned Xcode/Flutter':'success','Actual installed Apple source channel (synthetic only)':result,'Retain public-safe source qualification receipt only':'success' if ios else 'skipped','Retain bounded actual SDK or host failure evidence':'skipped' if ios else 'success'}
    row={'source':source,'run':11,'job':12,'attempt':1,'artifact_id':13,'artifact_sha256':O.digest(raw),'state':state}
    provider={'artifact':{'id':13,'name':('ocf-apple-sources-ios-' if ios else 'apple-source-sdk-failure-macos-')+source,'digest':'sha256:'+row['artifact_sha256'],'size_in_bytes':len(raw),'workflow_run':{'id':11,'head_sha':source,'head_branch':'supervisor/apple-sources-native-successor-20270101','repository_id':O.REPO_ID,'head_repository_id':O.REPO_ID}},'job':{'id':12,'run_id':11,'run_attempt':1,'head_sha':source,'name':'apple-source-host ('+platform+')','status':'completed','conclusion':result,'steps':[{'name':k,'conclusion':v} for k,v in steps.items()]}}
    metadata=json.dumps(provider).encode();row['provider_metadata_sha256']=O.digest(metadata)
    return row,raw,metadata

class CandidatePhase(unittest.TestCase):
    def fixture(self,root,route='macos-store'):
        platform=O.ROUTES[route];source='a'*40;host='b'*40
        u={'schema':1,'platform':platform,'marked':False,'nativeAvailable':False}
        m={'schema':1,'platform':platform,'marked':True,'nativeAvailable':True,'privateDesignRestored':True,'ordinaryModuleControls':True,'flutterLifecycle':True,'physicalVerified':False,'distributionAuthorized':False,
           'pixels':[{'runtime':r,'width':100,'height':100,'colors':100,'nonDark':100,'opaque':500,'sha256':str(i+1 if i<9 else 0)*64} for i,r in enumerate(['stillwater']*4+['stillwater-light-box']*4+['stillwater-paths']*2)]}
        actual=G.host.verify(u,m,platform,host);b=io.BytesIO()
        with zipfile.ZipFile(b,'w') as z:z.writestr(O.MEMBER,O.canonical(actual) if hasattr(O,'canonical') else json.dumps(actual))
        raw=b.getvalue();row={'product_projection_sha256':O.digest(b'projection'),'host_source':host,'host_run':1,'host_job':2,'artifact_id':3,'artifact_sha256':O.digest(raw),'provider_metadata_sha256':'e'*64}
        sr,sz,sm=source_fixture(platform);row['sources_evidence']=sr
        v={'schema':1,'routes':{r:row if r==route else None for r in O.ROUTES}}
        files={O.POLICY:json.dumps(v).encode(),O.SELF:Path(O.__file__).read_bytes(),O.proof_path(route):raw,O.SOURCES_PROOF:Path(S.__file__).read_bytes(),O.sources_path(route):sz,O.sources_metadata_path(route):sm}
        channel=f'apple-{platform}-production';locale=G.locale.encode(G.locale.receipt(G.locale.load_pins(),channel,source,'0.1.0-alpha.400',400))
        files[G.locale.RECEIPT]=locale;files['CHANGELOG.md']=b'fixture frozen notes'
        for name,data in files.items():p=root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
        staged=root/'runner/ocf-apple-public-stage/notes';staged.mkdir(parents=True);(staged/'bundled-changelog.md').write_bytes(files['CHANGELOG.md'])
        def read_source(name,optional=False):return files.get(name) if optional else files[name]
        values={
            'actions/runs/1':{'id':1,'head_sha':host,'event':'pull_request','head_branch':'supervisor/guided-apple-native-successor-20261231','run_attempt':1,'status':'completed','conclusion':'success','path':O.PROOF_WORKFLOW,'repository':{'id':O.REPO_ID},'head_repository':{'id':O.REPO_ID}},
            'actions/jobs/2':{'id':2,'run_id':1,'head_sha':host,'name':'aggregate','status':'completed','conclusion':'success','steps':[{'name':n,'conclusion':'success'} for n in ('Validate both exact actual same-run native phase witnesses','Preserve only bounded public-safe complete native proof receipt')]},
            'actions/artifacts/3':{'id':3,'name':'ocf-apple-guided-native-'+platform+'-'+host,'digest':'sha256:'+row['artifact_sha256'],'size_in_bytes':len(raw),'expired':False,'workflow_run':{'id':1,'head_sha':host,'repository_id':O.REPO_ID,'head_repository_id':O.REPO_ID}}}
        def update_metadata():
            metadata=json.dumps(values,sort_keys=True,separators=(',',':')).encode()
            row['provider_metadata_sha256']=O.digest(metadata)
            files[O.POLICY]=json.dumps(v).encode();(root/O.POLICY).write_bytes(files[O.POLICY])
            path=O.metadata_path(route);files[path]=metadata;(root/path).write_bytes(metadata)
        update_metadata()
        def get(path):return json.dumps(values[path]).encode()
        floor={'qualified_source':source,'minimum_build':400,'receipt_sha256':'9'*64}
        diffs=set()
        def git(*args):
            if args[0]=='show':
                if args[-1].endswith(':'+O.STANDING):return json.dumps({'schema':1,'platforms':{('IOS' if route=='ios-testflight' else 'MAC_OS'):{'product_parity':floor}}}).encode()
                if args[-1].endswith(':'+O.POLICY):return files[O.POLICY]
                if args[-1].endswith(':'+O.SELF):return files[O.SELF]
                if args[-1].endswith(':'+O.SOURCES_PROOF):return files[O.SOURCES_PROOF]
                raise AssertionError(args)
            if args[0]=='cat-file':return b'commit\n'
            if args[0]=='rev-parse':return (floor['qualified_source']+'\n').encode()
            if args[0]=='rev-list':return (source+'\n'+floor['qualified_source']+'\n').encode()
            if args[-1] in diffs and args[3]==source:return b'changed-core'
            return b'projection' if args[-1]==platform else b'exact-core'

        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/'+G.ROUTES[route][2]+'@refs/heads/main','OCF_REVIEWED_SHA':source,'OCF_APPLE_BUILD_NUMBER':'400','OCF_APPLE_VERSION':'1.0','OCF_APPLE_PUBLIC_STORE_VERSION':'1.0','GITHUB_SHA':'c'*40,'GITHUB_RUN_ID':'5','OCF_ORIGIN_RELEASE_RUN_ID':'10','OCF_DELIVERY_QUEUE_INTENT_SHA256':'d'*64,'RUNNER_TEMP':str(root/'runner')}
        return row,files,values,env,lambda:O.inputs(root,route,'c'*40,source,400,read_source,env,read_git=git),update_metadata,floor,diffs

    def test_two_routes_preparation_not_acceptance(self):
        for route in O.ROUTES:
            with self.subTest(route=route),tempfile.TemporaryDirectory() as tmp:
                row,files,values,env,run,update,floor,diffs=self.fixture(Path(tmp),route)
                gate,d,channel=run();self.assertEqual(d['qualification'],'ordinary-store-candidate-only')
                self.assertTrue(all(d[k] is False for k in ('physical_verified','upgrade_verified','picker_verified','app_review_authorized','distribution_authorized')))
                self.assertEqual(d['reviewed_anchor'],floor['qualified_source']);self.assertEqual(gate.binding(d,route)['version'],'1.0');self.assertEqual(channel,'apple-'+O.ROUTES[route]+'-production')
                # Retained original evidence stays the same after remote expiry.
                values['actions/artifacts/3']['expired']=True;self.assertEqual(run()[1],d)
                self.assertFalse(O.policy(json.dumps({'schema':1,'routes':{r:None for r in O.ROUTES}}).encode(),route))
                self.assertEqual(d['sources_proof_state']['state'],S.STATES[O.ROUTES[route]])
                self.assertFalse(d['sources_proof_state']['signed_runtime_verified'])

    def test_origin_context_projection_receipt_fail_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);row,files,values,env,run,update,floor,diffs=self.fixture(root)
            for key,bad in (('OCF_ORIGIN_RELEASE_RUN_ID',''),('OCF_DELIVERY_QUEUE_INTENT_SHA256',''),('GITHUB_REF_PROTECTED','false'),('OCF_APPLE_VERSION','0.1.0'),('OCF_APPLE_BUILD_NUMBER','401')):
                original=env[key];env[key]=bad
                with self.assertRaises(ValueError):run()
                env[key]=original
            original_floor=dict(floor);floor['qualified_source']=None
            with self.assertRaisesRegex(ValueError,'floor remains held'):run()
            floor.update(original_floor);floor['minimum_build']=401
            with self.assertRaisesRegex(ValueError,'floor remains held'):run()
            floor.update(original_floor)
            original=files[O.POLICY];v=json.loads(original);v['routes']['macos-store']['product_projection_sha256']='1'*64;files[O.POLICY]=json.dumps(v).encode();(root/O.POLICY).write_bytes(files[O.POLICY])
            with self.assertRaisesRegex(ValueError,'projection'):run()
            files[O.POLICY]=original;(root/O.POLICY).write_bytes(original)
            (root/'runner/ocf-apple-public-stage/notes/bundled-changelog.md').write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError,'frozen history'):run()

    def test_descendant_keeps_standing_floor_but_core_changes_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            row,files,values,env,run,update,floor,diffs=self.fixture(Path(tmp))
            floor['qualified_source']='f'*40;floor['minimum_build']=399
            _,d,_=run();self.assertEqual(d['source'],'a'*40);self.assertEqual(d['reviewed_anchor'],'f'*40)
            diffs.add(O.SOURCE_CORE[0])
            with self.assertRaisesRegex(ValueError,'Sources core'):run()
            diffs.clear();diffs.add(O.CORE[0])
            with self.assertRaisesRegex(ValueError,'Guided core'):run()

    def test_actual_host_identity_and_old_physical_policy_not_replaced(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);row,files,values,env,run,update,floor,diffs=self.fixture(root)
            for path,key,bad in (('actions/runs/1','conclusion','failure'),('actions/jobs/2','name','host-proof (marked)'),('actions/artifacts/3','digest','sha256:'+'9'*64)):
                old=values[path][key];values[path][key]=bad;update()
                with self.assertRaises(ValueError):run()
                values[path][key]=old;update()
            (root/O.proof_path('macos-store')).write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError,'ZIP differs'):run()
            p=(ROOT/G.POLICY).read_bytes()
            with self.assertRaisesRegex(ValueError,'held'):G.read_policy(p,'macos-store')
            self.assertIn('actual_device',G.CHECKS['physical']);self.assertIn('rollback_verified',G.CHECKS['upgrade'])

    def test_real_git_projection_ignores_notes_not_product_changes(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            def git(*args):return subprocess.check_output(['git','-C',str(root),*args],stderr=subprocess.DEVNULL)
            git('init','-q');git('config','user.email','fixture@example.invalid');git('config','user.name','Fixture')
            (root/'lib').mkdir();(root/'lib/main.dart').write_text('fixture')
            (root/'CHANGELOG.md').write_text('first')
            git('add','.');git('commit','-qm','first');one=git('rev-parse','HEAD').decode().strip()
            (root/'CHANGELOG.md').write_text('second');git('add','.');git('commit','-qm','notes');two=git('rev-parse','HEAD').decode().strip()
            self.assertEqual(O.projection(one,'ios',read_git=git),O.projection(two,'ios',read_git=git))
            (root/'lib/main.dart').write_text('changed');git('add','.');git('commit','-qm','product');three=git('rev-parse','HEAD').decode().strip()
            self.assertNotEqual(O.projection(one,'ios',read_git=git),O.projection(three,'ios',read_git=git))

    def test_stage_plan_requires_both_features_and_preserves_no_review_claim(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);read=lambda path,optional=False:None
            gate=Mock();d={'qualification':'ordinary-store-candidate-only'};binding={'digest':'a'*64};gate.binding.return_value=binding
            args=['--dart-define=OCF_MAIN_GUIDED_VISUALS=true','--dart-define=OCF_APPLE_GUIDED_DELIVERY='+binding['digest'],'--dart-define=OCF_APPLE_GUIDED_DELIVERY_PURPOSE=delivery']
            gate.prepare_stage.return_value={'binding':binding,'publication_authorized':False,'dart_defines':args}
            with patch.object(P,'scoped_flags',return_value={'sources':False,'guided':True}),patch.object(P,'selected_guided_inputs',return_value=(gate,d,'apple-macos-production')):
                with self.assertRaisesRegex(ValueError,'include Sources'):P.plan(root,'macos-store','c'*40,'a'*40,400,read,{},stage=True)
            with patch.object(P,'scoped_flags',return_value={'sources':True,'guided':True}),patch.object(P,'sdk_stage',return_value='b'*64),patch.object(P,'selected_guided_inputs',return_value=(gate,d,'apple-macos-production')):
                v=P.plan(root,'macos-store','c'*40,'a'*40,400,read,{},stage=True)
                self.assertTrue(v['ordinary_candidate_only']);self.assertFalse(v['app_review_authorized']);self.assertFalse(v['physical_verified']);self.assertFalse(v['distribution_authorized'])
                self.assertEqual(v,P.plan(root,'macos-store','c'*40,'a'*40,400,read,{},stage=False))

    def test_actual_local_candidate_pins_and_distinct_sources_states(self):
        for route in O.ROUTES:
            platform=O.ROUTES[route];row=O.policy((ROOT/O.POLICY).read_bytes(),route)
            if row is None:
                self.assertEqual(P.source_manifest((ROOT/P.CAP).read_bytes(),route),{'sources':False,'guided':False})
                continue
            self.assertEqual(P.source_manifest((ROOT/P.CAP).read_bytes(),route),{'sources':True,'guided':True})
            metadata=(ROOT/O.metadata_path(route)).read_bytes();raw=(ROOT/O.proof_path(route)).read_bytes()
            self.assertFalse(O.verify_host_zip(raw,row,platform,get=O.archived_provider(metadata,row))['physical_verified'])
            state=S.verify((ROOT/O.sources_path(route)).read_bytes(),(ROOT/O.sources_metadata_path(route)).read_bytes(),row['sources_evidence'],platform)
            self.assertEqual(state['state'],S.STATES[platform]);self.assertFalse(state['signed_runtime_verified'])
            self.assertFalse(state['privacy_labels_ready_for_store'])
            self.assertEqual(state['macos_signed_bookmark_test_required'],platform=='macos')

    def test_synthetic_sources_receipt_failure_is_not_mac_pass(self):
        for platform in ('ios','macos'):
            row,raw,metadata=source_fixture(platform)
            self.assertFalse(S.verify(raw,metadata,row,platform)['signed_runtime_verified'])
            with self.assertRaises(ValueError):S.verify(raw+b'changed',metadata,row,platform)
            wrong={**row,'state':'ios-synthetic-qualified' if platform=='macos' else 'macos-ad-hoc-identity-gap'}
            with self.assertRaises(ValueError):S.verify(raw,metadata,wrong,platform)
            modified=json.loads(metadata);modified['job']['conclusion']='success' if platform=='macos' else 'failure';b=json.dumps(modified).encode();wrong={**row,'provider_metadata_sha256':O.digest(b)}
            with self.assertRaises(ValueError):S.verify(raw,b,wrong,platform)

    def test_existing_workflow_and_signed_mac_gate_remain(self):
        mac=(ROOT/'packaging/apple/mac-app-store-signing-core-v2.sh').read_text()
        self.assertLess(mac.index('codesign --verify --deep --strict "$packaged"'),mac.index('signed-mac-sources-ui/prove.sh'))
        for name in ('signing.sh','mac-app-store-signing-core-v2.sh'):
            self.assertIn('production-feature-plumbing.py', (ROOT/'packaging/apple'/name).read_text())
        self.assertIn('App Review submission remains held', (ROOT/'packaging/apple/public-store-delivery-admission.py').read_text())
        q=json.loads((ROOT/'packaging/apple/public-store-delivery-standing-policy.json').read_bytes())
        self.assertTrue(all(set(v['product_parity'])=={'qualified_source','minimum_build','receipt_sha256'} for v in q['platforms'].values()))

if __name__=='__main__':unittest.main()
