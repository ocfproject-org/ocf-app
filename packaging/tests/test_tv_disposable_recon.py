# SPDX-License-Identifier: Apache-2.0
"""Only synthetic metadata/semantic fixtures and mocked owned guest calls."""
import os
import hashlib
import json
import subprocess
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
import tv_disposable_recon as R

def hierarchy(label='Visual practice',package=R.PACKAGE,focused=True):
    return (f'<hierarchy><node package="{package}" text="{label}" class="android.view.View" enabled="true" '
            f'focused="{str(focused).lower()}" bounds="[5,5][200,100]"/>'
            '<node package="other.app" text="not OCF" focused="true" bounds="[0,0][200,100]"/></hierarchy>').encode()

class TVReconTests(unittest.TestCase):
    def test_actual_reviewed_image_and_profile_fixture(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);image=d/'system-images/android-36/android-tv/x86_64';image.mkdir(parents=True)
            props=image/'source.properties';meta=image/'package.xml'
            props.write_text('Pkg.Revision=4\nAndroidVersion.ApiLevel=36\nSystemImage.Abi=x86_64\nSystemImage.TagId=android-tv\n')
            xml=f'<repository><localPackage path="{R.IMAGE}"><revision><major>4</major></revision><uses-license ref="android-sdk-license"/></localPackage></repository>'
            meta.write_text(xml)
            self.assertEqual(R.verify_image(d)['revision'],4)
            meta.write_text(xml.replace('android-sdk-license','other'))
            with self.assertRaises(ValueError):R.verify_image(d)
            meta.write_text(xml);props.write_text(props.read_text().replace('Revision=4','Revision=5'))
            with self.assertRaises(ValueError):R.verify_image(d)
            avd=d/(R.AVD+'.avd');avd.mkdir()
            config=avd/'config.ini';config.write_text('hw.device.name=tv_1080p\nimage.sysdir.1=system-images/android-36/android-tv/x86_64/\n')
            self.assertEqual(R.verify_profile(d)['profile'],'tv_1080p')
            config.write_text(config.read_text().replace('tv_1080p','pixel_6'))
            with self.assertRaises(ValueError):R.verify_profile(d)

    def test_actual_package_labels_and_focus_only(self):
        first=R.snapshot(hierarchy())
        self.assertTrue(first['actual_home_observed']);self.assertEqual(first['visible_labels'],['Visual practice'])
        self.assertEqual(first['input_focus_count'],1)
        self.assertFalse(R.snapshot(hierarchy(package='foreign'))['actual_home_observed'])
        self.assertEqual(R.snapshot(hierarchy(focused=False))['input_focus_count'],0)
        self.assertFalse(R.snapshot(hierarchy('Different screen'))['actual_home_observed'])

    def test_direction_only_recon_and_no_claim(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp)
            with patch.dict(os.environ,{'ANDROID_HOME':str(d)}):
                driver=R.Recon('a'*40,'b'*64,d)
            def call(*args):
                if args[:3]==('shell','pm','list'):return b''
                if args[:3]==('shell','dumpsys','package'):
                    return b'  versionCode=992022 minSdk=24 targetSdk=36\n  versionName=0.1.0-alpha.990022\n  primaryCpuAbi=x86_64\n'
                return b''
            with patch.object(driver,'own_tv36'),patch.object(driver,'attest'),patch.object(driver,'call',side_effect=call),patch.object(driver,'hierarchy',return_value=hierarchy()),patch.object(driver,'key') as keys,patch.object(R,'verify_apk'),patch.object(R.subprocess,'check_output',return_value=b'Success'):
                driver.run_recon(d/'fixture.apk','b'*64,'c'*64,'a'*40)
                self.assertEqual([x.args[0] for x in keys.call_args_list],list(R.DIRECTIONS))
                self.assertFalse(any(x.args[0] in ('CENTER','BACK','ENTER') for x in keys.call_args_list))
                self.assertTrue((d/'home-observation.json').is_file())
                self.assertTrue((d/'direction-4.json').is_file())
                self.assertTrue((d/'tv-install-receipt.json').is_file())

    def test_host_scope_denies_before_guest_and_direction_stops_on_home_loss(self):
        with patch.dict(os.environ,{'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'self-hosted','SOURCE':'a'*40},clear=True),patch.object(R.subprocess,'check_output') as call:
            with self.assertRaises(ValueError):R.host_scope('a'*40)
            call.assert_not_called()
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp)
            with patch.dict(os.environ,{'ANDROID_HOME':str(d)}):driver=R.Recon('a'*40,'b'*64,d)
            def call(*args):
                if args[:3]==('shell','pm','list'):return b''
                if args[:3]==('shell','dumpsys','package'):
                    return b'  versionCode=992022 minSdk=24 targetSdk=36\n  versionName=0.1.0-alpha.990022\n  primaryCpuAbi=x86_64\n'
                return b''
            with patch.object(driver,'own_tv36'),patch.object(driver,'attest'),patch.object(driver,'call',side_effect=call),patch.object(driver,'hierarchy',side_effect=[hierarchy(),hierarchy('Other screen')]),patch.object(driver,'key') as keys,patch.object(R,'verify_apk'),patch.object(R.subprocess,'check_output',return_value=b'Success'):
                with self.assertRaisesRegex(ValueError,'Direction left actual Home'):driver.run_recon(d/'fixture.apk','b'*64,'c'*64,'a'*40)
                keys.assert_called_once_with('DOWN')
                self.assertTrue((d/'direction-1.json').is_file())
                self.assertFalse((d/'direction-2.json').exists())

    def test_preinstall_failure_checkpoint_closed_and_no_install(self):
        # Exact known historical scope: API36 TV boot passed externally;
        # later actual failing predicate was not retained, so test each gate.
        valid={('devices',):b'List of devices attached\nemulator-5570 device\n',
               ('emu','avd','name'):(R.AVD+'\nOK\n').encode(),
               ('shell','getprop','sys.boot_completed'):b'1\n',
               ('shell','pm','list','features'):b'feature:android.software.leanback\n',
               ('shell','getprop','ro.build.characteristics'):b'tv\n',
               ('shell','getprop','ro.build.version.sdk'):b'36\n',
               ('shell','getprop','ro.product.cpu.abi'):b'x86_64\n',
               ('shell','pm','list','packages',R.PACKAGE):b''}
        negatives=[('owned-device-list',('devices',),b'List of devices attached\nother device\n'),
                   ('owned-avd-name',('emu','avd','name'),b'other\n'),
                   ('owned-boot-completed',('shell','getprop','sys.boot_completed'),b'0'),
                   ('owned-leanback-feature',('shell','pm','list','features'),b'feature:android.hardware.touchscreen\n'),
                   ('owned-tv-characteristics',('shell','getprop','ro.build.characteristics'),b'phone'),
                   ('owned-sdk-abi',('shell','getprop','ro.product.cpu.abi'),b'arm64-v8a'),
                   ('fresh-package-state',('shell','pm','list','packages',R.PACKAGE),('package:'+R.PACKAGE).encode())]
        for stage,command,bad in negatives:
            with self.subTest(stage=stage),tempfile.TemporaryDirectory() as tmp:
                d=Path(tmp)
                with patch.dict(os.environ,{'ANDROID_HOME':str(d)}):
                    driver=R.Recon('a'*40,'b'*64,d)
                    def call(*args,**kwargs):return bad if args==command else valid[args]
                    with patch.object(driver,'call',side_effect=call),patch.object(R,'verify_apk'),patch.object(R.subprocess,'check_output') as install:
                        with self.assertRaises(ValueError):driver.run_recon(d/'apk','b'*64,'c'*64,'a'*40)
                        install.assert_not_called()
                row=json.loads((d/'tv-recon-checkpoint.json').read_text())
                self.assertEqual((row['stage'],row['state'],row['failure_kind']),(stage,'failed','strict-check-failed'))
                self.assertFalse(row['publication_authorized']);self.assertFalse(row['physical_tv_verified'])
                self.assertFalse((d/'tv-install-receipt.json').exists())

    def test_apk_and_installed_gates_do_not_expose_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);apk=d/'fixture.apk';apk.write_bytes(b'test synthetic placeholder');sha=hashlib.sha256(apk.read_bytes()).hexdigest()
            with patch.dict(os.environ,{'ANDROID_HOME':str(d)}):driver=R.Recon('a'*40,sha,d)
            good_cert=('Signer #1 certificate SHA-256 digest: '+'c'*64+'\n').encode()
            good_badging=f"package: name='{R.PACKAGE}' versionCode='{R.CODE}' versionName='{R.VERSION}'\n".encode()
            raw_secret='untrusted output must not escape'
            cases=[('apk-sha256','b'*64,[]),('apk-signer',sha,[b'not signer '+raw_secret.encode()]),
                   ('apk-badging',sha,[good_cert,good_badging+b'android.permission.REQUEST_INSTALL_PACKAGES\n']),
                   ('apk-signer',sha,[subprocess.CalledProcessError(1,['tool'],output=raw_secret.encode())])]
            for stage,digest,outputs in cases:
                with self.subTest(stage=stage),patch.object(R.subprocess,'check_output',side_effect=outputs):
                    with self.assertRaises((ValueError,subprocess.SubprocessError)):R.verify_apk(apk,digest,'c'*64,d,driver.gate)
                    text=(d/'tv-recon-checkpoint.json').read_text();row=json.loads(text)
                    self.assertEqual((row['stage'],row['state']),(stage,'failed'));self.assertNotIn(raw_secret,text)
            with patch.object(R.subprocess,'check_output',side_effect=[good_cert,good_badging]):
                R.verify_apk(apk,sha,'c'*64,d,driver.gate)
            row=json.loads((d/'tv-recon-checkpoint.json').read_text());self.assertEqual((row['stage'],row['state']),('apk-badging','passed'))
            with patch.object(driver,'own'),patch.object(driver,'call',side_effect=[b'package:/data/app/base.apk\n',b'wrong /data/app/base.apk\n']):
                with self.assertRaises(ValueError):driver.attest()
            row=json.loads((d/'tv-recon-checkpoint.json').read_text());self.assertEqual((row['stage'],row['state']),('installed-base-sha256','failed'))
            self.assertEqual(row['last_completed'],'installed-single-base-path');self.assertNotIn('/data/app',json.dumps(row))

    def test_workflow_separate_phone_and_tv_scope(self):
        wf=(ROOT/'.github/workflows/guided-android-runtime-qualification.yml').read_text()
        phone,tv=wf.split('  tv-reconnaissance:\n',1)
        self.assertIn("needs.route.outputs.platform == 'android'",phone)
        self.assertNotIn('system-images;android-36;android-tv;x86_64',phone)
        for v in ("needs.route.outputs.platform == 'android-tv'",'--expect-platform android-tv','system-images;android-36;android-tv;x86_64',
                  '-d tv_1080p','5051','5570','--verify-image','--verify-profile','--guided-qualification',
                  'held-guided-android-tv-reconnaissance','path: ${{ runner.temp }}/tv-disposable-evidence'):
            self.assertIn(v,tv)
        self.assertNotIn('guided-android-runtime-qa.py',tv)
        self.assertNotIn('tv_disposable_dpad_qa.py',tv)
        self.assertNotIn('secrets.',tv)

if __name__=='__main__':unittest.main()
