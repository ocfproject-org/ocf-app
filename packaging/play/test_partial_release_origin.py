# SPDX-License-Identifier: Apache-2.0
"""Actual .388 job shape as synthetic metadata; never contacts providers."""
import copy
import hashlib
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import admission as a
import partial_release_origin as p
from desktop_promotion import ownership_marker
from publisher import Hold
from release_plan_receipt import PREFIX

SOURCE='a'*40
BASE='b'*40
TAG='v0.1.0-alpha.388'
RUN=53256501586
AAB='Android unsigned aab signing input'


def release():
    notes=f'# OCF App {TAG[1:]}\n\nTest release.\n\n## Fixes\n\n- Verified package.\n\nSource: {SOURCE}\nPrevious release source: {BASE}\n'
    receipt=f'{PREFIX} {TAG} {SOURCE} {BASE} {hashlib.sha256(notes.encode()).hexdigest()} {"1"*64} -->'
    return {'id':10,'tag_name':TAG,'draft':False,'prerelease':True,'published_at':'2027-01-02T06:35:58Z',
            'body':notes+'\n'+ownership_marker(SOURCE)+'\n'+receipt+'\n'}


class PartialTests(unittest.TestCase):
    def setUp(self):
        self.row={'id':RUN,'workflow_id':p.WORKFLOW_ID,'path':p.WORKFLOW,'head_sha':SOURCE,
                  'repository':{'id':p.REPO_ID},'head_repository':{'id':p.REPO_ID},
                  'event':'push','head_branch':'main','status':'completed','conclusion':'failure','run_attempt':1}
        self.event={'action':'completed','repository':{'id':p.REPO_ID},'workflow_run':copy.deepcopy(self.row)}
        self.ref={'ref':'refs/tags/'+TAG,'object':{'type':'commit','sha':SOURCE}}
        self.release=release(); self.tags=TAG; self.sdk=False;self.missing_count=False
        self.chain=SOURCE+'\n'+BASE
        self.jobs=[]
        for i,n in enumerate(sorted(p.PUBLICATION|p.ANDROID|{p.READINESS,p.REHEARSAL,p.LINUX,p.WINDOWS,p.SETUP,p.APPEND})):
            self.jobs.append({'name':n,'id':i+1,'head_sha':SOURCE,'run_id':RUN,'run_attempt':1,
                'status':'completed','conclusion':'success','runner_name':'synthetic runner',
                'steps':[{'name':'terminal fixture','status':'completed','conclusion':'success'}]})
        for name in (p.REHEARSAL,p.SETUP,p.APPEND):self.set_result(name,'skipped')
        self.set_result(p.WINDOWS,'failure')
        self.artifact={'id':100,'name':f'ocf-android-unsigned-aab-{SOURCE}-{RUN}-1','expired':False,
            'digest':'sha256:'+'d'*64,'size_in_bytes':123,'workflow_run':{'id':RUN,'repository_id':p.REPO_ID,
                'head_repository_id':p.REPO_ID,'head_branch':'main','head_sha':SOURCE}}
        self.meta=copy.deepcopy(self.artifact);self.artifacts=[self.artifact]

    def set_result(self,name,result):
        j=next(j for j in self.jobs if j['name']==name);j['conclusion']=result
        if result=='skipped':j.update(runner_name=None,steps=[])
        else:j.update(runner_name='synthetic runner',steps=[{'name':'terminal fixture','status':'completed','conclusion':result}])

    def enable_sdk(self):
        self.sdk=True;j=copy.deepcopy(next(j for j in self.jobs if j['name']==p.LINUX));j.update(name=p.SDK,id=999);self.jobs.append(j)

    def git(self,*args):
        if args==('rev-parse','HEAD'):return SOURCE
        if args==('rev-list','--first-parent',SOURCE):return self.chain
        if args==('show',SOURCE+':'+p.WORKFLOW):return '\n  windows-sources-sdk:\n    name: '+p.SDK+'\n' if self.sdk else '\n  windows:\n'
        if args==('tag','--points-at',SOURCE):return self.tags
        self.fail(f'unexpected git: {args}')

    def read(self,path,*,pages=False):
        if path==f'actions/runs/{RUN}':return self.row
        if path==f'actions/runs/{RUN}/attempts/1/jobs?per_page=100' and pages:
            return [{'jobs':self.jobs,'total_count':len(self.jobs)+self.missing_count}]
        if path=='git/ref/tags/'+TAG:return self.ref
        if path=='releases/tags/'+TAG:return self.release
        if path==f'actions/runs/{RUN}/artifacts?per_page=100' and pages:return [{'artifacts':self.artifacts,'total_count':len(self.artifacts)}]
        if path=='actions/artifacts/100':return self.meta
        self.fail(f'unexpected metadata: {path}')

    def verify(self,lane='play'):
        return p.verify_partial(RUN,SOURCE,SOURCE,self.row,read=self.read,git=self.git,lane=lane,event=self.event)

    def candidate(self):
        with tempfile.TemporaryDirectory() as folder:
            evt=Path(folder)/'event.json';evt.write_text(json.dumps(self.event))
            with patch.object(a,'git',side_effect=self.git),patch.object(a,'gh',side_effect=self.read), \
                 patch.object(a,'ci_source',return_value={'head':SOURCE,'checks':{x:i+1 for i,x in enumerate(a.REQUIRED)}}), \
                 patch.object(a.subprocess,'run',return_value=type('Result',(),{'returncode':0})()), \
                 patch.dict(os.environ,{'GITHUB_EVENT_NAME':'workflow_run','GITHUB_EVENT_PATH':str(evt)}):
                return a.candidate(RUN,{})

    def test_actual_388_shaped_partial_and_sdk_successor(self):
        self.assertEqual(self.verify()[0],TAG);self.assertEqual(self.verify('changelog')[0],TAG)
        self.assertEqual(self.candidate()['artifact_id'],100)
        self.enable_sdk();self.set_result(p.SDK,'failure')
        self.assertEqual(self.verify()[0],TAG)
        self.set_result(p.SDK,'success');self.assertEqual(self.verify()[0],TAG)

    def test_linux_only_failure_and_windows_setup_or_append_failure(self):
        self.set_result(p.LINUX,'failure');self.set_result(p.WINDOWS,'success');self.set_result(p.SETUP,'success');self.set_result(p.APPEND,'success')
        self.assertEqual(self.verify()[0],TAG)
        self.set_result(p.LINUX,'success');self.set_result(p.SETUP,'failure');self.set_result(p.APPEND,'skipped')
        self.assertEqual(self.verify()[0],TAG)
        self.set_result(p.SETUP,'success');self.set_result(p.APPEND,'failure');self.assertEqual(self.verify()[0],TAG)

    def test_every_positive_job_failure_or_skip_blocks_play(self):
        for name in sorted(p.PUBLICATION|p.ANDROID|{p.READINESS}):
            for state in ('failure','skipped','cancelled'):
                with self.subTest(name=name,state=state):
                    self.set_result(name,state)
                    with self.assertRaises(ValueError):self.verify()
                    self.set_result(name,'success')
        self.set_result(p.LINUX,'failure')
        with self.assertRaises(ValueError):self.verify()

    def independent_fixture(self):
        self.enable_sdk();self.set_result(p.LINUX,'failure');self.set_result(p.WINDOWS,'success')
        for name in ('Verify hosted desktop packages for promotion','Publish only verified desktop installers from main','Confirm complete immutable published history',p.SETUP,p.APPEND):self.set_result(name,'skipped')
        apks={f'ocf-preview_{TAG[1:]}_android_{arch}.apk' for arch in ('arm64','x64','armv7')}
        names=apks|{n+'.sha256' for n in apks}|{'SHA256SUMS.txt','OCF-ANDROID-PREVIEW-UPDATE.json','OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json','OCF-ANDROID-UPDATE.json'}
        expected={n:'sha256:'+'1'*64 for n in names}
        original_names={'plan','tag','Freeze the release notes before building'}|{f'Android unsigned preview-{a} signing input' for a in ('arm64','x64','armv7')}
        proof={'schema':1,'kind':'verified-independent-android-publication','tag':TAG,'source':SOURCE,'run_id':RUN,'run_attempt':1,'release_id':self.release['id'],'body_sha256':hashlib.sha256(self.release['body'].encode()).hexdigest(),'runtime_proof_sha256':'2'*64,'assets':expected,
               'origin_jobs':{j['name']:j['id'] for j in self.jobs if j['name'] in original_names},'origin_artifacts':{arch:{'id':400+i,'name':f'ocf-github-preview-{arch}-unsigned-{SOURCE}-{RUN}-1','size_in_bytes':100,'digest':'sha256:'+'3'*64} for i,arch in enumerate(('arm64','x64','armv7'))}}
        raw=json.dumps(proof).encode();self.release['assets']=[{'name':n,'id':101+i,'state':'uploaded','digest':d,'size':100} for i,(n,d) in enumerate(expected.items())]+[{'name':p.INDEPENDENT_RECEIPT,'id':900,'state':'uploaded','size':len(raw),'digest':'sha256:'+hashlib.sha256(raw).hexdigest()}]
        return raw

    def test_android_independent_origin_does_not_require_desktop_publish(self):
        raw=self.independent_fixture()
        def git(*args):
            if args==('show',SOURCE+':'+p.WORKFLOW):return '\n  windows-sources-sdk:\n    name: '+p.SDK+'\n audio-runtime-pending'
            if args==('show',SOURCE+':packaging/publish-local-preview-draft.py'):return p.INDEPENDENT_RECEIPT
            return self.git(*args)
        def verify(lane,asset=raw):return p.verify_partial(RUN,SOURCE,SOURCE,self.row,read=self.read,git=git,lane=lane,read_asset=lambda aid:asset)
        self.assertEqual(verify('play')[0],TAG);self.assertEqual(verify('changelog')[0],TAG)
        with self.assertRaisesRegex(ValueError,'receipt bytes differ'):verify('play',raw+b'x')
        self.set_result(AAB,'failure')
        with self.assertRaisesRegex(ValueError,'complete Android inputs'):verify('play')
        self.set_result(AAB,'success');self.release['assets'][0]['digest']='sha256:'+'f'*64
        with self.assertRaisesRegex(ValueError,'asset missing or changed'):verify('play')

    def test_changelog_independence_but_never_weakens_play(self):
        self.set_result(AAB,'failure');self.assertEqual(self.verify('changelog')[0],TAG)
        with self.assertRaises(ValueError):self.verify()
        for state in ('failure','skipped'):
            self.set_result(p.READINESS,state)
            self.assertEqual(self.verify('changelog')[0],TAG)
            with self.assertRaises(ValueError):self.verify()
        self.set_result(p.READINESS,'cancelled')
        with self.assertRaises(ValueError):self.verify('changelog')
        self.set_result(p.READINESS,'success')
        self.set_result('Confirm complete immutable published history','failure')
        with self.assertRaises(ValueError):self.verify('changelog')

    def test_job_inventory_provenance_and_setup_skip_denials(self):
        original=copy.deepcopy(self.jobs)
        for rows in (original[:-1],original+[original[0]],
                     [dict(j,run_attempt=2) if j['name']==AAB else j for j in original],
                     [dict(j,head_sha=BASE) if j['name']==AAB else j for j in original],
                     [dict(j,run_id=RUN+1) if j['name']==AAB else j for j in original],
                     [dict(j,runner_name=None) if j['name']==AAB else j for j in original],
                     [dict(j,steps=[]) if j['name']==AAB else j for j in original],
                     [dict(j,status='in_progress') if j['name']==AAB else j for j in original]):
            self.jobs=rows
            with self.assertRaises(ValueError):self.verify()
        self.jobs=original;self.missing_count=True
        with self.assertRaises(ValueError):self.verify()
        self.missing_count=False;self.set_result(p.SETUP,'success')
        with self.assertRaises(ValueError):self.verify()

    def test_cancel_attempt_two_event_and_unpublished_or_edited_history_denied(self):
        for key,value in (('run_attempt',2),('status','in_progress'),('conclusion','cancelled'),('head_branch','other'),('event','workflow_dispatch'),('workflow_id',1),('head_sha',BASE)):
            row=copy.deepcopy(self.row);self.row[key]=value
            with self.assertRaises(ValueError):self.verify()
            self.row=row
        self.event['action']='requested'
        with self.assertRaises(ValueError):self.verify()
        self.event['action']='completed'
        self.chain=BASE
        with self.assertRaises(ValueError):self.verify()
        self.chain=SOURCE+'\n'+BASE
        self.tags=''
        with self.assertRaises(ValueError):self.verify()
        self.tags=TAG;self.ref['object']['sha']=BASE
        with self.assertRaises(ValueError):self.verify()
        self.ref['object']['sha']=SOURCE
        self.release['draft']=True
        with self.assertRaises(ValueError):self.verify()
        self.release=release();self.release['body']=self.release['body'].replace('Verified package','Altered package')
        with self.assertRaises(ValueError):self.verify()

    def test_partial_candidate_stale_or_altered_artifact_denied(self):
        original=copy.deepcopy(self.meta)
        for key,value in (('digest','sha256:'+'e'*64),('expired',True),('size_in_bytes',124),('id',101),('workflow_run',{'id':RUN,'head_sha':SOURCE})):
            self.meta={**original,key:value}
            with self.assertRaises(Hold):self.candidate()
        self.meta=original;self.artifacts=[]
        with self.assertRaises(Hold):self.candidate()

    def test_current_ci_failure_prevents_partial_candidate(self):
        # All partial origin and artifact witnesses pass; only required main CI fails.
        with tempfile.TemporaryDirectory() as d:
            event=Path(d)/'event.json';event.write_text(json.dumps(self.event))
            with patch.object(a,'git',side_effect=self.git),patch.object(a,'gh',side_effect=self.read), \
                 patch.object(a,'ci_source',side_effect=Hold('Exact protected CI checks not successful')), \
                 patch.dict(os.environ,{'GITHUB_EVENT_NAME':'workflow_run','GITHUB_EVENT_PATH':str(event)}):
                with self.assertRaisesRegex(Hold,'Exact protected CI checks not successful'):a.candidate(RUN,{})

    def test_workflows_only_schedule_credential_free_guard_before_provider(self):
        play=(a.ROOT/a.WORKFLOW).read_text();sync=(a.ROOT/'.github/workflows/repository-changelog-sync.yml').read_text()
        self.assertIn("github.event.workflow_run.conclusion == 'failure'",play)
        self.assertIn("github.event.workflow_run.conclusion == 'failure' && github.ref_protected",sync)
        self.assertLess(sync.index('python3 packaging/partial_release_origin.py'),sync.index('python3 packaging/sync-repository-changelog.py'))
        self.assertNotIn('id-token: write',sync);self.assertNotIn('contents: write',sync)

if __name__=='__main__':unittest.main()
