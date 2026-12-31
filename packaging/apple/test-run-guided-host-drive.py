# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest

HERE=Path(__file__).resolve().parent

def load(name):
    s=importlib.util.spec_from_file_location(name,HERE/(name+'.py'));m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m

driver=load('run-guided-host-drive')
receipt=load('verify-guided-native-host-receipt')

class GuidedHostProofTests(unittest.TestCase):
    def test_bounds_and_exit(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp)
            self.assertEqual(driver.run(root/'ok.log',[sys.executable,'-c','raise SystemExit(0)']),0)
            self.assertEqual(driver.run(root/'failure.log',[sys.executable,'-c','raise SystemExit(7)']),7)
            self.assertEqual(driver.run(root/'timeout.log',[sys.executable,'-c','import time;time.sleep(5)'],deadline=0.2),124)
    def fixture(self):
        unmarked={'schema':1,'platform':'ios','marked':False,'nativeAvailable':False}
        rows=[]
        for i,runtime in enumerate(['stillwater']*4+['stillwater-light-box']*4+['stillwater-paths']*2):
            rows.append(dict(runtime=runtime,width=192,height=160,colors=30,nonDark=200,opaque=1000,sha256=f'{i+1:064x}'))
        marked=dict(schema=1,platform='ios',marked=True,nativeAvailable=True,pixels=rows,privateDesignRestored=True,ordinaryModuleControls=True,flutterLifecycle=True,physicalVerified=False,distributionAuthorized=False)
        return unmarked,marked
    def test_exact_receipt_and_no_release_claim(self):
        u,m=self.fixture();r=receipt.verify(u,m,'ios','a'*40);self.assertFalse(r['distribution_authorized']);self.assertTrue(r['native_host_probe_only'])
        for field,value in [('colors',True),('opaque',0),('width',0),('sha256','bad')]:
            u,m=self.fixture();m['pixels'][0][field]=value
            with self.assertRaises(ValueError):receipt.verify(u,m,'ios','a'*40)
        u,m=self.fixture();m['pixels'][1]['sha256']=m['pixels'][0]['sha256']
        with self.assertRaises(ValueError):receipt.verify(u,m,'ios','a'*40)
        u,m=self.fixture();m['distributionAuthorized']=True
        with self.assertRaises(ValueError):receipt.verify(u,m,'ios','a'*40)
        u,m=self.fixture();u['nativeAvailable']=True
        with self.assertRaises(ValueError):receipt.verify(u,m,'ios','a'*40)

if __name__=='__main__':unittest.main()
