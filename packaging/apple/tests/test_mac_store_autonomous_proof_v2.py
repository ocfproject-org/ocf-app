"""Credential-free fresh .322 signed-only exact admission tests."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

P=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('v2',P/'mac-store-autonomous-proof-v2-admission.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
ENV={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.original.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch',
     'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
     'GITHUB_WORKFLOW_REF':m.original.REPO+'/'+m.WORKFLOW+'@refs/heads/main','OCF_MAC_SIGNED_PROOF_SCOPE':m.SCOPE,
     'OCF_MAC_SIGNED_PROOF_V2_ENABLED':'true','OCF_REVIEWED_SHA':m.PRODUCT,'OCF_APPLE_BUILD_NUMBER':'322',
     'OCF_APPLE_VERSION':'0.1.0','OCF_APPROVED_WORKFLOW_SHA':'a'*40,'GITHUB_SHA':'a'*40,'GITHUB_RUN_ID':'123'}
class ExactProof(unittest.TestCase):
    def test_policy_and_context(self):
        self.assertEqual(m.admission(ENV,check=False)['candidate']['source'],m.PRODUCT)
        for k,v in [('OCF_APPLE_BUILD_NUMBER','295'),('OCF_REVIEWED_SHA','b'*40),
                    ('GITHUB_REF_PROTECTED','false'),('GITHUB_RUN_ATTEMPT','2'),
                    ('GITHUB_SHA','b'*40),('OCF_MAC_SIGNED_PROOF_V2_ENABLED','false')]+[(x,'true') for x in m.COMPETING]:
            with self.assertRaises(ValueError):m.admission(dict(ENV,**{k:v}),check=False)
    def test_stage_exact_manifest_and_no_symlink(self):
        with tempfile.TemporaryDirectory() as root:
            p=Path(root);(p/'notes').mkdir();f=p/'notes/bundled-changelog.md';f.write_text('public sample')
            sha=hashlib.sha256(f.read_bytes()).hexdigest()
            d={'candidate':{'stage_files':1,'stage_manifest_sha256':m.digest({'notes/bundled-changelog.md':sha}),'release_receipt_sha256':sha}}
            m.stage_check(d,p)
            f.write_text('altered')
            with self.assertRaises(ValueError):m.stage_check(d,p)
            f.write_text('public sample');(p/'other').symlink_to(f)
            with self.assertRaises(ValueError):m.stage_check(d,p)
    def test_exact_unsigned_receipts_and_changed_provider_hold(self):
        d=m.policy();c=d['candidate'];run=c['native_run']
        rows={'actions/runs/52073905635':run}
        for job in c['jobs']:rows['actions/jobs/'+str(job['id'])]=job
        rows['actions/artifacts/'+str(c['stage_artifact_id'])]={'id':c['stage_artifact_id'],'name':'mac-store-native-rehearsal-v2-public-stage',
            'digest':'sha256:'+c['stage_artifact_sha256'],'workflow_run':{'id':run['id'],'head_branch':'main','head_sha':m.PRODUCT}}
        body='fixture public body';c['release_body_sha256']=hashlib.sha256(body.encode()).hexdigest()
        rows['releases/tags/'+m.TAG]={'id':c['release_id'],'tag_name':m.TAG,'target_commitish':m.PRODUCT,
            'prerelease':True,'draft':False,'published_at':'published','body':body}
        rows['git/ref/tags/'+m.TAG]={'ref':'refs/tags/'+m.TAG,'object':{'type':'commit','sha':m.PRODUCT}}
        with mock.patch.object(m.ci,'verify_checks'),mock.patch.object(m.original,'metadata'),mock.patch.object(m.prior,'environment'):
            m.metadata(d,read=rows.__getitem__)
            rows['actions/artifacts/'+str(c['stage_artifact_id'])]['digest']='sha256:'+'b'*64
            with self.assertRaises(ValueError):m.metadata(d,read=rows.__getitem__)
    def test_no_delivery_or_credentials_in_public_stage(self):
        w=(m.ROOT/m.WORKFLOW).read_text()
        script=(P/'mac-app-store-signed-proof-v2.sh').read_text()
        self.assertIn('mac-app-store-signing-core-v2.sh',script)
        self.assertIn('cleanup)',script)
        self.assertIn('environment: apple-mac-store-autonomous',w)
        self.assertIn('concurrency:',w)
        self.assertIn('if: always()',w)
        self.assertNotIn('secrets.',w.split('  signed-proof:')[0])
        for s in ('--upload-app','--validate-app','APPLE_UPLOAD_P8','contents: write','notarytool'):
            self.assertNotIn(s,w);self.assertNotIn(s,script)
        self.assertEqual(w.count('actions/upload-artifact@'),1)
        self.assertIn('path: ${{ runner.temp }}/ocf-apple-public-stage',w)
if __name__=='__main__':unittest.main()
