# SPDX-License-Identifier: Apache-2.0
"""Only synthetic Git history, public metadata and candidate ZIP fixtures."""
import copy
import hashlib
import importlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
from zipfile import ZipFile

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
P=importlib.import_module('guided_android_release_policy')


def raw(v): return (json.dumps(v,sort_keys=True)+'\n').encode()


def hash_(v): return hashlib.sha256(v.encode()).hexdigest()


def git(root,*args): return subprocess.check_output(['git','-C',str(root),*args],stderr=subprocess.DEVNULL,text=True).strip()


def write(root,path,data):
    dst=root/path;dst.parent.mkdir(parents=True,exist_ok=True);dst.write_bytes(data)


def commit(root,message):
    git(root,'add','.');git(root,'commit','-qm',message);return git(root,'rev-parse','HEAD')


def hosted_fixture(source):
    package=f'Exact source {source}\nfixture synthetic receipt\n'.encode()
    runtime=b'Actual installed disposable API35 x64 Android. Native WebView phase pixel delta 2.0. Self-paced visual phase binding and synthetic three-lane shared audio clock tested; synthetic fixture only.\n'
    buf=io.BytesIO()
    with ZipFile(buf,'w') as z:
        z.writestr('package-receipt.txt',package);z.writestr('runtime-receipt.txt',runtime)
    body=buf.getvalue()
    record={'run_id':41,'job_id':42,'artifact_id':43,'artifact_sha256':P.sha(body),'package_receipt_sha256':P.sha(package),'runtime_receipt_sha256':P.sha(runtime)}
    repo={'full_name':P.REPO}
    metadata={'actions/runs/41/attempts/1':{'id':41,'run_attempt':1,'path':P.HOST_WORKFLOW,'event':'pull_request','head_sha':source,'status':'completed','conclusion':'success','repository':repo,'head_repository':repo},
              'actions/runs/41/attempts/1/jobs?per_page=100':{'total_count':1,'jobs':[{'name':'runtime-qa','id':42,'head_sha':source,'run_id':41,'run_attempt':1,'conclusion':'success'}]},
              'actions/artifacts/43':{'id':43,'name':P.HOST_ARTIFACT,'expired':False,'digest':'sha256:'+P.sha(body),'size_in_bytes':len(body),'workflow_run':{'id':41,'head_sha':source}}}
    return record,metadata,body


class PolicyTests(unittest.TestCase):
    def fixture(self,root,mutate=None):
        git(root,'init','-q');git(root,'config','user.name','Synthetic QA');git(root,'config','user.email','qa@example.invalid')
        write(root,'product.txt',b'unchanged\n');legacy=commit(root,'legacy no marker')
        write(root,P.MARKER,raw({'schema':1,'activation':'held','qualification':None}))
        # Isolated test double for the independent ABI policy; never create a
        # real qualified marker or a receipt outside this temporary history.
        abi_file=root/'packaging/android_release_abi.py';write(root,'packaging/android_release_abi.py',b'# synthetic test-only ABI verifier\n')
        held=commit(root,'held product')
        h,metadata,archive=hosted_fixture(held)
        q={'source':held,'abi_profile':P.PROFILE,'receipts':{}}
        receipts={}
        for k in P.REQUIRED:
            r={'schema':1,'kind':k,'source':held,'scope':P.SCOPE[k],'abi_profile':P.PROFILE,'checks':{name:True for name in P.REQUIRED[k]},'evidence_sha256':[hash_(k)]}
            if k=='hosted_android':r.update(hosted=h,evidence_sha256=[h[x] for x in ('artifact_sha256','package_receipt_sha256','runtime_receipt_sha256')])
            if k=='activation_review':continue
            receipts[k]=r
        if mutate:mutate(receipts)
        for k,r in receipts.items():q['receipts'][k]=P.sha(raw(r));write(root,P.EVIDENCE+k+'.json',raw(r))
        review={'schema':1,'kind':'activation_review','source':held,'scope':P.SCOPE['activation_review'],'abi_profile':P.PROFILE,'checks':{k:True for k in P.REQUIRED['activation_review']},'evidence_sha256':[hash_('review')],'reviewed_receipts':dict(q['receipts'])}
        q['receipts']['activation_review']=P.sha(raw(review));write(root,P.EVIDENCE+'activation_review.json',raw(review));write(root,P.MARKER,raw({'schema':1,'activation':'qualified','qualification':q}))
        candidate=commit(root,'synthetic qualified marker')
        return legacy,held,candidate,SimpleNamespace(__file__=str(abi_file),from_git=lambda *_:P.PROFILE),metadata,archive

    def test_held_and_historical_byte_route_and_no_proof_fetch(self):
        source=git(ROOT,'rev-parse','HEAD')
        # The merged ordinary tree may have an activated, reviewed marker.
        current=P.parse_marker(P.blob(ROOT,source,P.MARKER))
        if current is None:
            self.assertEqual(P.selected(ROOT,source),(P.ORDINARY,None,{}))
        elif P.blob(ROOT,source,P.SOURCES_PENDING) is not None:
            pending=P.decode(P.blob(ROOT,source,P.SOURCES_PENDING))
            self.assertIs(pending['publication_authorized'],False)
            previous=pending['previous_reviewed_source']
            self.assertTrue(P.ancestor(ROOT,previous,source))
            self.assertRaisesRegex(ValueError,'pending-review draft',P.selected,ROOT,source)
            self.assertEqual(P.selected(ROOT,previous)[0],P.PENDING)
        else:
            self.assertEqual(P.selected(ROOT,source)[0],P.PENDING if P.is_pending(current) else P.GUIDED)
        with tempfile.TemporaryDirectory() as td:
            root=Path(td); legacy,held,_,_,_,_=self.fixture(root)
            self.assertEqual(P.selected(root,legacy),(P.ORDINARY,None,{}))
            self.assertEqual(P.selected(root,held),(P.ORDINARY,None,{}))
            with self.assertRaisesRegex(ValueError,'Held source'):
                P.stage(root,held,root/'not-created','github-preview')
            self.assertFalse((root/'not-created').exists())

    def test_qualified_fixture_requires_exact_prior_tree_and_independent_abi(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);legacy,held,candidate,abi,metadata,archive=self.fixture(root)
            with patch.object(P.importlib,'import_module',return_value=abi):
                mode,marker,records=P.selected(root,candidate);self.assertEqual(mode,P.GUIDED)
                host=records['hosted_android'];data=P.hosted_metadata(host,read=lambda key:metadata[key]);P.hosted_archive(host,data,read_archive=lambda _:archive)
                with self.assertRaisesRegex(ValueError,'archive bytes differ'):
                    P.hosted_archive(host,data,read_archive=lambda _:archive+b'x')
                bad=copy.deepcopy(metadata);bad['actions/artifacts/43']['expired']=True
                with self.assertRaisesRegex(ValueError,'unavailable'):
                    P.hosted_metadata(host,read=lambda key:bad[key])
                write(root,'product.txt',b'changed after physical check');changed=commit(root,'changed product')
                with self.assertRaisesRegex(ValueError,'only the exact policy'):P.selected(root,changed)
            with patch.object(P.importlib,'import_module',side_effect=ImportError):
                with self.assertRaisesRegex(ValueError,'ARMv7'):P.selected(root,candidate)
            abi.from_git=lambda *_:'arm64-x64'
            with patch.object(P.importlib,'import_module',return_value=abi):
                with self.assertRaisesRegex(ValueError,'All Android ABIs'):P.selected(root,candidate)

    def test_strict_typed_receipts_no_forged_missing_check_or_repeated_evidence(self):
        for mutate in (lambda r:r['device_armv7']['checks'].pop('real_audio'),
                       lambda r:r['play_runtime']['checks'].update(actual_store_identity_split_runtime=False),
                       lambda r:r['tv_remote'].update(scope='play'),
                       lambda r:r['device_x64'].update(evidence_sha256=r['device_arm64']['evidence_sha256'])):
            with self.subTest(mutate=mutate),tempfile.TemporaryDirectory() as td:
                root=Path(td);_,_,candidate,abi,_,_=self.fixture(root,mutate)
                with patch.object(P.importlib,'import_module',return_value=abi), self.assertRaises(ValueError):P.selected(root,candidate)
        for b in (b'{"schema":1,"activation":"held","qualification":{}}',b'{"schema":1,"schema":1,"activation":"held","qualification":null}',b'{"schema":1,"activation":"qualified","qualification":null}'):
            with self.assertRaises(ValueError):P.parse_marker(b)

    def test_original_protected_event_only(self):
        source='a'*40
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':P.REPO,'GITHUB_EVENT_NAME':'push','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','GITHUB_SHA':source}
        P.protected_env(source,env)
        for field,value in [('GITHUB_EVENT_NAME','workflow_dispatch'),('GITHUB_REF_PROTECTED','false'),('GITHUB_RUN_ATTEMPT','2'),('GITHUB_REF','refs/heads/draft'),('GITHUB_SHA','b'*40),('GITHUB_REPOSITORY','fork/ocf-app')]:
            with self.assertRaises(ValueError):P.protected_env(source,{**env,field:value})

    def test_real_held_source_six_art_only_and_no_production_notice(self):
        source=git(ROOT,'rev-parse','HEAD')
        current=P.parse_marker(P.blob(ROOT,source,P.MARKER))
        if current is not None:source=current['source']
        content=importlib.import_module('check-guided-android-assets')
        with tempfile.TemporaryDirectory() as td:
            # Preserve an actual held-source fixture after the live marker is
            # activated, using only the exact original marker/content blobs.
            product=Path(td)/'product'
            names=[P.MARKER,*['assets/labs/'+n for n in content.ART]]
            for n in content.RUNTIMES:
                names.extend([f'docs/third-party/{n}/runtime-receipt.json',f'android/app/src/stillwater/assets/{n}/index.html'])
            for name in names:write(product,name,P.blob(ROOT,source,name))
            assets=content.expected_assets(product)
            for channel,kind in [('github-preview','apk'),('play','aab')]:
                package=Path(td)/'fixture.zip';prefix='assets/' if kind=='apk' else 'base/assets/'
                def create(extra=None):
                    with ZipFile(package,'w') as z:
                        for name,raw_ in assets.items():
                            if name.startswith('flutter_assets/'):z.writestr(prefix+name,raw_)
                        if extra:z.writestr(prefix+extra,b'synthetic')
                create();self.assertEqual(P.verify_package(ROOT,source,product,package,channel,'0.1.0-alpha.1',1,b'fixture','arm64'),P.ORDINARY)
                create(P.PACKAGE_MARK)
                with self.assertRaisesRegex(ValueError,'Held package'):P.verify_package(ROOT,source,product,package,channel,'0.1.0-alpha.1',1,b'fixture','arm64')
                create('stillwater/index.html')
                with self.assertRaises(ValueError):P.verify_package(ROOT,source,product,package,channel,'0.1.0-alpha.1',1,b'fixture','arm64')

    def test_exact_protected_plan_is_reused_only_for_actual_build_context(self):
        source='a'*40
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':P.REPO,'GITHUB_EVENT_NAME':'push',
             'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
             'GITHUB_SHA':source,'OCF_GUIDED_PLAN_RESULT':'success','SOURCE':source,'GUIDED_ANDROID_MODE':P.PENDING}
        self.assertTrue(P.verified_release_plan(source,P.PENDING,env))
        self.assertFalse(P.verified_release_plan(source,P.PENDING,{}))
        for field,value in [('OCF_GUIDED_PLAN_RESULT','failure'),('SOURCE','b'*40),('GITHUB_EVENT_NAME','workflow_dispatch'),('GUIDED_ANDROID_MODE',P.GUIDED),('GITHUB_REF_PROTECTED','false')]:
            with self.subTest(field=field),self.assertRaises(ValueError):
                P.verified_release_plan(source,P.PENDING,{**env,field:value})

    def test_distinct_candidate_path_and_no_provider_delivery(self):
        workflow=(ROOT/'.github/workflows/app-release-candidates.yml').read_text()
        self.assertIn('guided_android_release_policy.py --source "$source" --protected-build',workflow)
        self.assertIn('guided_args=(--guided-release-control "$PWD")',workflow)
        self.assertIn('if [[ "$FORMAT" != apk ]]; then',workflow)
        self.assertIn('"${guided_args[@]}"',workflow)
        for helper in ('build-android-eyes-open-preview.sh','rehearse-play-aab.sh'):
            s=(ROOT/'packaging'/helper).read_text();self.assertIn('--guided-release-control',s);self.assertIn('OCF_MAIN_GUIDED_RELEASE_CANDIDATE=true',s);self.assertIn('--prepare-archive',s)
        gradle=(ROOT/'android/app/build.gradle.kts').read_text();self.assertIn('check(!mainGuidedVisuals || !githubPreviewInstaller || mainGuidedRelease || sourcesQualification)',gradle);self.assertIn('!sourcesQualification || (!mainGuidedRelease && mainGuidedVisuals',gradle);self.assertIn('flutter.versionName == "0.1.0-alpha.999999"',gradle);self.assertIn('Guided production native/Dart/policy marks must agree',gradle)
        preview=(ROOT/'packaging/prepare-local-preview-pair.py').read_text();self.assertIn('guided_mode in (guided.ORDINARY, guided.PENDING)',preview)
        play=(ROOT/'packaging/play/admission.py').read_text();self.assertIn('raise Hold(\'Guided Play production candidate content verified; exact post-candidate delivery admission held\')',play)

if __name__=='__main__':unittest.main()
