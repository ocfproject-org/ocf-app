"""Synthetic keys only, no hosted credential access or network."""
import importlib.util
import json
import base64
import datetime as dt
import io
import zipfile
from unittest import mock
from pathlib import Path
import tempfile
import unittest

P=Path(__file__).resolve().parents[1]
def load(name):
    spec=importlib.util.spec_from_file_location(name,P/(name+'.py'))
    mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod
m=load('mac-upload-key-transfer')
l=load('mac-upload-key-transfer-local')
SHA='a'*40
RUN=123
REQ='b'*32
ENV={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':m.REPO+'/'+m.WORKFLOW+'@refs/heads/main','OCF_MAC_KEY_TRANSFER_REQUEST':REQ,'OCF_MAC_KEY_TRANSFER_ENABLED':'true','OCF_MAC_KEY_TRANSFER_WORKFLOW_SHA':SHA,'GITHUB_SHA':SHA,'GITHUB_RUN_ID':str(RUN)}
VALUES={'APPLE_UPLOAD_KEY_ID':'AAAAAAAAAA','APPLE_UPLOAD_ISSUER_ID':'11111111-1111-1111-1111-111111111111','APPLE_UPLOAD_P8':'-----BEGIN PRIVATE KEY-----\nSYNTHETIC\n-----END PRIVATE KEY-----'}

def response(route):
    if route.startswith('actions/workflows/'):
        return {'total_count':1,'workflow_runs':[{'id':RUN,'head_sha':SHA,'head_branch':'main','run_attempt':1}]}
    for name,id,branch in ((m.SOURCE,m.SOURCE_ID,m.SOURCE_BRANCH_ID),(m.DEST,m.DEST_ID,m.DEST_BRANCH_ID)):
        prefix='environments/'+name
        if route==prefix:return {'id':id,'name':name,'can_admins_bypass':False,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'branch_policy'}]}
        if route==prefix+'/deployment-branch-policies':return {'total_count':1,'branch_policies':[{'id':branch,'name':'main','type':'branch'}]}
    raise AssertionError(route)

class Transfer(unittest.TestCase):
    def cfg(self,dest,outer):
        now=dt.datetime.now(dt.timezone.utc).replace(microsecond=0)
        return {'schema':1,'admitted':True,'request_id':REQ,'destination_key_id':'123','destination_public_key':m.crypto.b64(dest),'local_outer_public_key':m.crypto.b64(outer),'issued_at_utc':now.strftime('%Y-%m-%dT%H:%M:%SZ'),'expires_at_utc':(now+dt.timedelta(hours=4)).strftime('%Y-%m-%dT%H:%M:%SZ')}
    def test_held_fixture_and_actual_public_request(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'held.json';p.write_text(json.dumps(m.HELD))
            with self.assertRaises(ValueError):m.request(p)
        cfg=json.loads(m.REQUEST.read_text())
        if cfg['admitted']:
            self.assertEqual(set(cfg),set(m.HELD))
            issued=dt.datetime.strptime(cfg['issued_at_utc'],'%Y-%m-%dT%H:%M:%SZ').replace(tzinfo=dt.timezone.utc)
            m.window(cfg,issued+dt.timedelta(seconds=1))
            self.assertNotEqual(m.crypto.decode(cfg['destination_public_key'],32),m.crypto.decode(cfg['local_outer_public_key'],32))
        else:self.assertEqual(cfg,m.HELD)
    def test_expiry_rejected(self):
        cfg=self.cfg(b'a'*32,b'b'*32)
        with self.assertRaises(ValueError):m.window(cfg,dt.datetime.now(dt.timezone.utc)+dt.timedelta(hours=4))
        with self.assertRaises(ValueError):m.window(dict(cfg,expires_at_utc='2099-01-01T00:00:00Z'))

    def test_exact_context(self):
        cfg=self.cfg(b'a'*32,b'b'*32)
        self.assertEqual(m.context(cfg,ENV),(SHA,RUN))
        for k,v in [('GITHUB_RUN_ATTEMPT','2'),('GITHUB_REF','refs/heads/other'),('OCF_MAC_UPLOAD_ENABLED','true'),('OCF_IOS_UPLOAD_ENABLED','true'),('GITHUB_SHA','c'*40)]:
            with self.assertRaises(ValueError):m.context(cfg,dict(ENV,**{k:v}))
    def test_unique_lifetime(self):
        m.unique({},SHA,RUN,response)
        def double(route):
            o=response(route)
            if route.startswith('actions/workflows/'):o['total_count']=2
            return o
        with self.assertRaises(ValueError):m.unique({},SHA,RUN,double)
    def test_environment_branch_scope(self):
        def changed(route):
            o=response(route)
            if route=='environments/'+m.DEST+'/deployment-branch-policies':o['branch_policies'][0]['name']='other'
            return o
        with self.assertRaises(ValueError):m.unique({},SHA,RUN,changed)
    def test_three_exact_ciphertexts_synthetic_round_trip(self):
        try:s=m.crypto.Sodium()
        except ValueError:self.skipTest('libsodium unavailable')
        dest,dsk=s.pair();outer,osk=s.pair();cfg=self.cfg(dest,outer)
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'out';env={**VALUES,'DO_NOT_COPY':'sentinel'}
            m.seal_values(cfg,dest,outer,SHA,RUN,p,env)
            self.assertEqual(set(x.name for x in p.iterdir()),{name+'.sealed' for name in m.NAMES})
            self.assertEqual(env,{'DO_NOT_COPY':'sentinel'})
            for name in m.NAMES:
                sealed=(p/(name+'.sealed')).read_bytes()
                binding=m.binding(cfg,SHA,RUN,name)
                encrypted=m.crypto.unwrap_ciphertext_only(sealed,outer,osk,binding,sodium=s)
                # Only fixture decrypts the inner ciphertext with its own
                # synthetic destination key. Actual local helper never has it.
                self.assertEqual(s.open(m.crypto.decode(encrypted['encrypted_value']),dest,dsk),VALUES[name].encode())
                with self.assertRaises(ValueError):m.crypto.unwrap_ciphertext_only(sealed,outer,osk,dict(binding,run_id=RUN+1),sodium=s)
    def test_local_put_ciphertext_only_and_consumed_before_writes(self):
        try:s=m.crypto.Sodium()
        except ValueError:self.skipTest('libsodium unavailable')
        dest,dsk=s.pair();outer,osk=s.pair();cfg=self.cfg(dest,outer)
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);req=root/m.REQUEST.name;req.write_text(json.dumps(cfg))
            key=root/'outer-private.key';key.write_bytes(osk)
            out=io.BytesIO()
            with zipfile.ZipFile(out,'w') as z:
                for name in m.NAMES:
                    z.writestr(name+'.sealed',m.crypto.transfer_payload(VALUES[name].encode(),dest,outer,m.binding(cfg,SHA,RUN,name),sodium=s))
            blob=out.getvalue()
            artifact={'id':77,'digest':'sha256:'+m.crypto.digest(blob)}
            actual=set(m.DEST_NAMES);puts=[];deleted=[]
            def read(route,method='GET',body=None,raw=False):
                suffix=route.removeprefix(l.BASE+'/')
                if route.startswith(l.BASE+'/contents/'):return {'encoding':'base64','content':base64.b64encode(req.read_bytes()).decode()}
                if suffix=='actions/artifacts/77/zip':return blob
                if suffix=='actions/artifacts/77' and method=='DELETE':deleted.append(77);return None
                if suffix==f'environments/{m.DEST}/secrets/public-key':return {'key':cfg['destination_public_key'],'key_id':cfg['destination_key_id']}
                if suffix.endswith('/secrets'):
                    names=actual if m.DEST in suffix else m.SOURCE_NAMES
                    return {'total_count':len(names),'secrets':[{'name':n} for n in names]}
                if method=='PUT':
                    name=suffix.rsplit('/',1)[-1]
                    self.assertTrue((root/'consumed.json').is_file())
                    self.assertIn(name,m.NAMES);self.assertNotIn(name,actual)
                    self.assertEqual(set(body),{'encrypted_value','key_id'})
                    self.assertEqual(s.open(m.crypto.decode(body['encrypted_value']),dest,dsk),VALUES[name].encode())
                    actual.add(name);puts.append(name);return None
                return response(suffix)
            with mock.patch.object(l,'actual_artifact',return_value=artifact),mock.patch.object(l.local,'private_file',return_value=osk):
                l.transfer(SHA,RUN,req,key,read)
                with self.assertRaises(ValueError):l.transfer(SHA,RUN,req,key,read)
            self.assertEqual(puts,list(m.NAMES));self.assertEqual(deleted,[77])
            self.assertEqual(actual,m.DEST_NAMES|set(m.NAMES));self.assertFalse(key.exists())
    def test_bad_key_data_no_ciphertext(self):
        with tempfile.TemporaryDirectory() as d:
            out=Path(d)/'out'
            with self.assertRaises(ValueError):m.seal_values(self.cfg(b'a'*32,b'b'*32),b'a'*32,b'b'*32,SHA,RUN,out,dict(VALUES,APPLE_UPLOAD_P8='invalid'))
            self.assertFalse(out.exists())
    def test_exact_secret_names_never_listing_or_signer(self):
        self.assertEqual(set(m.NAMES),{'APPLE_UPLOAD_KEY_ID','APPLE_UPLOAD_ISSUER_ID','APPLE_UPLOAD_P8'})
        w=(P.parents[1]/m.WORKFLOW).read_text()
        self.assertIn('environment: apple-internal-qa-autonomous',w)
        for forbidden in ('secrets.APPLE_LISTING','secrets.APPLE_DISTRIBUTION','secrets.APPLE_PROVISIONING'):
            self.assertNotIn(forbidden,w)
        self.assertIn('contents: read',w)
        self.assertNotIn('contents: write',w)

if __name__=='__main__':unittest.main()
