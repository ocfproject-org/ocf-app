import importlib.util
from pathlib import Path
import tempfile
import json
import io
import zipfile
import unittest
P=Path(__file__).resolve().parents[1]
def load(name):
    spec=importlib.util.spec_from_file_location(name,P/(name+'.py'));obj=importlib.util.module_from_spec(spec);spec.loader.exec_module(obj);return obj
m=load('password-transfer');local=load('password-transfer-local')
class TransferTests(unittest.TestCase):
    def setUp(self):
        self.s=m.crypto.Sodium();self.dest,self.dsk=self.s.pair();self.outer,self.osk=self.s.pair();self.cfg={'schema':1,'admitted':True,'request_id':'a'*32,'destination_key_id':'12345','destination_public_key':m.crypto.b64(self.dest),'local_outer_public_key':m.crypto.b64(self.outer)};self.binding=m.binding(self.cfg,'a'*40,1)
    def test_synthetic_double_seal_exact_git_hub_ciphertext(self):
        dummy=b'SYNTHETIC-DUMMY-NOT-A-CREDENTIAL';opaque=m.crypto.transfer_payload(dummy,self.dest,self.outer,self.binding,self.s)
        self.assertNotIn(dummy,opaque)
        put=m.crypto.unwrap_ciphertext_only(opaque,self.outer,self.osk,self.binding,self.s);self.assertEqual(set(put),{'key_id','encrypted_value'});self.assertEqual(put['key_id'],'12345')
        # Only synthetic test has destination private key: prove GitHub crypto format.
        self.assertEqual(self.s.open(m.crypto.decode(put['encrypted_value']),self.dest,self.dsk),dummy)
    def test_wrong_key_binding_and_tamper_refused(self):
        opaque=m.crypto.transfer_payload(b'DUMMY',self.dest,self.outer,self.binding,self.s)
        for binding in (self.binding|{'destination_key_id':'other'},self.binding|{'run_id':2},self.binding|{'secret_name':'OTHER'}):
            with self.assertRaises(ValueError):m.crypto.unwrap_ciphertext_only(opaque,self.outer,self.osk,binding,self.s)
        with self.assertRaises(ValueError):m.crypto.unwrap_ciphertext_only(opaque,self.dest,self.dsk,self.binding,self.s)
        with self.assertRaises(ValueError):m.crypto.unwrap_ciphertext_only(opaque[:-1]+bytes([opaque[-1]^1]),self.outer,self.osk,self.binding,self.s)
    def test_default_request_held_and_exact_context(self):
        with self.assertRaises(ValueError):m.request()
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'r.json';p.write_text(json.dumps(self.cfg));self.assertEqual(m.request(p)[0],self.cfg)
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':m.REPO+'/.github/workflows/apple-password-transfer-once.yml@refs/heads/main','OCF_TRANSFER_REQUEST':'a'*32,'OCF_TRANSFER_WORKFLOW_SHA':'a'*40,'GITHUB_SHA':'a'*40,'GITHUB_RUN_ID':'1'}
        self.assertEqual(m.context(env,self.cfg),self.binding)
        for patch in ({'GITHUB_RUN_ATTEMPT':'2'},{'OCF_TRANSFER_REQUEST':'b'*32},{'GITHUB_REF':'refs/heads/other'}):
            with self.assertRaises(ValueError):m.context(env|patch,self.cfg)
    def test_zip_exact_single_ciphertext_digest(self):
        opaque=m.crypto.transfer_payload(b'DUMMY',self.dest,self.outer,self.binding,self.s);buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:z.writestr(local.ENTRY,opaque)
        raw=buf.getvalue();self.assertEqual(local.extract_outer(raw,'sha256:'+m.crypto.digest(raw)),opaque)
        with self.assertRaises(ValueError):local.extract_outer(raw,'sha256:'+'a'*64)
        buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:z.writestr('../bad',opaque)
        raw=buf.getvalue()
        with self.assertRaises(ValueError):local.extract_outer(raw,'sha256:'+m.crypto.digest(raw))
if __name__=='__main__':unittest.main()
