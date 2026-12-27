"""Credential-free admission and redaction fixtures for consumed-build validation."""
import importlib.util
import json
import os
from pathlib import Path
import plistlib
import tempfile
import unittest
from unittest import mock

P=Path(__file__).resolve().parents[1]
def load(name):
    s=importlib.util.spec_from_file_location(name,P/(name+'.py'))
    m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m

a=load('mac-store-validation-admission')
d=load('mac-store-validation-diagnostic')
ENV={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':a.u.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch',
     'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
     'GITHUB_WORKFLOW_REF':a.u.REPO+'/'+a.WORKFLOW+'@refs/heads/main',
     'OCF_MAC_VALIDATION_SCOPE':a.SCOPE,'OCF_MAC_VALIDATION_ENABLED':'true',
     'OCF_REVIEWED_SHA':a.u.PRODUCT,'OCF_APPLE_BUILD_NUMBER':'295','OCF_APPLE_VERSION':'0.1.0',
     'OCF_APPROVED_WORKFLOW_SHA':'a'*40,'GITHUB_SHA':'a'*40,'GITHUB_RUN_ID':'123'}

class Admission(unittest.TestCase):
    def test_context(self):
        self.assertEqual(a.admission(ENV,check=False)['proof_run']['id'],52053187564)
        for name,value in [('GITHUB_RUN_ATTEMPT','2'),('GITHUB_REF','refs/heads/dev'),
                           ('GITHUB_REF_PROTECTED','false'),('OCF_MAC_VALIDATION_ENABLED','false'),
                           ('OCF_REVIEWED_SHA','b'*40),('OCF_APPLE_BUILD_NUMBER','296'),
                           ('OCF_APPLE_VERSION','1.0'),('GITHUB_SHA','b'*40),
                           ('GITHUB_RUN_ID',str(a.FAILED_RUN)),('OCF_MAC_UPLOAD_ENABLED','true'),
                           ('OCF_MAC_SIGNED_PROOF_ENABLED','true'),('OCF_IOS_AUTONOMOUS_UPLOAD_ENABLED','true')]:
            with self.subTest(name=name),self.assertRaises(ValueError):
                a.admission(dict(ENV,**{name:value}),check=False)
    def test_terminal_prior_witness(self):
        job=dict(a.JOB,steps=[{'number':n,'name':s,'conclusion':c,'status':'completed'} for n,s,c in a.STEPS])
        def read(path):return a.RUN if '/runs/' in path else job
        a.failed_metadata(read)
        job['steps'][6]['conclusion']='success'
        with self.assertRaises(ValueError):a.failed_metadata(read)
        job['steps'][6]['conclusion']='failure'
        job['steps'][7]['conclusion']='failure'
        with self.assertRaises(ValueError):a.failed_metadata(read)
    def test_existing_reservation_unchanged_and_no_writer(self):
        expected={'schema':1,'kind':'mac-upload-burn-once','app':a.u.APP,
                  'platform':'MAC_OS','version':a.u.VERSION,'build':a.u.BUILD,
                  'audience':'APP_STORE_ELIGIBLE','source':a.u.PRODUCT,
                  'workflow':a.FAILED_CONTROL,'run':a.FAILED_RUN,'attempt':1,
                  'private_signed_proof_run':52053187564,'private_signed_proof_job':160949166569}
        with mock.patch.object(a.u,'immutable'),mock.patch.object(a.u,'remote_ref',return_value=a.CONSUMED_BLOB),mock.patch.object(a.u,'git',side_effect=[mock.Mock(),mock.Mock(stdout=b'blob\n'),mock.Mock(stdout=a.u.canonical(expected))]) as git:
            a.consumed_reservation()
            self.assertEqual([c.args[0] for c in git.call_args_list],['fetch','cat-file','cat-file'])
        for ref in (None,'b'*40):
            with mock.patch.object(a.u,'immutable'),mock.patch.object(a.u,'remote_ref',return_value=ref),mock.patch.object(a.u,'git') as git:
                with self.assertRaises(ValueError):a.consumed_reservation()
                git.assert_not_called()
    def test_source_completely_separates_diagnostic_and_upload(self):
        w=(P.parents[1]/a.WORKFLOW).read_text()
        s=(P/'mac-store-validation-signing.sh').read_text()
        old=(P/'mac-store-autonomous-signing.sh').read_text()
        helpers=old[old.index('# Diagnose the exact'):old.index('case "${1:-}" in')]
        self.assertIn(helpers,s)
        self.assertIn('needs: [public-stage, provider-preflight]',w)
        self.assertIn('environment: apple-mac-store-autonomous',w)
        self.assertNotIn('contents: write',w)
        self.assertNotIn('reserve-once:',w)
        self.assertNotIn('mac-store-autonomous-signing.sh',w)
        self.assertNotIn('--upload-app',s)
        self.assertEqual(s.count('xcrun altool --validate-app'),1)
        self.assertEqual(s.count('mac-store-autonomous-asc.py" "$key" preflight'),2)
        self.assertEqual(w.count('actions/upload-artifact@'),1)
        self.assertIn('path: ${{ runner.temp }}/ocf-apple-public-stage',w)
        self.assertIn('if: always()',w)
        self.assertIn('trap \'rm -f -- "$key"\' EXIT',s)

class Classifier(unittest.TestCase):
    def test_exact_tool_help(self):
        raw=b'--validate-app --type macos --apiKey --apiIssuer --output-format xml'
        self.assertTrue(d.check_help(raw))
        self.assertFalse(d.check_help(raw.replace(b'macos',b'osx')))
        self.assertTrue(d.help_witness(raw.replace(b'macos',b'osx'))['osx'])
        self.assertFalse(d.check_help(raw.replace(b'--apiIssuer',b'--apiIssuerX')))
    def test_structured_error_only_vocabulary(self):
        hidden='person@example.net /private/key.p8 token-987654321'
        obj={'product-errors':[{'code':-19209,'message':'ITMS-90238 invalid signature; '+hidden,
                                 'userInfo':{'NSLocalizedFailureReason':'Invalid bundle identifier; '+hidden},
                                 'status':403,'secret':hidden}],
             'debug': 'ITMS-12345', 'account':'401'}
        for raw in (plistlib.dumps(obj),json.dumps(obj).encode(),b'2026 diagnostic-prefix\n'+plistlib.dumps(obj)+b'\nprivate tail'):
            result=d.classify(raw,1)
            self.assertEqual(result['itms_codes'],['ITMS-90238'])
            self.assertEqual(result['altool_numeric_codes'],[-19209])
            self.assertEqual(result['http_status_codes'],[403])
            self.assertEqual(result['reason_indicators'],['bundle_identity','signature_or_entitlement'])
            self.assertEqual(result['outcome'],'VALIDATION_NOT_CONFIRMED_NO_UPLOAD')
            self.assertTrue(result['structured_output'])
            self.assertNotIn(hidden,json.dumps(result))
    def test_text_error_only(self):
        raw=b'ERROR: ITMS-90022 missing required icon HTTP status 422; /private/key.p8\nDEBUG: a@example.net\nError Code: -19232'
        result=d.classify(raw,2)
        self.assertEqual(result['itms_codes'],['ITMS-90022'])
        self.assertEqual(result['altool_numeric_codes'],[-19232])
        self.assertEqual(result['http_status_codes'],[422])
        self.assertEqual(result['reason_indicators'],['metadata_or_privacy'])
        self.assertNotIn('/private/',json.dumps(result))
    def test_unknown_and_success_do_not_authorize_delivery(self):
        r=d.classify(b'opaque value user@example.net',1)
        self.assertFalse(r['structured_output']);self.assertEqual(r['reason_indicators'],[])
        self.assertNotIn('example',json.dumps(r))
        self.assertEqual(d.classify(b'{}',0)['outcome'],'CLI_VALIDATION_SUCCESS_NO_UPLOAD')
        with self.assertRaises(ValueError):d.classify(b'x'*(d.MAX_BYTES+1),1)
    def test_private_file_bounds(self):
        with tempfile.TemporaryDirectory() as t:
            path=Path(t)/'result';path.write_bytes(b'{}');path.chmod(0o600)
            self.assertEqual(d.read_private(path),b'{}')
            path.chmod(0o644)
            with self.assertRaises(ValueError):d.read_private(path)
            path.chmod(0o600);link=Path(t)/'link';link.symlink_to(path)
            with self.assertRaises(OSError):d.read_private(link)
            path.write_bytes(b'x'*(d.MAX_BYTES+1))
            with self.assertRaises(ValueError):d.read_private(path)

if __name__=='__main__':unittest.main()
