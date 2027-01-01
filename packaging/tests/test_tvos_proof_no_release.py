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
        # Actual historical #606 upload-control transition remains tested
        # after the current policy advances to 363.
        before='cfcaddbbbf91ebaf638917367a260ba891faa230'
        after='eb3c50cc9e5c284341ef598cbef571b2276cb268'
        def reader(*args):
            return subprocess.check_output(['git','-C',str(root),*args])
        self.assertTrue(M.is_exact_tvos_store_upload_control(reader,before,after))
        def changed(*args):
            return reader(*args)+b'lib/main.dart\n' if args[0]=='diff' else reader(*args)
        self.assertFalse(M.is_exact_tvos_store_upload_control(changed,before,after))
    def test_exact_363_recovery_is_control_only(self):
        root=pathlib.Path(__file__).resolve().parents[2]
        before='eb3c50cc9e5c284341ef598cbef571b2276cb268';after='f42d277b4434b9b5dfe5ea69e8100abc51af4c43'
        # Recheck the actual immutable recovery transition rather than treating
        # a later control-only proof note as part of that historical change.
        def reader(*args):
            return subprocess.check_output(['git','-C',str(root),*args])
        self.assertTrue(M.is_exact_tvos_363_private_recovery(reader,before,after))
        def changed(*args):
            return reader(*args)+b'lib/main.dart\n' if args[0]=='diff' else reader(*args)
        self.assertFalse(M.is_exact_tvos_363_private_recovery(changed,before,after))
    def test_363_public_usage_only_narrow_control(self):
        before,after='a'*40,'b'*40;key=M.TVOS_363_PUBLIC_USAGE_FRAGMENT;note=b'Public CLI usage only.\n'
        old={'schema':1,'fragments':{}};new={'schema':1,'fragments':{key:{'text':note.decode().strip(),'source_sha256':hashlib.sha256(note).hexdigest(),'locales':{x:'meaning' for x in ('es','pt-BR','fr','zh-Hans')}}}}
        policy={'candidate':{'build':'363'},'proof_only':True,'upload_admitted':False,'signed_proof':None,'final_privacy_review_sha256':None,'prior_362_no_send_receipt_sha256':'5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6'}
        w=b'OCF_TVOS_MODE: proof\n'+M.TVOS_363_OLD_HELP_BLOCK+b'\n'
        w2=w.replace(M.TVOS_363_OLD_HELP_BLOCK,M.TVOS_363_PUBLIC_HELP_BLOCK)
        def reader(*args):
            if args[0]=='diff':return ('\n'.join(sorted(M.TVOS_363_PUBLIC_USAGE_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            if path=='release-notes/localized-fragments.json':return json.dumps(old if ref==before else new).encode()
            if path=='release-notes/fragments/'+key:return note
            if path=='packaging/apple/tvos-release-draft/policy.json':return json.dumps(policy).encode()
            if path=='.github/workflows/apple-tvos-store-autonomous.yml':return w if ref==before else w2
            raise AssertionError(path)
        self.assertTrue(M.is_exact_tvos_363_public_usage_control(reader,before,after))
        self.assertFalse(M.is_exact_tvos_363_public_usage_control(lambda *args:reader(*args)+b'lib/main.dart\n' if args[0]=='diff' else reader(*args),before,after))
        self.assertFalse(M.is_exact_tvos_363_public_usage_control(lambda *args:reader(*args)+b'signing.sh upload' if args[0]=='show' and args[1]==after+':.github/workflows/apple-tvos-store-autonomous.yml' else reader(*args),before,after))
    def test_actual_363_public_usage_historical_control(self):
        root=pathlib.Path(__file__).resolve().parents[2]
        before='f42d277b4434b9b5dfe5ea69e8100abc51af4c43'
        after='9fe950f38b6678f9e2485a61020bd9cbfc919a3f'
        def reader(*args):
            return subprocess.check_output(['git','-C',str(root),*args])
        self.assertTrue(M.is_exact_tvos_363_public_usage_control(reader,before,after))
        self.assertFalse(M.is_exact_tvos_363_public_usage_control(lambda *args:reader(*args)+b'lib/main.dart\n' if args[0]=='diff' else reader(*args),before,after))
    def test_current_363_upload_activation_is_control_only(self):
        root=pathlib.Path(__file__).resolve().parents[2]
        # Actual initial 363 activation remains immutable historical evidence
        # after the narrow read-only preflight authentication correction.
        before='9fe950f38b6678f9e2485a61020bd9cbfc919a3f';after='232153ef03ce6bfbfb414f54a2ffce9c17477291'
        def reader(*args):
            return subprocess.check_output(['git','-C',str(root),*args])
        self.assertTrue(M.is_exact_tvos_363_store_upload_control(reader,before,after))
        for path in ('lib/main.dart','native/engine.cpp','tvos/product/OCFTVProduct.swift','android/app/build.gradle.kts'):
            def changed(*args):return reader(*args)+path.encode()+b'\n' if args[0]=='diff' else reader(*args)
            self.assertFalse(M.is_exact_tvos_363_store_upload_control(changed,before,after))

    def test_current_363_preflight_auth_is_control_only(self):
        root=pathlib.Path(__file__).resolve().parents[2]
        before='232153ef03ce6bfbfb414f54a2ffce9c17477291';after='18e9dd627c30f0e6c0e131b0e1b85336c3da83d0'
        def reader(*args):
            return subprocess.check_output(['git','-C',str(root),*args])
        self.assertTrue(M.is_exact_tvos_363_preflight_auth_control(reader,before,after))
        for path in ('lib/main.dart','native/engine.cpp','tvos/product/OCFTVProduct.swift','android/app/build.gradle.kts'):
            def changed(*args):return reader(*args)+path.encode()+b'\n' if args[0]=='diff' else reader(*args)
            self.assertFalse(M.is_exact_tvos_363_preflight_auth_control(changed,before,after))
        workflow='.github/workflows/apple-tvos-store-autonomous.yml'
        def broaden(*args):
            raw=reader(*args)
            if args==('show',after+':'+workflow):return raw.replace(b'actions: read',b'actions: write',1)
            return raw
        self.assertFalse(M.is_exact_tvos_363_preflight_auth_control(broaden,before,after))
class Recovery364(unittest.TestCase):
    def test_exact_new_recovery_and_reject_product_or_upload(self):
        root=pathlib.Path(__file__).resolve().parents[2];old='18e9dd627c30f0e6c0e131b0e1b85336c3da83d0';new='a'*40
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(M.TVOS_364_RECOVERY_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            return subprocess.check_output(['git','-C',str(root),'show',('6b1faae958c0d7b6725c15bc6548ddc724068493:'+path) if ref==new else args[1]])
        self.assertTrue(M.is_exact_tvos_364_private_recovery(read,old,new))
        self.assertFalse(M.is_exact_tvos_364_private_recovery(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        def unsafe(*a):
            if a[0]=='show' and a[1]==new+':packaging/apple/tvos-release-draft/policy.json':
                p=json.loads(read(*a));p['upload_admitted']=True;return json.dumps(p).encode()
            return read(*a)
        self.assertFalse(M.is_exact_tvos_364_private_recovery(unsafe,old,new))

if __name__=='__main__':unittest.main()
