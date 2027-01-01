# SPDX-License-Identifier: Apache-2.0
import importlib.util
import copy
import json
import contextlib
import io
from pathlib import Path
import sys
import tempfile
import unittest

HERE=Path(__file__).resolve().parent

def load(name):
    s=importlib.util.spec_from_file_location(name,HERE/(name+'.py'));m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m

driver=load('run-guided-host-drive')
receipt=load('verify-guided-native-host-receipt')
phase_receipt=load('verify-guided-native-host-phase')
bounded=load('bounded-guided-host-command')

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
    def test_split_receipts_are_exact_same_run_and_preserve_aggregate(self):
        u,m=self.fixture();source='a'*40;run='1234'
        first=phase_receipt.wrap(u,'ios',source,'unmarked',run,'1')
        second=phase_receipt.wrap(m,'ios',source,'marked',run,'1')
        self.assertEqual(phase_receipt.aggregate(first,second,'ios',source,run,'1'),receipt.verify(u,m,'ios',source))
        for key,value in [('source','b'*40),('run','1235'),('phase','unmarked'),('target','macos'),('runner_arch','x86_64'),('sdk','26.4'),('attempt','2'),('physical_verified',True),('distribution_authorized',True)]:
            changed=copy.deepcopy(second);changed[key]=value
            with self.assertRaises(ValueError):phase_receipt.aggregate(first,changed,'ios',source,run,'1')
        changed=copy.deepcopy(second);changed['proof']['pixels'][1]['sha256']=changed['proof']['pixels'][0]['sha256']
        with self.assertRaises(ValueError):phase_receipt.aggregate(first,changed,'ios',source,run,'1')
        with self.assertRaises(ValueError):phase_receipt.aggregate(first,first,'ios',source,run,'1')
        with self.assertRaises(ValueError):phase_receipt.wrap(m,'ios',source,'unmarked',run,'1')

    def test_real_command_bounds_and_no_raw_payload(self):
        with tempfile.TemporaryDirectory() as temp,contextlib.redirect_stderr(io.StringIO()) as out:
            root=Path(temp)
            self.assertEqual(bounded.run('marked','build',root/'ok.log',[sys.executable,'-c','print(1)']),0)
            self.assertEqual(bounded.run('marked','boot-ready',root/'timeout.log',[sys.executable,'-c','import time;time.sleep(5)'],deadline=.1),124)
            self.assertEqual(bounded.run('unmarked','build',root/'fail.log',[sys.executable,'-c',"print('Error: private https://private.example/path');raise SystemExit(7)"]),7)
            self.assertEqual(bounded.run('unmarked','create',root/'create.log',[sys.executable,'-c','print(123)'],output=root/'output'),0)
            self.assertEqual((root/'output').read_text(),'123\n')
            with self.assertRaises(ValueError):bounded.run('marked','boot-ready',root/'invalid.log',['unused'],deadline=481)
            self.assertIn('boot-ready timeout',out.getvalue());self.assertNotIn('private',out.getvalue())

    def test_cold_dependency_signals_and_separate_bounds(self):
        with tempfile.TemporaryDirectory() as temp,contextlib.redirect_stderr(io.StringIO()) as out:
            root=Path(temp);log=root/'bootstrap.log'
            code="print('Downloading Darwin x64 Dart SDK from https://private.example/secret');print('Building flutter tool...');print('Resolving dependencies...');print('Downloading packages...');raise SystemExit(7)"
            self.assertEqual(bounded.run('marked','sdk-bootstrap',log,[sys.executable,'-c',code]),7)
            last,counts=bounded.dependency_signals(log)
            self.assertEqual(last,'package-download');self.assertEqual(counts['dart-sdk-download'],1);self.assertEqual(counts['flutter-tool-build'],1)
            self.assertNotIn('private.example',out.getvalue());self.assertNotIn('secret',out.getvalue())
            self.assertEqual(bounded.BOUNDS['list-runtimes'],180)
            self.assertEqual(bounded.BOUNDS['sdk-bootstrap'],600);self.assertEqual(bounded.BOUNDS['sdk-precache'],600)
            self.assertEqual(bounded.BOUNDS['dependencies'],300);self.assertEqual(bounded.BOUNDS['build'],1500)
            env={'EXPECTED_HEAD':'a'*40,'GITHUB_RUN_ID':'1234','GITHUB_RUN_ATTEMPT':'1','PLATFORM':'ios'}
            progress=root/'progress.json';bounded.record(progress,'marked','sdk-bootstrap','timeout',600000,env=env,last_signal=last)
            row=json.loads(progress.read_text());self.assertEqual(row['schema'],2);self.assertEqual(row['stages']['sdk-bootstrap']['lastSignal'],'package-download')
            self.assertFalse(row['native_runtime_qualified']);self.assertNotIn('private',progress.read_text())
            with self.assertRaises(ValueError):bounded.record(progress,'marked','build','fail',1,env=env,last_signal='resolve')

    def test_closed_progress_diagnostic_survives_other_steps_without_admission(self):
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)/'progress.json';env={'EXPECTED_HEAD':'a'*40,'GITHUB_RUN_ID':'1234','GITHUB_RUN_ATTEMPT':'1','PLATFORM':'ios'}
            bounded.record(path,'marked','build','start',env=env)
            bounded.record(path,'marked','build','timeout',1500000,env=env)
            bounded.record(path,'marked','driver','start',env=env)
            row=json.loads(path.read_text());self.assertFalse(row['native_runtime_qualified']);self.assertEqual(row['stages']['build']['state'],'timeout')
            with self.assertRaises(ValueError):bounded.record(path,'unmarked','build','pass',env=env)
            row['stages']['build']['privatePath']='/private/secret';path.write_text(json.dumps(row))
            with self.assertRaises(ValueError):bounded.record(path,'marked','driver','fail',env=env)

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
