# SPDX-License-Identifier: Apache-2.0
import importlib.util
import base64
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    'desktop_receipt', Path(__file__).resolve().parents[1]/'verify-guided-desktop-proof-receipt.py')
M = importlib.util.module_from_spec(spec)
spec.loader.exec_module(M)
SOURCE = 'a'*40

def pixels(**changes):
    return {**{key: 0 for key in M.PIXELS | M.NATIVE},
            'frames': 3, 'changes': 2, 'width': 640, 'height': 360,
            'varied': 40, 'nonblack': 40, 'samples': 100,
            **changes}

def receipt(complete):
    rows=[]
    for i, (scene, mode) in enumerate(M.SCENES):
        rows.append({'scene':scene, 'mode':mode,
                     'before':pixels(), 'changed':pixels(changes=4, frames=5, inputs=3),
                     'resized':pixels(changes=8, frames=9, width=480, inputs=3),
                     'disposed':True, 'syntheticFetch':'rejected',
                     'cueReadback':True, 'pathsCameraReadback':i == 4})
    return {'schema':1, 'source':SOURCE, 'terminal':complete, 'passed':complete,
            'completed':5 if complete else 1, 'receipts':rows if complete else rows[:1],
            'phase':'complete' if complete else 'initial-pixels',
            'activeScene':4 if complete else 1, 'failure':None,
            'lastEvidence':pixels(frames=0, copyMissing=6, initResult=-1)}

def windows_receipt(complete):
    # Pure fixture with the exact Windows counter fields, not an actual
    # hosted native witness or a repaired historical empty-source receipt.
    row = receipt(complete)
    def wp(value):
        return {k:v for k,v in value.items() if k in M.PIXELS}
    for scene in row['receipts']:
        for key in ('before','changed','resized'):
            scene[key] = wp(scene[key])
    row['lastEvidence'] = wp(row['lastEvidence'])
    return row

class DesktopReceipt(unittest.TestCase):
    def test_windows_exact_source_all_five_and_actual_exit(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'proof.json'
            v=windows_receipt(True)
            p.write_text(json.dumps(v))
            good=M.result(p,SOURCE,'0','windows')
            self.assertTrue(good['passed'])
            self.assertEqual(base64.b64decode(good["originalBase64"],validate=True),p.read_bytes())
            self.assertEqual(good['originalSha256'],hashlib.sha256(p.read_bytes()).hexdigest())
            self.assertEqual(good['observations'],v)
            self.assertEqual(good['platform'],'windows')
            self.assertFalse(M.result(p,SOURCE,'0','linux')['passed'])
            for code in ('1','124','','-2147483648','2147483647','-0','00','2147483648'):
                r=M.result(p,SOURCE,code,'windows')
                self.assertFalse(r['passed'])
            self.assertEqual(M.result(p,SOURCE,'-1073741819','windows')['nativeProcessExitCode'],-1073741819)
            for source in ('','b'*40):
                v=windows_receipt(True);v['source']=source
                p.write_text(json.dumps(v))
                bad=M.result(p,SOURCE,'0','windows')
                self.assertIsNone(bad['originalBase64'])
                self.assertIsNone(bad['originalSha256'])
                self.assertEqual(bad['status'],'invalid-checkpoint')
                self.assertIsNone(bad['observations'])
            for field,value in [('syntheticFetch','accepted'),('cueReadback',False),
                                ('disposed',False),('pathsCameraReadback',False)]:
                v=windows_receipt(True);v['receipts'][4][field]=value
                p.write_text(json.dumps(v))
                self.assertFalse(M.result(p,SOURCE,'0','windows')['passed'])

    def test_windows_closed_failure_and_foreign_counters(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'proof.json'
            for terminal in (False,True):
                v=windows_receipt(False);v['terminal']=terminal
                v['failure']='assertion' if terminal else None
                p.write_text(json.dumps(v))
                r=M.result(p,SOURCE,'1' if terminal else '124','windows')
                self.assertFalse(r['passed'])
                self.assertEqual(r['observations'],v)
            for bad in (receipt(True),{**windows_receipt(False),'raw_error':'private'},
                        {**windows_receipt(False),'lastEvidence':{'path':'private'}}):
                p.write_text(json.dumps(bad))
                self.assertIsNone(M.result(p,SOURCE,'1','windows')['observations'])
            v=windows_receipt(True);v['receipts'][0]['before']['varied']=20
            p.write_text(json.dumps(v))
            self.assertFalse(M.result(p,SOURCE,'0','windows')['passed'])

    def test_windows_workflow_exact_source_and_always_bounded_retention(self):
        root=Path(__file__).resolve().parents[2]
        data=(root/'.github/workflows/guided-desktop-native-proof.yml').read_text().split('  windows:\n',1)[1].split('  windows-sdk:\n',1)[0]
        self.assertIn('$env:OCF_DESKTOP_PROOF_SOURCE = $env:REVIEWED_SOURCE',data)
        self.assertIn('(git rev-parse HEAD) -cne $env:REVIEWED_SOURCE',data)
        self.assertIn('if (!$proc.WaitForExit(240000))',data)
        self.assertIn('exit_code=$result',data)
        self.assertEqual(data.count("steps.native_windows.outcome == 'failure'"),2)
        self.assertIn('--platform windows',data)
        self.assertIn('guided-windows-proof-result.json',data)
        self.assertNotIn('ConvertFrom-Json',data)
        self.assertNotIn('continue-on-error:',data)
        dart=(root/'tool/guided_desktop_native_proof.dart').read_text()
        self.assertIn("Platform.environment['OCF_DESKTOP_PROOF_SOURCE']!",dart)
        self.assertIn("RegExp(r'^[a-f0-9]{40}$')",dart)

    def test_success_requires_actual_zero_exit_and_every_scene(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'proof.json'
            p.write_text(json.dumps(receipt(True)))
            self.assertTrue(M.result(p,SOURCE,'0')['passed'])
            for code in ('1','124','','255','-1','999'):
                self.assertFalse(M.result(p,SOURCE,code)['passed'])
            for field,val in [('syntheticFetch','accepted'),('cueReadback',False),('disposed',False)]:
                v=receipt(True);v['receipts'][3][field]=val
                p.write_text(json.dumps(v))
                self.assertEqual(M.result(p,SOURCE,'0')['status'],'invalid-checkpoint')
            v=receipt(True);v['receipts'][0]['before']['varied']=20
            p.write_text(json.dumps(v))
            self.assertFalse(M.result(p,SOURCE,'0')['passed'])

    def test_native_failure_and_interrupted_checkpoint_retained(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'proof.json'
            v=receipt(False)
            for terminal in (False,True):
                v['terminal']=terminal;v['failure']='assertion' if terminal else None
                p.write_text(json.dumps(v))
                r=M.result(p,SOURCE,'1' if terminal else '124')
                self.assertFalse(r['passed'])
                self.assertEqual(r['status'],'native-proof-held')
                self.assertEqual(r['observations']['lastEvidence']['copyMissing'],6)
                self.assertEqual(r['observations']['phase'],'initial-pixels')
                self.assertEqual(r['observations']['completed'],1)

    def test_missing_malformed_foreign_oversize_private_fields_never_copied(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'proof.json'
            self.assertEqual(M.result(p,SOURCE,'1')['status'],'missing-checkpoint')
            for raw in (b'not-json', b'x'*(M.MAX+1),
                        json.dumps({**receipt(False),'source':'b'*40}).encode(),
                        json.dumps({**receipt(False),'raw_error':'private text'}).encode(),
                        json.dumps({**receipt(False),'lastEvidence':{'path':'private'}}).encode()):
                p.write_bytes(raw)
                r=M.result(p,SOURCE,'1')
                self.assertEqual(r['status'],'invalid-checkpoint')
                self.assertIsNone(r['observations'])
                self.assertFalse(r['passed'])
            link=Path(d)/'link';link.symlink_to(p)
            self.assertEqual(M.result(link,SOURCE,'1')['status'],'invalid-checkpoint')

    def test_linux_workflow_keeps_failure_and_actual_network_namespace(self):
        path=Path(__file__).resolve().parents[2]/'.github/workflows/guided-desktop-native-proof.yml'
        data=path.read_text().split('  windows:\n',1)[0]
        self.assertIn('unshare --net --setuid',data)
        self.assertIn('-- /usr/bin/env',data)
        self.assertIn('timeout 240 dbus-run-session',data)
        self.assertIn('exit "$result"',data)
        self.assertIn("steps.native_linux.outcome == 'failure'",data)
        self.assertIn('guided-linux-proof-result.json',data)
        self.assertIn('verify-guided-desktop-proof-receipt.py',data)
        self.assertNotIn('continue-on-error:',data)
