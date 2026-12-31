import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import sys
import subprocess
from types import SimpleNamespace
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[3]
D=ROOT/'packaging/apple/tvos-release-draft';sys.path.insert(0,str(D))
import provider as p
import admission as a

def load(name):
    spec=importlib.util.spec_from_file_location(name,D/(name+'.py'))
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
diag=load('altool-diagnostic');prior=load('prior-no-send')

def history(builds=(),uploads=(),denied=False):
    def read(key,path,params):
        if path=='/v1/apps':return [{'id':a.APP,'attributes':{'bundleId':a.BUNDLE}}]
        if path.endswith('/appStoreVersions'):return [{'id':'fixture','attributes':{'platform':'TV_OS','versionString':'1.0','appStoreState':'PREPARE_FOR_SUBMISSION','releaseType':'AFTER_APPROVAL'}}]
        if path.endswith('/betaGroups'):return []
        if path=='/v1/builds':return list(builds)
        if path.endswith('/buildUploads'):
            if denied:raise p.asc.ScopeMismatch('fixture')
            return list(uploads)
        raise AssertionError(path)
    return read
def upload(n,state):return {'attributes':{'platform':'TV_OS','cfBundleShortVersionString':'1.0','cfBundleVersion':n,'state':{'state':state}}}
def build(n):return {'attributes':{'version':n,'processingState':'VALID','buildAudienceType':'APP_STORE_ELIGIBLE','expired':False}}

class Recovery(unittest.TestCase):
    def test_platform_literal_and_usage_status(self):
        self.assertEqual(diag.platform_argv(b'-t, --type {macos | ios | appletvos | visionos}\n--output-format {xml,json}')[0],'appletvos')
        self.assertEqual(diag.platform_argv(b'usage status, supported tvOS apps',b'--validate-app --type "{macos | ios | appletvos}"')[0],'appletvos')
        self.assertIsNone(diag.platform_argv(b'Supports tvOS apps but --type {ios,macos}')[0])
        self.assertEqual(diag.platform_argv(b'--type {ios | tvos}')[0],'tvos')
        self.assertIsNone(diag.platform_argv(b'--type {ios | tvos}',b'--type {ios | appletvos}')[0])

    def test_bounded_no_raw_error_diagnostics(self):
        raw=b'ERROR ITMS-90255 invalid platform --type tvos. secret=NeverPrintThis'
        r=diag.result(raw,1,'validation')
        self.assertIn('ITMS-90255',r['itms_codes'])
        self.assertIn('platform_or_argument',r['reason_indicators'])
        self.assertEqual(r['stage'],'validation')
        self.assertNotIn('NeverPrintThis',json.dumps(r))

    def test_prior_burn_never_reuse_and_only_exact_no_send(self):
        with self.assertRaises(ValueError):p.preflight(None,'362',history(),prior=('362',),verified_no_send=('362',))
        with self.assertRaises(ValueError):p.preflight(None,'363',history(),prior=('362',))
        self.assertEqual(p.preflight(None,'363',history(uploads=[upload('362','AWAITING_UPLOAD')]),prior=('362',),verified_no_send=('362',)),'API_VERIFIED')
        self.assertEqual(p.preflight(None,'363',history(denied=True),prior=('362',),verified_no_send=('362',),allow_pending_scope_mismatch=True),'EXACT_SCOPE_UNAVAILABLE')
        with self.assertRaises(ValueError):p.preflight(None,'363',history(builds=[build('362')]),prior=('362',),verified_no_send=('362',))
        with self.assertRaises(ValueError):p.preflight(None,'363',history(uploads=[upload('362','PROCESSING')]),prior=('362',),verified_no_send=('362',))
        with self.assertRaises(ValueError):p.preflight(None,'363',history(uploads=[upload('363','AWAITING_UPLOAD')]),prior=('362',),verified_no_send=('362',))

    def test_no_send_requires_exact_reviewed_burn_and_terminal_metadata(self):
        r=prior.proof_file()
        self.assertEqual(r['raw_job_log_sha256'],prior.LOG_SHA)
        self.assertEqual(r['post_preflight_reservation_count'],0)
        def read(path):
            if path.startswith('actions/runs/'):return {'id':prior.RUN,'path':prior.WORKFLOW,'head_sha':prior.CONTROL,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'status':'completed','conclusion':'failure'}
            return {'id':prior.JOB,'run_id':prior.RUN,'head_sha':prior.CONTROL,'name':'signed-candidate','status':'completed','conclusion':'failure','steps':[
                {'name':'Build and verify private signed tvOS candidate','conclusion':'success'},
                {'name':'Validate and upload exact verified TV candidate once; reconcile actual processing','conclusion':'failure'},
                {'name':'Destroy private signing state','conclusion':'success'}]}
        # The actual historical source script is supplied from exact commit in
        # this fixture via separate immutable baseline copy, never actual keys.
        old_script=Path(__file__).with_name('fixture_tv362_upload_order.txt').read_bytes()
        calls=[]
        def git(*args):
            if args[0]=='rev-parse':
                raw=(r['signing_blob'] if args[1].endswith(prior.SIGNING) else r['workflow_blob']).encode()+b'\n'
            elif args[1].endswith(prior.SIGNING):raw=old_script
            else:raw=json.dumps({'signed_proof':{'run':53016062898,'job':164157618073}}).encode()
            return SimpleNamespace(stdout=raw)
        actor=SimpleNamespace(git=git,immutable=lambda:None,reserved=lambda row:calls.append(row),APP=a.APP)
        policy={'prior_362_no_send_receipt_sha256':prior.RECEIPT_SHA}
        self.assertEqual(prior.verify(actor,policy,'363',{'362'},read=read,fetch_log=lambda:None),{'362'})
        self.assertEqual(calls[0]['run'],prior.RUN)
        for bad in ({}, {'prior_362_no_send_receipt_sha256':'0'*64}):
            with self.assertRaises(ValueError):prior.verify(actor,bad,'363',{'362'},read=read,fetch_log=lambda:None)
        with self.assertRaises(ValueError):prior.verify(actor,policy,'362',{'362'},read=read,fetch_log=lambda:None)
        # A retrieved but different/truncated full log cannot be ignored.
        with self.assertRaises(ValueError):prior.verify(actor,policy,'363',{'362'},read=read,fetch_log=lambda:b'mismatch')

    def test_new_upload_preserves_validation_final_reservation_then_send(self):
        # The historical 363 recovery still used the legacy provisional
        # parser. Verify that exact protected control, not current modern CLI.
        old=subprocess.check_output(['git','-C',str(ROOT),'show',
            'f42d277b4434b9b5dfe5ea69e8100abc51af4c43:packaging/apple/tvos-release-draft/signing.sh']).decode()
        src=old.split('  upload)\n')[1].split('  cleanup)')[0]
        self.assertLess(src.index('ALTOOL_VALIDATION_START'),src.index('altool --validate-app --type "$platform"'))
        self.assertLess(src.index('altool --validate-app'),src.index('reserved; verify_hash'))
        self.assertLess(src.index('reserved; verify_hash'),src.index('altool --upload-app --type "$platform"'))
        self.assertEqual(src.count('altool --upload-app'),1)

        # Current upload syntax is independently bound to the actual pinned
        # modern altool proof. Preserve the fresh immutable reservation gate,
        # provider preflight, validation and final signed hash recheck.
        current=(D/'signing.sh').read_text().split('  upload)\n')[1].split('  cleanup)')[0]
        self.assertIn('--platform appletvos',current)
        self.assertIn('--api-key',current);self.assertIn('--api-issuer',current)
        self.assertIn('--apple-id 6852250373',current);self.assertIn('--bundle-id org.ocfproject.ocf',current)
        self.assertNotIn('--type ',current)
        self.assertLess(current.index('preflight-reserved'),current.index('altool --validate-app "$state/verified.ipa"'))
        self.assertLess(current.index('altool --validate-app'),current.index('reserved; verify_hash'))
        self.assertLess(current.index('reserved; verify_hash'),current.index('altool --upload-app -f "$state/verified.ipa"'))
        self.assertEqual(current.count('altool --validate-app'),1)
        self.assertEqual(current.count('altool --upload-app'),1)
