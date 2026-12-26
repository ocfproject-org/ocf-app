import importlib.util
import hashlib
import json
from pathlib import Path
from types import SimpleNamespace
import unittest
P=Path(__file__).resolve().parents[1];spec=importlib.util.spec_from_file_location('ci',P/'autonomous-qa-ci.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
S='a'*40;D='a'*64
class AttestedReceiptTest(unittest.TestCase):
    def setUp(self):
        self.run={'id':11,'head_sha':S};self.job={'id':12,'name':'device-package','head_sha':S,'run_id':11,'status':'completed','conclusion':'success','labels':['macos-26-intel'],'runner_name':'GitHub Actions','steps':[{'number':i+1,'name':n,'status':'completed','conclusion':'success'} for i,n in enumerate(['Verify selected host, exact Xcode and public internal export options','Build exact production identity unsigned device package and verify native resources','Run actions/attest@1e69f48acb82d1966a394da916b4c1698aa569d6','Run actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02'])]}
        self.receipt={'schema':1,'kind':'unsigned_ios_device_terminal','source':S,'tag':'v0.1.0-alpha.290','build':290,'workflow_sha':S,'run_id':11,'job':'device-package','runner_label':'macos-26-intel','host_arch':'x86_64','xcode_build':'17F42','sdk':'26.5','bundle':'org.ocfproject.ocf','device_arch':'arm64','ordinary_abi_count':59,'locales':['en','es','pt-BR','fr','zh-Hans'],'checks':m.NATIVE_TERMINAL_CHECKS,'hashes':{k:D for k in m.NATIVE_HASH_KEYS},'unsigned':True}
        self.c={'source':S,'tag':'v0.1.0-alpha.290','build':290,'runner_label':'macos-26-intel','release_receipt_sha256':D,'runner_attested_receipt':self.receipt,'runner_receipt_sha256':m.digest(self.receipt)}
    def contract(self,source):self.assertEqual(source,S);return ['en','es','pt-BR','fr','zh-Hans'],59
    def verifier(self,args,**kw):
        for flag,want in (('--source-ref','refs/heads/main'),('--source-digest',S),('--signer-digest',S),('--signer-workflow',m.REPO+'/'+m.RUNNER_WORKFLOW)):
            self.assertEqual(args[args.index(flag)+1],want)
        self.assertIn('--deny-self-hosted-runners',args);return SimpleNamespace(returncode=0,stdout=b'[{"verified":true}]')
    def test_valid_actual_attested_terminal_shape(self):m.verify_attested_runner(self.c,self.job,self.run,self.contract,self.verifier)
    def test_wrong_source_locale_abi_notes_iOS_unsigned_rejected(self):
        for changed in ({'source':'b'*40},{'locales':['en','es','pt-BR','fr']},{'ordinary_abi_count':58},{'hashes':self.receipt['hashes']|{'notes':'b'*64}},{'unsigned':False},{'device_arch':'x86_64'},{'workflow_sha':'b'*40}):
            proof=self.receipt|changed;c=self.c|{'runner_attested_receipt':proof,'runner_receipt_sha256':m.digest(proof)}
            with self.assertRaises(ValueError):m.verify_attested_runner(c,self.job,self.run,self.contract,self.verifier)
    def test_missing_attestation_or_reordered_step_rejected(self):
        with self.assertRaises(ValueError):m.verify_attested_runner(self.c,self.job,self.run,self.contract,lambda *_a,**_k:SimpleNamespace(returncode=1,stdout=b''))
        with self.assertRaises(ValueError):m.verify_attested_runner(self.c,self.job|{'steps':self.job['steps'][:2]},self.run,self.contract,self.verifier)
        with self.assertRaises(ValueError):m.verify_attested_runner(self.c|{'runner_receipt_sha256':'b'*64},self.job,self.run,self.contract,self.verifier)
if __name__=='__main__':unittest.main()
