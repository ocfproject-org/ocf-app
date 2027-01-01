import importlib.util
import hashlib
import json
from pathlib import Path
from types import SimpleNamespace
import unittest
import tempfile
import plistlib
from unittest.mock import patch
P=Path(__file__).resolve().parents[1];spec=importlib.util.spec_from_file_location('ci',P/'autonomous-qa-ci.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
spec2=importlib.util.spec_from_file_location('native',P/'autonomous-qa-native-receipt.py');native=importlib.util.module_from_spec(spec2);spec2.loader.exec_module(native)
S='a'*40;D='a'*64
class AttestedReceiptTest(unittest.TestCase):
    def setUp(self):
        self.run={'id':11,'head_sha':S};self.job={'id':12,'name':'device-package','head_sha':S,'run_id':11,'status':'completed','conclusion':'success','labels':['macos-26-intel'],'runner_name':'GitHub Actions','steps':[{'number':i+1,'name':n,'status':'completed','conclusion':'success'} for i,n in enumerate(['Verify selected host, exact Xcode and public internal export options','Build exact production identity unsigned device package and verify native resources','Run actions/attest@1e69f48acb82d1966a394da916b4c1698aa569d6','Run actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02'])]}
        self.receipt={'schema':2,'kind':'unsigned_ios_device_terminal','source':S,'tag':'v0.1.0-alpha.290','build':290,'workflow_sha':S,'run_id':11,'job':'device-package','runner_label':'macos-26-intel','host_arch':'x86_64','xcode_build':'17F42','sdk':'26.5','bundle':'org.ocfproject.ocf','device_arch':'arm64','ordinary_abi_count':59,'locales':['en','es','pt-BR','fr','zh-Hans'],'checks':m.NATIVE_TERMINAL_CHECKS,'hashes':{k:D for k in m.NATIVE_HASH_KEYS},'unsigned':True}
        self.c={'source':S,'tag':'v0.1.0-alpha.290','build':290,'runner_label':'macos-26-intel','release_receipt_sha256':D,'runner_attested_receipt':self.receipt,'runner_receipt_sha256':m.digest(self.receipt)}
    def contract(self,source):self.assertEqual(source,S);return ['en','es','pt-BR','fr','zh-Hans'],59
    def verifier(self,args,**kw):
        for flag,want in (('--source-ref','refs/heads/main'),('--source-digest',S),('--signer-digest',S),('--signer-workflow',m.REPO+'/'+m.RUNNER_WORKFLOW)):
            self.assertEqual(args[args.index(flag)+1],want)
        self.assertIn('--deny-self-hosted-runners',args);return SimpleNamespace(returncode=0,stdout=b'[{"verified":true}]')
    def test_valid_actual_attested_terminal_shape(self):m.verify_attested_runner(self.c,self.job,self.run,self.contract,self.verifier)
    def test_wrong_source_locale_abi_notes_iOS_unsigned_rejected(self):
        for changed in ({'schema':1},{'source':'b'*40},{'locales':['en','es','pt-BR','fr']},{'ordinary_abi_count':58},{'hashes':self.receipt['hashes']|{'notes':'b'*64}},{'unsigned':False},{'device_arch':'x86_64'},{'workflow_sha':'b'*40}):
            proof=self.receipt|changed;c=self.c|{'runner_attested_receipt':proof,'runner_receipt_sha256':m.digest(proof)}
            with self.assertRaises(ValueError):m.verify_attested_runner(c,self.job,self.run,self.contract,self.verifier)
    def test_missing_attestation_or_reordered_step_rejected(self):
        with self.assertRaises(ValueError):m.verify_attested_runner(self.c,self.job,self.run,self.contract,lambda *_a,**_k:SimpleNamespace(returncode=1,stdout=b''))
        with self.assertRaises(ValueError):m.verify_attested_runner(self.c,self.job|{'steps':self.job['steps'][:2]},self.run,self.contract,self.verifier)
        with self.assertRaises(ValueError):m.verify_attested_runner(self.c|{'runner_receipt_sha256':'b'*64},self.job,self.run,self.contract,self.verifier)
    def test_generator_binds_actual_resource_hashes_and_native_checks(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);app=root/'Runner.app';assets=app/'Frameworks/App.framework/flutter_assets';assets.mkdir(parents=True);(app/'Frameworks/Flutter.framework').mkdir();(root/'ios/Runner').mkdir(parents=True);(root/'packaging').mkdir();(root/'packaging/regular-locale-payload.py').write_text('# synthetic')
            info={'CFBundleIdentifier':'org.ocfproject.ocf','CFBundleShortVersionString':'0.1.0','CFBundleVersion':'290','DTXcodeBuild':'17F42','CFBundleSupportedPlatforms':['iPhoneOS'],'DTSDKName':'iphoneos26.5','CFBundleDisplayName':'OCF','CFBundleName':'OCF','CFBundleExecutable':'Runner'};(app/'Info.plist').write_bytes(plistlib.dumps(info));privacy=plistlib.dumps({'NSPrivacyTracking':False});(app/'PrivacyInfo.xcprivacy').write_bytes(privacy);(root/'ios/Runner/PrivacyInfo.xcprivacy').write_bytes(privacy)
            for binary in (app/'Runner',app/'Frameworks/App.framework/App',app/'Frameworks/Flutter.framework/Flutter'):binary.write_bytes(binary.name.encode())
            (assets/'CHANGELOG.md').write_text('exact notes');notes=root/'notes';notes.write_text('exact notes');(assets/'assets/locale-package').mkdir(parents=True);(assets/'assets/locale-package/receipt.json').write_text('actual locale receipt');nm=root/'symbols';nm.write_text('synthetic symbols')
            locales=['en','es','pt-BR','fr','zh-Hans'];permission=SimpleNamespace(verify=lambda *_a:None,source_locales=lambda *_a:locales,read_strings=lambda p:{'NSMicrophoneUsageDescription':p.parent.name});abi=SimpleNamespace(verify=lambda *_a:59)
            env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/apple-autonomous-unsigned-rehearsal.yml@refs/heads/main','GITHUB_JOB':'device-package','GITHUB_SHA':S,'GITHUB_RUN_ID':'11'}
            def mockcmd(args,**kwargs):
                if args==['uname','-m']:return 'x86_64\n'
                if args==['xcodebuild','-version']:return 'Xcode 26.5\nBuild version 17F42\n'
                if '--show-sdk-version' in args:return '26.5\n'
                if 'lipo' in args:return 'arm64\n'
                if 'vtool' in args:return ' platform IOS\n'
                raise AssertionError(args)
            with patch.object(native,'load',side_effect=lambda name:permission if name=='verify-native-localized-permissions' else abi),patch.object(native.subprocess,'check_output',side_effect=mockcmd),patch.object(native.subprocess,'run',return_value=SimpleNamespace(returncode=0)):
                receipt=native.native_receipt(root,app,notes,nm,S,290,'macos-26-intel',env);self.assertEqual(receipt['locales'],locales);self.assertEqual(receipt['ordinary_abi_count'],59);self.assertEqual(receipt['hashes']['runner_binary'],hashlib.sha256(b'Runner').hexdigest());self.assertEqual(receipt['hashes']['notes'],hashlib.sha256(b'exact notes').hexdigest());self.assertEqual(receipt['checks'],native.CHECKS);self.assertEqual(receipt['hashes']['runtime_exports'],hashlib.sha256(b'synthetic symbols').hexdigest())
                public=env|{'OCF_APPLE_VERSION':'1.0','OCF_APPLE_PUBLIC_STORE_VERSION':'1.0','OCF_APPROVED_WORKFLOW_SHA':S,'OCF_REVIEWED_SHA':S,'OCF_APPLE_BUILD_NUMBER':'290'}
                with self.assertRaises(ValueError):native.native_receipt(root,app,notes,nm,S,290,'macos-26-intel',public,'1.0')
                info['CFBundleShortVersionString']='1.0';(app/'Info.plist').write_bytes(plistlib.dumps(info))
                candidate=native.native_receipt(root,app,notes,nm,S,290,'macos-26-intel',public,'1.0')
                self.assertEqual((candidate['schema'],candidate['kind'],candidate['native_marketing_version']),(3,'unsigned_ios_public_store_device_terminal','1.0'))
                with self.assertRaises(ValueError):native.native_receipt(root,app,notes,nm,S,290,'macos-26-intel',env)
                with self.assertRaises(ValueError):native.native_receipt(root,app,notes,nm,S,290,'macos-26-intel',public|{'OCF_REVIEWED_SHA':'b'*40},'1.0')
                info['CFBundleShortVersionString']='0.1.0';(app/'Info.plist').write_bytes(plistlib.dumps(info))

                (app/'embedded.mobileprovision').write_bytes(b'bad')
                with self.assertRaises(ValueError):native.native_receipt(root,app,notes,nm,S,290,'macos-26-intel',env)
if __name__=='__main__':unittest.main()
