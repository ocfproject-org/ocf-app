# SPDX-License-Identifier: Apache-2.0
"""Exact private TV proof control cannot suppress a product release."""
import hashlib, importlib, json, pathlib, subprocess, sys, unittest
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
M=importlib.import_module('sync-repository-changelog')
class TVProofOnly(unittest.TestCase):
    def fixture(self, extra=(), upload=False, workflow_upload=False):
        before,after='a'*40,'b'*40;key=M.TVOS_PROOF_FRAGMENT;note=b'Proof only.\n'
        old={'schema':1,'fragments':{}};new={'schema':1,'fragments':{key:{'text':'Proof only.','source_sha256':hashlib.sha256(note).hexdigest(),'locales':{x:'same meaning' for x in ('es','pt-BR','fr','zh-Hans')}}}}
        policy={'proof_only':True,'upload_admitted':upload,'signed_proof':None,'final_privacy_review_sha256':None}
        workflow=b"OCF_TVOS_MODE: proof\nAPPLE_TVOS_STORE_UPLOAD_ENABLED != 'true'\n"+(b'secrets.APPLE_UPLOAD_P8' if workflow_upload else b'')
        def git(*args):
            if args[0]=='diff':return ('\n'.join(sorted(M.TVOS_PROOF_CONTROL_PATHS|set(extra)))+'\n').encode()
            ref,p=args[1].split(':',1)
            if p=='release-notes/localized-fragments.json':return json.dumps(old if ref==before else new).encode()
            if p=='release-notes/fragments/'+key:return note
            if p=='packaging/apple/tvos-release-draft/policy.json':return json.dumps(policy).encode()
            if p=='.github/workflows/apple-tvos-store-autonomous.yml':return workflow
            return b'exact source-only control'
        return git,before,after
    def test_private_proof_only(self):
        self.assertTrue(M.is_no_release(*self.fixture(M.TVOS_PROOF_ROUTE_PATHS)))
        for path in ('tvos/product/OCFTVProduct.swift','lib/main.dart','native/engine.cpp','packaging/guided_android_release_policy.py','android/app/build.gradle.kts'):
            self.assertFalse(M.is_no_release(*self.fixture([path])))
        self.assertFalse(M.is_no_release(*self.fixture(upload=True)))
        self.assertFalse(M.is_no_release(*self.fixture(workflow_upload=True)))
    def test_current_activation_is_narrow(self):
        root=pathlib.Path(__file__).resolve().parents[2]
        policy=json.loads((root/'packaging/apple/tvos-release-draft/policy.json').read_text())
        if policy.get('proof_only') is not False:self.skipTest('no active upload candidate')
        before=policy['signed_proof']['workflow'];after='b'*40
        def reader(*args):
            if args[0]=='diff':return ('\n'.join(sorted(M.TVOS_UPLOAD_CONTROL_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            if ref==before:return subprocess.check_output(['git','-C',str(root),'show',ref+':'+path])
            return (root/path).read_bytes()
        self.assertTrue(M.is_exact_tvos_store_upload_control(reader,before,after))
        def changed(*args):
            return reader(*args)+b'lib/main.dart\n' if args[0]=='diff' else reader(*args)
        self.assertFalse(M.is_exact_tvos_store_upload_control(changed,before,after))
    def test_exact_363_recovery_is_control_only(self):
        root=pathlib.Path(__file__).resolve().parents[2]
        policy=json.loads((root/'packaging/apple/tvos-release-draft/policy.json').read_text())
        if policy.get('candidate',{}).get('build')!='363' or policy.get('proof_only') is not True:self.skipTest('not the recovery proof')
        before='eb3c50cc9e5c284341ef598cbef571b2276cb268';after='b'*40
        def reader(*args):
            if args[0]=='diff':return ('\n'.join(sorted(M.TVOS_363_RECOVERY_CONTROL_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            if ref==before:return subprocess.check_output(['git','-C',str(root),'show',ref+':'+path])
            return (root/path).read_bytes()
        self.assertTrue(M.is_exact_tvos_363_private_recovery(reader,before,after))
        def changed(*args):
            return reader(*args)+b'lib/main.dart\n' if args[0]=='diff' else reader(*args)
        self.assertFalse(M.is_exact_tvos_363_private_recovery(changed,before,after))
if __name__=='__main__':unittest.main()
