import importlib.util
from pathlib import Path
import tempfile
import json
import io
import zipfile
import unittest
import hashlib
import base64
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
        # The real one-time request may be explicitly admitted in protected
        # source while the independent dispatch flag remains unset. The
        # default-unadmitted path must still fail, using a synthetic fixture.
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'r.json';p.write_text(json.dumps(self.cfg|{'admitted':False}));
            with self.assertRaises(ValueError):m.request(p)
            p.write_text(json.dumps(self.cfg));self.assertEqual(m.request(p)[0],self.cfg)
        actual=json.loads((P/'password-transfer-request.json').read_text())
        if actual['admitted'] is True:self.assertEqual(m.request()[0],actual)
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':m.REPO+'/.github/workflows/apple-password-transfer-once.yml@refs/heads/main','OCF_TRANSFER_REQUEST':'a'*32,'OCF_TRANSFER_WORKFLOW_SHA':'a'*40,'GITHUB_SHA':'a'*40,'GITHUB_RUN_ID':'1','OCF_PASSWORD_TRANSFER_ENABLED':'true'}
        self.assertEqual(m.context(env,self.cfg),self.binding)
        for patch in ({'GITHUB_RUN_ATTEMPT':'2'},{'OCF_TRANSFER_REQUEST':'b'*32},{'GITHUB_REF':'refs/heads/other'}):
            with self.assertRaises(ValueError):m.context(env|patch,self.cfg)
    def test_exact_unique_run_no_duplicate(self):
        from types import SimpleNamespace
        def fake(ids):return lambda *_a,**_k:SimpleNamespace(returncode=0,stdout=json.dumps({'total_count':len(ids),'workflow_runs':[{'id':n,'run_attempt':1} for n in ids]}).encode())
        m.unique_run(self.binding,fake([1]))
        for ids in ([],[2],[1,2]):
            with self.assertRaises(ValueError):m.unique_run(self.binding,fake(ids))
    def test_zip_exact_single_ciphertext_digest(self):
        opaque=m.crypto.transfer_payload(b'DUMMY',self.dest,self.outer,self.binding,self.s);buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:z.writestr(local.ENTRY,opaque)
        raw=buf.getvalue();self.assertEqual(local.extract_outer(raw,'sha256:'+m.crypto.digest(raw)),opaque)
        with self.assertRaises(ValueError):local.extract_outer(raw,'sha256:'+'a'*64)
        buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:z.writestr('../bad',opaque)
        raw=buf.getvalue()
        with self.assertRaises(ValueError):local.extract_outer(raw,'sha256:'+m.crypto.digest(raw))
    def test_local_put_ciphertext_only_mock_and_cleanup(self):
        dummy=b'SYNTHETIC-DUMMY-ONLY';opaque=m.crypto.transfer_payload(dummy,self.dest,self.outer,self.binding,self.s);buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:z.writestr(local.ENTRY,opaque)
        archive_bytes=buf.getvalue();calls=[];done={'put':False,'delete':False};base=local.BASE
        def read(path,method='GET',body=None,raw=False):
            calls.append((path,method));dest=f'{base}/environments/{m.DEST}'
            if path.startswith(base+'/contents/'):return {'encoding':'base64','content':base64.b64encode(json.dumps(self.cfg).encode()).decode()}
            if path==dest:return {'id':m.ENV_ID,'name':m.DEST,'can_admins_bypass':False,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[]}
            if path==dest+'/deployment-branch-policies':return {'branch_policies':[{'name':'main','type':'branch'}]}
            if path==dest+'/secrets':
                names=local.NAMES|({m.SECRET} if done['put'] else set());return {'total_count':len(names),'secrets':[{'name':n} for n in names]}
            if path==dest+'/secrets/public-key':return {'key_id':self.cfg['destination_key_id'],'key':self.cfg['destination_public_key']}
            if path==base+'/actions/runs/1':return {'id':1,'head_sha':'a'*40,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'status':'completed','conclusion':'success','path':'.github/workflows/apple-password-transfer-once.yml'}
            if path==base+'/environments/apple-testflight':return {'id':32158349917,'can_admins_bypass':False,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'required_reviewers','reviewers':[{'reviewer':{'login':'meramsey'}}]}]}
            if path==base+'/environments/apple-testflight/deployment-branch-policies':return {'branch_policies':[{'name':'main'}]}
            if path==base+'/actions/runs/1/approvals':return [{'state':'approved','user':{'login':'meramsey'},'environments':[{'name':'apple-testflight'}]}]
            if path==base+'/actions/runs/1/artifacts':return {'total_count':1,'artifacts':[{'id':5,'name':local.ARTIFACT,'expired':False,'size_in_bytes':len(archive_bytes),'digest':'sha256:'+m.crypto.digest(archive_bytes)}]}
            if path==base+'/actions/artifacts/5/zip':return archive_bytes
            if path==dest+'/secrets/'+m.SECRET and method=='PUT':
                self.assertEqual(set(body),{'encrypted_value','key_id'});self.assertNotIn(dummy,m.crypto.canonical(body));self.assertEqual(self.s.open(m.crypto.decode(body['encrypted_value']),self.dest,self.dsk),dummy);done['put']=True;return None
            if path==base+'/actions/artifacts/5' and method=='DELETE':self.assertTrue(done['put']);done['delete']=True;return None
            raise AssertionError(path)
        with tempfile.TemporaryDirectory() as d:
            p=Path(d);key=p/'key';key.write_bytes(self.osk);key.chmod(0o600);request=p/'request';request.write_text(json.dumps(self.cfg));local.transfer(1,'a'*40,request,key,read)
            self.assertFalse(key.exists());self.assertTrue(done['put'] and done['delete']);self.assertTrue((p/'consumed.json').is_file())
            with self.assertRaises(ValueError):local.transfer(1,'a'*40,request,key,read)
        self.assertEqual(sum(method=='PUT' for _,method in calls),1);self.assertEqual(sum(method=='DELETE' for _,method in calls),1)
if __name__=='__main__':unittest.main()
