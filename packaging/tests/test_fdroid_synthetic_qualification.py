# SPDX-License-Identifier: Apache-2.0
"""Strict portable tests; no actual signer, app build or device."""
import hashlib,importlib,json,os
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging/fdroid'))
Q=importlib.import_module('compare-synthetic-qualification')
G=Q.gate
SOURCE='a'*40
VERSION='0.1.0-alpha.355'
CODE=355

class SyntheticQualification(unittest.TestCase):
    def fixture(self,d):
        left=d/'a';right=d/'b';left.mkdir();right.mkdir()
        frozen=d/'frozen.md';frozen.write_bytes(b'frozen fixture')
        tool=d/'reviewed.pyz';tool.write_bytes(b'tool fixture');tool.chmod(0o700)
        receipt=d/'fdroid-synthetic-equivalence-receipt.json'
        a=SimpleNamespace(source=SOURCE,version=VERSION,build=CODE,builder_a=left,builder_b=right,
                          frozen_notes=frozen,frozen_notes_sha256=G.digest_file(frozen),reviewed_tool=tool,
                          android_sdk=d/'sdk',receipt=receipt)
        expected={'source':SOURCE,'admitted':False,'publication_authorized':False,'scope':'fixture'}
        for work in (left,right):
            (work/'renderer').mkdir();(work/'renderer/SHA256SUMS.txt').write_bytes(b'exact renderer')
            name=f'ocf_{VERSION}_fdroid_android_armv7-arm64-x64_unsigned.apk'
            apk=work/name;apk.write_bytes(b'exact unsigned bytes')
            inspected={**expected,'apk_sha256':G.digest_file(apk),'static_verified':True,'developer_signature_verified':False}
            (work/'qualification-source-receipt.json').write_text(json.dumps(expected))
            (work/'unsigned-candidate-receipt.json').write_text(json.dumps(inspected))
            (work/'SHA256SUMS.txt').write_text(inspected['apk_sha256']+'  '+name+'\n')
        return a,expected

    def test_two_actual_inputs_are_reinspected_and_receipts_bound(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);a,expected=self.fixture(d)
            def inspect(apk,*args):
                return {**expected,'apk_sha256':G.digest_file(apk),'static_verified':True,'developer_signature_verified':False}
            with patch.object(G,'inspect',side_effect=inspect),patch.object(G,'expected_receipt',return_value=expected):
                b=Q.builder_input(a.builder_a,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk)
                self.assertEqual(b['inspection']['apk_sha256'],G.digest_file(b['apk']))
                (a.builder_a/'unsigned-candidate-receipt.json').write_text('{}')
                with self.assertRaisesRegex(ValueError,'receipts differ'):Q.builder_input(a.builder_a,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk)

    def test_synthetic_signer_comparison_second_input_and_cleanup_mocked(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);a,expected=self.fixture(d)
            cert_bytes=b'fresh synthetic cert';cert=hashlib.sha256(cert_bytes).hexdigest()
            signer=d/'sdk/apksigner';env={'PATH':'fixed'};events=[]
            def inspect(apk,*args):
                return {**expected,'apk_sha256':G.digest_file(apk),'static_verified':True,'developer_signature_verified':False}
            def run(args,selected,timeout=180):
                self.assertEqual(selected,env)
                args=list(map(str,args));events.append(args)
                if '--version' in args:return b'apksigcopier, version 1.1.1\n'
                if '-genkeypair' in args:
                    Path(args[args.index('-keystore')+1]).write_bytes(b'disposable key fixture')
                if '-exportcert' in args:return cert_bytes
                if 'sign' in args:
                    self.assertIn('--alignment-preserved',args)
                    self.assertTrue(str(a.builder_a) in args[-1])
                    Path(args[args.index('--out')+1]).write_bytes(b'signed fixture')
                if 'verify' in args:
                    return (f'Signer #1 certificate SHA-256 digest: {cert}\nVerified using v2 scheme (APK Signature Scheme v2): true\nVerified using v3 scheme (APK Signature Scheme v3): true\n').encode()
                if 'compare' in args:
                    self.assertIn('--unsigned',args)
                    self.assertTrue(str(a.builder_b) in args[-1])
                    self.assertFalse(any(d.rglob('qa.p12')))
                return b''
            with patch.dict(os.environ,{'GITHUB_ACTIONS':'true','RUNNER_TEMP':str(d)},clear=True),patch.object(G,'clean_source'),patch.object(G,'policy',return_value=(b'',{'apksigcopier_tool':None,'draft_developer_signer_sha256':'f'*64})),patch.object(G,'inspect',side_effect=inspect),patch.object(G,'expected_receipt',return_value=expected),patch.object(G,'signer_environment',return_value=(signer,env)),patch.object(G,'verify_payload'),patch.object(Q,'TOOL_SHA256',G.digest_file(a.reviewed_tool)),patch.object(Q,'run',side_effect=run),patch.object(Q.os,'access',return_value=True),patch.object(Path,'is_file',autospec=True,side_effect=lambda p:True if p==Path('/usr/bin/keytool') else p.exists() and not p.is_dir()):
                r=Q.qualify(a)
                self.assertTrue(r['synthetic_signature_equivalence_verified']);self.assertTrue(r['unsigned_apk_bytes_equal'])
                for k in ('developer_signature_verified','independent_build_verified','publication_authorized','admitted','installed_runtime_verified','metadata_submission_verified'):
                    self.assertFalse(r[k])
                self.assertEqual(r['status'],'synthetic-equality-only')
                self.assertFalse(any(d.rglob('qa.p12')));self.assertFalse(any(d.rglob('qa-reference.apk')))
                self.assertEqual(json.loads(a.receipt.read_bytes()),r)

    def test_synthetic_wrong_signer_or_failed_comparator_removes_scratch(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);a,expected=self.fixture(d)
            cert_bytes=b'fixture cert';cert=hashlib.sha256(cert_bytes).hexdigest()
            signer=d/'sdk/apksigner';env={'PATH':'fixed'}
            def inspect(apk,*args):
                return {**expected,'apk_sha256':G.digest_file(apk),'static_verified':True,'developer_signature_verified':False}
            with patch.object(G,'inspect',side_effect=inspect),patch.object(G,'expected_receipt',return_value=expected):
                left=Q.builder_input(a.builder_a,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk)
                right=Q.builder_input(a.builder_b,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk)
            def tool(args,selected,timeout=180):
                args=list(map(str,args))
                if '--version' in args:return b'1.1.1'
                if '-genkeypair' in args:Path(args[args.index('-keystore')+1]).write_bytes(b'key')
                if '-exportcert' in args:return cert_bytes
                if 'sign' in args:Path(args[args.index('--out')+1]).write_bytes(b'signed')
                if 'verify' in args:return (f'Signer #1 certificate SHA-256 digest: {cert}\nVerified using v2 scheme (APK Signature Scheme v2): true\nVerified using v3 scheme (APK Signature Scheme v3): true\n').encode()
                if 'compare' in args:raise ValueError('synthetic mismatch')
                return b''
            with patch.object(G,'signer_environment',return_value=(signer,env)),patch.object(G,'verify_payload'),patch.object(Q,'TOOL_SHA256',G.digest_file(a.reviewed_tool)),patch.object(Q,'run',side_effect=tool) as run,patch.object(Q.os,'access',return_value=True),patch.object(Path,'is_file',autospec=True,side_effect=lambda p:True if p==Path('/usr/bin/keytool') else p.exists() and not p.is_dir()):
                r={'synthetic_signature_equivalence_verified':False}
                with self.assertRaisesRegex(ValueError,'may not be developer'):Q.synthetic_signed_compare(left,right,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk,a.reviewed_tool,d,{'draft_developer_signer_sha256':cert},r)
                self.assertFalse(any('sign' in call.args[0] for call in run.call_args_list))
                self.assertFalse(any(d.rglob('qa.p12')))
                run.reset_mock()
                with self.assertRaisesRegex(ValueError,'synthetic mismatch'):Q.synthetic_signed_compare(left,right,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk,a.reviewed_tool,d,{'draft_developer_signer_sha256':'f'*64},r)
                self.assertFalse(r['synthetic_signature_equivalence_verified'])
                self.assertEqual(r['failure_stage'],'synthetic-signature-comparison')
                self.assertFalse(any(d.rglob('qa-reference.apk')))
                self.assertFalse(any(d.rglob('qa.p12')))

    def test_mismatch_or_wrong_signer_cannot_admit(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);a,expected=self.fixture(d)
            def inspect(apk,*args):
                return {**expected,'apk_sha256':G.digest_file(apk),'static_verified':True,'developer_signature_verified':False}
            with patch.object(G,'inspect',side_effect=inspect),patch.object(G,'expected_receipt',return_value=expected):
                left=Q.builder_input(a.builder_a,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk)
                right=Q.builder_input(a.builder_b,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk)
            with patch.object(Q,'run') as run:
                right['inspection']['apk_sha256']='f'*64
                with self.assertRaisesRegex(ValueError,'bytes must be identical'):Q.synthetic_signed_compare(left,right,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk,a.reviewed_tool,d,{}, {})
                run.assert_not_called()
                right['inspection']['apk_sha256']=left['inspection']['apk_sha256'];right['apk']=left['apk']
                with self.assertRaisesRegex(ValueError,'Separate actual'):Q.synthetic_signed_compare(left,right,SOURCE,VERSION,CODE,b'frozen fixture',a.frozen_notes_sha256,a.android_sdk,a.reviewed_tool,d,{}, {})
                run.assert_not_called()
            with patch.dict(os.environ,{'GITHUB_ACTIONS':'false','RUNNER_TEMP':str(d)},clear=True):
                with self.assertRaisesRegex(ValueError,'hosted-only'):Q.qualify(a)
            with patch.dict(os.environ,{'GITHUB_ACTIONS':'true','RUNNER_TEMP':str(d)},clear=True),patch.object(G,'clean_source'),patch.object(G,'policy',return_value=(b'',{'apksigcopier_tool':{'real':'pin'}})):
                with self.assertRaisesRegex(ValueError,'cannot replace'):Q.qualify(a)
            self.assertFalse(a.receipt.exists())

if __name__=='__main__':unittest.main()
