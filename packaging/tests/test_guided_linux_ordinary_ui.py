# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

spec=importlib.util.spec_from_file_location('ordinary',Path(__file__).resolve().parents[1]/'test/linux-guided-ordinary-ui.py')
M=importlib.util.module_from_spec(spec);spec.loader.exec_module(M)
SOURCE='a'*40

def complete():
    v=M.empty_receipt(SOURCE)
    v.update(phase='complete',terminal=True,passed=True,networkIsolated=True,
             appearanceSaved=True,pathsOptionsSaved=True,coldAppearanceSaved=True,coldPathsOptionObserved=True,
             privateSyntheticSinkReady=True,silentVisualMonitor={'samples':4800,'peak':0})
    for scene in M.SCENES:
        v['scenes'].append({'scene':scene,'actions':list(M.ACTIONS[scene]),
             'pixels':{'samples':2304,'lit':100,'varied':200,'distinct':10,'changed':30}})
    return v

class OrdinaryUIProof(unittest.TestCase):
    def test_real_pixel_threshold_rejects_black_flat_and_static(self):
        black=[(0,0,0)]*2304
        self.assertFalse(M.valid_pixels(M.pixel_summary(black,black),False))
        flat=[(100,100,100)]*2304
        self.assertFalse(M.valid_pixels(M.pixel_summary(flat,flat),False))
        varied=[(i%256,(i*7)%256,(i*19)%256) for i in range(2304)]
        self.assertFalse(M.valid_pixels(M.pixel_summary(varied,varied),True))
        self.assertTrue(M.valid_pixels(M.pixel_summary(black,varied),True))

    def test_receipt_requires_every_actual_ui_result_and_cold_readback(self):
        v=complete()
        self.assertTrue(M.validate(json.dumps(v).encode(),SOURCE,0)['passed'])
        self.assertFalse(M.validate(json.dumps(v).encode(),SOURCE,1)['passed'])
        for bad in ('appearanceSaved','pathsOptionsSaved','coldAppearanceSaved','coldPathsOptionObserved','networkIsolated','privateSyntheticSinkReady'):
            v=complete();v[bad]=False
            with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        for bad in ('packageBuilt','productionAdmission','distributionAuthorized','independentAudioPlaybackVerified'):
            v=complete();v[bad]=True
            with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        v=complete();v['scenes'].pop()
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        v=complete();v['scenes'][4]['actions'].pop()
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        v=complete();v['scenes'][4]['pixels']['changed']=0
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)

    def test_failure_observations_bounded_and_no_arbitrary_data(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'receipt.json'
            self.assertFalse(M.checked_result(p,SOURCE,'1')['passed'])
            v=M.empty_receipt(SOURCE);v.update(phase='paths',lastControl='Settings')
            p.write_text(json.dumps(v))
            self.assertEqual(M.checked_result(p,SOURCE,'124')['observation']['lastControl'],'Settings')
            for bad in ({**v,'raw_error':'untrusted text'}, {**v,'lastControl':'private text'}, {**v,'source':'b'*40}):
                p.write_text(json.dumps(bad));self.assertIsNone(M.checked_result(p,SOURCE,'1')['observation'])
            p.write_bytes(b'x'*(M.MAX_RECEIPT+1));self.assertIsNone(M.checked_result(p,SOURCE,'1')['observation'])
            p.write_bytes(json.dumps(v).encode()[:-1]+b',"phase":"paths"}')
            self.assertIsNone(M.checked_result(p,SOURCE,'1')['observation'])

    def test_synthetic_monitor_is_bounded_and_not_audio_playback_claim(self):
        self.assertEqual(M.silent_monitor(b'\0'*9600),{'samples':4800,'peak':0})
        with self.assertRaises(ValueError):M.silent_monitor(b'\x10\0'*4800)
        with self.assertRaises(ValueError):M.silent_monitor(b'\0'*20)
        v=complete();v['silentVisualMonitor']=None
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)

    def test_namespace_rejects_interfaces_except_loopback(self):
        self.assertTrue(M.isolated_network('Inter-| Receive\n lo: 0 0 0'))
        self.assertFalse(M.isolated_network('lo: 0\n eth0: 0'))
        self.assertFalse(M.isolated_network(''))

    def test_workflow_real_main_app_no_installer_or_release_activation(self):
        root=Path(__file__).resolve().parents[2]
        raw=(root/'.github/workflows/guided-desktop-native-proof.yml').read_text()
        job=raw.split('  linux-app:\n',1)[1].split('  windows:\n',1)[0]
        for required in ("needs.route.outputs.platform == 'linux-app'",'--expect-platform linux-app',
                         '--target lib/main.dart','OCF_DESKTOP_GUIDED_HOST_PROOF=true','unshare --net --setuid',
                         'dbus-run-session','guided-linux-ordinary-ui-result.json'):
            self.assertIn(required,job)
        for forbidden in ('--target tool/guided_desktop_native_proof.dart','--guided-production',
                          'OCF_DESKTOP_GUIDED_HOST_PRODUCTION=true','build-deb.sh','dpkg-deb --build',
                          'OCF_OFFICIAL_GITHUB_LINUX_DEB','continue-on-error:'):
            self.assertNotIn(forbidden,job)
        self.assertIn("steps.native_linux_app.outcome == 'failure'",job)
