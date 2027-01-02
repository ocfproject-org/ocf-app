# SPDX-License-Identifier: Apache-2.0
import copy
import hashlib
import json
from types import SimpleNamespace
import importlib
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
P=importlib.import_module('prepare-local-preview-pair')
TAG='v0.1.0-alpha.310'; SOURCE='a'*40; RUN=42


def fixture():
    base=f'actions/runs/{RUN}'
    jobs=[dict(name=name,id=i+1,status='completed',conclusion='success',head_sha=SOURCE,run_id=RUN,run_attempt=1)
          for i,name in enumerate(['plan','tag','Freeze the release notes before building',
              *[f'Android unsigned preview-{a} signing input' for a in P.ARCHES]])]
    artifacts=[dict(id=i+100,name=f'ocf-github-preview-{a}-unsigned-{SOURCE}-{RUN}-1',expired=False,size_in_bytes=123,
                    digest='sha256:'+'0'*64,workflow_run=dict(id=RUN,repository_id=P.REPO_ID,head_repository_id=P.REPO_ID,head_branch='main',head_sha=SOURCE))
               for i,a in enumerate(P.ARCHES)]
    return {base+'/attempts/1':dict(id=RUN,run_attempt=1,path=P.WORKFLOW,workflow_id=P.WORKFLOW_ID,event='push',head_branch='main',
                  head_sha=SOURCE,status='completed',conclusion='failure',repository={'id':P.REPO_ID},head_repository={'id':P.REPO_ID}),
            base+'/attempts/1/jobs?per_page=100':dict(total_count=len(jobs),jobs=jobs),
            base+'/artifacts?per_page=100':dict(total_count=len(artifacts),artifacts=artifacts),
            f'git/ref/tags/{TAG}':dict(ref='refs/tags/'+TAG,object=dict(type='commit',sha=SOURCE)),
            f'releases/tags/{TAG}':dict(id=1,tag_name=TAG,target_commitish=SOURCE,draft=False,prerelease=True,published_at='now',body='fixture',assets=[])}


class Tests(unittest.TestCase):
    def test_optional_armv7_input_is_independent_of_legacy_pair_metadata(self):
        rows=fixture();base=f'actions/runs/{RUN}'
        jobs=rows[base+'/attempts/1/jobs?per_page=100'];art=rows[base+'/artifacts?per_page=100']
        legacy=P.records(TAG,SOURCE,RUN,rows.__getitem__)
        j={**jobs['jobs'][-1],'name':'Android unsigned preview-armv7 signing input','id':999}
        a={**art['artifacts'][-1],'name':f'ocf-github-preview-armv7-unsigned-{SOURCE}-{RUN}-1','id':999}
        jobs['jobs'].append(j);jobs['total_count']+=1;art['artifacts'].append(a);art['total_count']+=1
        self.assertEqual(P.records(TAG,SOURCE,RUN,rows.__getitem__),legacy)
        jmap, amap, _, _=P.records(TAG,SOURCE,RUN,rows.__getitem__,arches=P.ARMV7)
        self.assertEqual(set(amap),{'armv7'});self.assertEqual(len(jmap),4)
        j['conclusion']='failure'
        with self.assertRaises(ValueError):P.records(TAG,SOURCE,RUN,rows.__getitem__,arches=P.ARMV7)
        self.assertEqual(P.records(TAG,SOURCE,RUN,rows.__getitem__),legacy)

    def setUp(self): self.rows=fixture()
    def records(self): return P.records(TAG,SOURCE,RUN,read=lambda key:copy.deepcopy(self.rows[key]))
    def test_original_preview_jobs_succeed_even_if_unrelated_job_failed(self):
        jobs,artifacts,_,_=self.records()
        self.assertEqual(len(jobs),5);self.assertEqual(set(artifacts),set(P.ARCHES))
    def test_pinned_empty_draft_requires_exact_id_body_and_original_jobs(self):
        body='frozen fixture'; pin=hashlib.sha256(body.encode()).hexdigest()
        draft={**self.rows[f'releases/tags/{TAG}'],'draft':True,'published_at':None,'body':body}
        self.rows['releases/1']=draft
        def selected(**kwargs):
            return P.records(TAG,SOURCE,RUN,read=self.rows.__getitem__,
                             frozen_release_id=1,frozen_body_sha256=pin,**kwargs)
        jobs,artifacts,_,receipt=selected()
        self.assertEqual(len(jobs),5);self.assertEqual(set(artifacts),set(P.ARCHES))
        self.assertIs(receipt['draft'],True)
        for field,value in [('id',2),('tag_name','v0.1.0-alpha.311'),('target_commitish','b'*40),
                            ('draft',False),('prerelease',False),('published_at','now'),
                            ('assets',[{'name':'unexpected'}]),('body','different')]:
            with self.subTest(field=field):
                self.rows['releases/1']={**draft,field:value}
                with self.assertRaises(ValueError):selected()
        self.rows['releases/1']=draft
        self.rows[f'actions/runs/{RUN}/attempts/1/jobs?per_page=100']['jobs'][-1]['conclusion']='failure'
        with self.assertRaises(ValueError):selected()

    def test_draft_retry_accepts_only_matching_verified_existing_assets(self):
        body='fixture';pin=hashlib.sha256(body.encode()).hexdigest();digest='sha256:'+'a'*64
        self.rows['releases/1']={**self.rows[f'releases/tags/{TAG}'],'draft':True,'published_at':None,'body':body,
                                'assets':[{'name':'verified.apk','state':'uploaded','digest':digest}]}
        def select(expected):
            return P.records(TAG,SOURCE,RUN,read=self.rows.__getitem__,frozen_release_id=1,
                             frozen_body_sha256=pin,verified_existing_assets=expected)
        self.assertEqual(select({'verified.apk':digest})[-1]['assets'][0]['digest'],digest)
        for expected in (None,{}, {'verified.apk':'sha256:'+'b'*64}):
            with self.subTest(expected=expected),self.assertRaises(ValueError):select(expected)

    def test_incomplete_or_malformed_frozen_draft_pin_holds(self):
        for release_id,digest in ((1,None),(None,'a'*64),(0,'a'*64),(True,'a'*64),(1,'bad')):
            with self.subTest(release_id=release_id,digest=digest),self.assertRaises(ValueError):
                P.frozen_draft_identity(release_id,digest)
        self.assertFalse(P.frozen_draft_identity(None,None))

    def test_wrong_run_or_job_retries_hold(self):
        key=f'actions/runs/{RUN}/attempts/1'
        for field,value in [('run_attempt',2),('head_sha','b'*40),('workflow_id',7),('event','workflow_dispatch'),('head_branch','other')]:
            with self.subTest(field=field):
                self.rows=fixture();self.rows[key][field]=value
                with self.assertRaises(ValueError):self.records()
        for field,value in [('run_attempt',2),('conclusion','failure'),('head_sha','b'*40),('run_id',99)]:
            self.rows=fixture();self.rows[key+'/jobs?per_page=100']['jobs'][-1][field]=value
            with self.assertRaises(ValueError):self.records()
    def test_missing_duplicate_or_retried_arch_artifact_holds(self):
        key=f'actions/runs/{RUN}/artifacts?per_page=100'
        for mode in ('missing','duplicate','retry','source','expired','digest'):
            with self.subTest(mode=mode):
                self.rows=fixture();bucket=self.rows[key];a=bucket['artifacts'][-1]
                if mode=='missing':bucket['artifacts'].pop()
                elif mode=='duplicate':bucket['artifacts'].append(copy.deepcopy(a))
                elif mode=='retry':a['name']=a['name'][:-1]+'2'
                elif mode=='source':a['workflow_run']['head_sha']='b'*40
                elif mode=='expired':a['expired']=True
                elif mode=='digest':a['digest']='sha256:bad'
                bucket['total_count']=len(bucket['artifacts'])
                with self.assertRaises(ValueError):self.records()
    def test_zip_digest_and_full_membership(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);path=root/'a.zip';out=root/'out';name=f'ocf-preview_{TAG[1:]}_android_arm64_unsigned.apk'
            with zipfile.ZipFile(path,'w') as z:
                for member in (name,'SHA256SUMS.txt','bundled-changelog.md','release-notes.md','eyes-open-native-SHA256SUMS.txt','eyes-open-source-notices.txt','locale-package-receipt.json','extra'):
                    z.writestr(member,'x')
            rec=dict(size_in_bytes=path.stat().st_size,digest='sha256:'+'0'*64)
            with self.assertRaisesRegex(ValueError,'digest'):P.extract(path,out,rec,TAG[1:],'arm64')
            self.assertFalse(out.exists());rec['digest']='sha256:'+P.digest(path)
            with self.assertRaisesRegex(ValueError,'membership'):P.extract(path,out,rec,TAG[1:],'arm64')
    def test_lock_failure_partial_and_no_overwrite(self):
        with tempfile.TemporaryDirectory() as td:
            output=Path(td)/'pair'
            with self.assertRaises(RuntimeError):
                with P.transaction(output) as (_,final):
                    (final/'one.apk').write_bytes(b'x')
                    with self.assertRaises(BlockingIOError):
                        with P.transaction(output): pass
                    raise RuntimeError('other ABI failed')
            self.assertFalse(output.exists());self.assertFalse(list(Path(td).glob('*.partial-*')))
            with P.transaction(output) as (_,final):
                (final/'two').write_bytes(b'two')
            self.assertEqual((output/'two').read_bytes(),b'two')
            with self.assertRaisesRegex(ValueError,'already exists'):
                with P.transaction(output):pass
    def test_existing_destination_never_overwritten(self):
        with tempfile.TemporaryDirectory() as td:
            output=Path(td)/'pair'
            with self.assertRaisesRegex(ValueError,'appeared'):
                with P.transaction(output) as (_,final):
                    output.mkdir();(output/'original').write_bytes(b'original');(final/'signed').write_bytes(b'x')
            self.assertEqual((output/'original').read_bytes(),b'original')
    def test_local_signer_opaque_single_password_and_failed_second_abi(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);keydir=root/'keys';keydir.mkdir();output=root/'pair'
            for filename in ('test-identity.p12','secret'):
                (keydir/filename).touch(mode=0o600)
            apks={a:root/(a+'.apk') for a in P.ARCHES}
            for apk in apks.values():apk.write_bytes(b'fixture')
            calls=[]
            def fake_run(argv,**kw):
                calls.append(argv)
                self.assertEqual(argv.count('--ks-pass'),1);self.assertNotIn('--key-pass',argv)
                self.assertEqual(argv[argv.index('--ks-pass')+1],'file:'+str(keydir/'secret'))
                target=Path(argv[argv.index('--out')+1]);target.write_bytes(b'dummy')
                target.with_suffix('.apk.idsig').write_bytes(b'dummy')
                return SimpleNamespace(returncode=0 if len(calls)==1 else 1)
            schemes=b'Verified using v2 scheme (APK Signature Scheme v2): true\nVerified using v3 scheme (APK Signature Scheme v3): true\n'
            with patch.dict(os.environ,{'ANDROID_HOME':str(root/'sdk'),'OCF_ANDROID_SIGNING_DIR':str(keydir)},clear=True), \
                 patch.object(P.subprocess,'run',side_effect=fake_run),patch.object(P,'command',return_value=schemes):
                with self.assertRaisesRegex(ValueError,'signer failed'):
                    with P.transaction(output) as (_,final):P.sign_pair(final,apks,TAG)
            self.assertEqual(len(calls),2);self.assertFalse(output.exists())
    def test_reviewed_existing_preview_pending_uses_normal_original_gate(self):
        import guided_android_release_policy as G
        import android_release_abi as A
        args=SimpleNamespace(tag=TAG,source=SOURCE,run_id=RUN,output=Path('/not-created'),sign=True)
        def fake_git(*argv):
            if argv[0]=='remote':return 'https://github.com/'+P.REPO
            if argv[0]=='rev-list':return SOURCE+'\n'+P.FIRST_SOURCE
            raise AssertionError(argv)
        with patch.object(P,'git',side_effect=fake_git), \
             patch.object(P,'gh',return_value={'object':{'sha':SOURCE}}), \
             patch.object(A,'from_git',return_value=A.TRIPLE_PROFILE), \
             patch.object(P,'records',side_effect=ValueError('Original hosted records still required')) as original, \
             patch.object(P,'sign_pair') as signer:
            for mode in (G.ORDINARY,G.PENDING):
                with self.subTest(mode=mode),patch.object(G,'selected',return_value=(mode,None,{})), \
                     self.assertRaisesRegex(ValueError,'Original hosted records still required'):
                    P.prepare(args)
            self.assertEqual(original.call_count,2)
            for mode in (G.GUIDED,'unknown'):
                with self.subTest(mode=mode),patch.object(G,'selected',return_value=(mode,None,{})), \
                     self.assertRaisesRegex(ValueError,'Only ordinary or reviewed'):
                    P.prepare(args)
            self.assertEqual(original.call_count,2)
            signer.assert_not_called()

    def test_wrong_tag_or_unstaged_source_boundary(self):
        for tag in ('v0.1.0-alpha.302','v0.1.0-alpha.0310','v0.1.0','../../x'):
            with self.assertRaises(ValueError):P.identity(tag,SOURCE,RUN)

if __name__=='__main__':unittest.main()
