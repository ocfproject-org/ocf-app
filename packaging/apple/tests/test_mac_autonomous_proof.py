import importlib.util,json,tempfile,unittest
from pathlib import Path
P=Path(__file__).resolve().parents[1]
def module(name):
    s=importlib.util.spec_from_file_location(name,P/(name+'.py'));m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m
leaf=module('mac-installer-leaf-extensions');proof=module('mac-store-autonomous-proof-admission');transfer=module('mac-password-transfer')

def tlv(t,value):
    n=len(value);size=bytes([n]) if n<128 else bytes([0x81,n]);return bytes([t])+size+value

def der(ext):
    rows=b''.join(tlv(0x30,tlv(6,oid)+tlv(1,b'\xff')+tlv(4,val)) for oid,val in ext.items());return tlv(0x30,tlv(0x30,tlv(0xa3,tlv(0x30,rows)))+tlv(0x30,b'')+tlv(3,b''))

class TestMacAutonomous(unittest.TestCase):
    def test_actual_apple_extension_contract(self):
        leaf.verify_leaf(der(leaf.EXPECTED))
        for bad in ({**leaf.EXPECTED,b'\x2a\x05':b'\x05\x00'},{**leaf.EXPECTED,bytes.fromhex('551d13'):b'\x30\x03\x01\x01\xff'},dict(list(leaf.EXPECTED.items())[:-1])):
            with self.assertRaises(ValueError):leaf.verify_leaf(der(bad))
    def test_actual_environment_pinned_and_original_not_reused(self):
        d=proof.policy();e=d['environment'];base={'id':e['id'],'name':e['name'],'can_admins_bypass':False,'deployment_branch_policy':{'protected_branches':False,'custom_branch_policies':True},'protection_rules':[{'type':'branch_policy'}]};b={'total_count':1,'branch_policies':[{'id':e['branch_policy_id'],'name':'main','type':'branch'}]}
        def read(path):return b if path.endswith('deployment-branch-policies') else base
        proof.environment(d,read)
        base['can_admins_bypass']=True
        with self.assertRaises(ValueError):proof.environment(d,read)
    def test_scope_and_no_upload(self):
        workflow=(P.parents[1]/'.github/workflows/apple-mac-store-autonomous-proof.yml').read_text();self.assertIn('environment: apple-mac-store-autonomous',workflow);self.assertIn('ref_protected',workflow);self.assertIn('mac-store-autonomous-proof-admission.py',workflow);self.assertNotIn('secrets.APPLE_UPLOAD_',workflow);self.assertNotIn('altool ',workflow)
        cfg,dest,outer=transfer.request();sha='a'*40;run=123;self.assertEqual(len(transfer.NAMES),2)
        for name in transfer.NAMES:self.assertEqual(transfer.binding(cfg,sha,run,name)['secret_name'],name)
        with self.assertRaises(ValueError):transfer.binding(cfg,sha,run,'APPLE_UPLOAD_P8')
if __name__=='__main__':unittest.main()
