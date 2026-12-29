# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
import tempfile
import unittest
from unittest import mock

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

    def make_profile(self,work):
        profile=work/'profile';profile.mkdir(mode=0o700);profile.chmod(0o700)
        result={}
        for key,leaf in M.PROFILE_COMPONENTS.items():
            path=profile/leaf;path.mkdir(mode=0o700);path.chmod(0o700)
            result[key]=str(path)
        return result

    def test_exact_fresh_profile_rejects_reset_env_alias_owner_and_state(self):
        with tempfile.TemporaryDirectory() as d:
            work=Path(d).resolve()
            env=self.make_profile(work);uid=os.geteuid()
            M.profile_scope(work,env,uid)
            for key,leaf in M.PROFILE_COMPONENTS.items():
                with self.subTest(key=key):
                    # Simulated sudo reset: the actual runner did not reveal
                    # the failing component. Never accept a foreign HOME/XDG.
                    changed={**env,key:str(work/'foreign')}
                    with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,changed,uid)
                    self.assertEqual((error.exception.component,error.exception.reason),(leaf,'env-mismatch'))
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid+1)
            self.assertEqual((error.exception.component,error.exception.reason),('profile','owner-mismatch'))
            home=work/'profile/home';home.chmod(0o755)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','mode-mismatch'))
            home.chmod(0o700)
            (home/'stale').write_text('synthetic old state')
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','not-empty'))
            (home/'stale').unlink()
            alias=work/'alias';alias.symlink_to(home,target_is_directory=True)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,{**env,'HOME':str(alias)},uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','env-mismatch'))
            home.rmdir();home.symlink_to(work/'profile/data',target_is_directory=True)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','symlink'))

    def test_private_dbus_scaffolding_is_exact_empty_and_owned(self):
        with tempfile.TemporaryDirectory() as d:
            work=Path(d).resolve();env=self.make_profile(work);uid=os.geteuid()
            dbus=work/'profile/runtime/dbus-1';dbus.mkdir(mode=0o700);dbus.chmod(0o700)
            services=dbus/'services';services.mkdir(mode=0o700);services.chmod(0o700)
            M.profile_scope(work,env,uid)
            (services/'stale.service').write_text('synthetic stale service')
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('runtime','not-empty'))
            (services/'stale.service').unlink();services.rmdir()
            services.symlink_to(work/'profile/data',target_is_directory=True)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('runtime','symlink'))

    def test_explicit_profile_environment_survives_private_dbus_session(self):
        # No sudo, GUI, namespace changes, real audio or user's session.
        # Simulate a privilege boundary resetting every profile env variable,
        # then model the exact after-drop /usr/bin/env assignment followed by
        # a real isolated temporary dbus-run-session (no app execution).
        bus=shutil.which('dbus-run-session')
        if bus is None:self.skipTest('Private D-Bus executable unavailable')
        with tempfile.TemporaryDirectory() as d:
            work=Path(d).resolve();env=self.make_profile(work)
            simulated={'PATH':os.defpath,'PYTHONDONTWRITEBYTECODE':'1',**{k:str(work/'foreign') for k in env}}
            script=('import importlib.util,os,pathlib,sys;'
                    's=importlib.util.spec_from_file_location("fixture",sys.argv[1]);'
                    'm=importlib.util.module_from_spec(s);s.loader.exec_module(m);'
                    'assert os.environ["DBUS_SESSION_BUS_ADDRESS"].startswith("unix:");'
                    'm.profile_scope(pathlib.Path(sys.argv[2]),os.environ,os.geteuid())')
            args=['/usr/bin/env',*[f'{k}={v}' for k,v in env.items()],bus,'--',
                  sys.executable,'-c',script,str(Path(M.__file__).resolve()),str(work)]
            proc=subprocess.run(args,env=simulated,capture_output=True,timeout=15)
            self.assertEqual(proc.returncode,0,'Isolated post-boundary private D-Bus profile guard failed')

    def test_checkpoint_scope_preserves_exact_host_first_attempt_and_no_production(self):
        with tempfile.TemporaryDirectory() as d:
            temp=Path(d).resolve()
            out=temp/'guided-linux-ordinary-ui-checkpoint.json'
            env={'RUNNER_TEMP':str(temp),'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted',
                 'GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_RUN_ATTEMPT':'1',
                 'OCF_DESKTOP_GUIDED_HOST_PROOF':'1','OCF_GUIDED_ORDINARY_UI_PROOF':'1',
                 'REVIEWED_SOURCE':SOURCE}
            with mock.patch.dict(M.os.environ,env,clear=True),mock.patch.object(M.os,'geteuid',return_value=1000),mock.patch.object(M.sys,'platform','linux'):
                self.assertEqual(M.authorized_checkpoint(SOURCE,out),out)
                for changed in ({'GITHUB_RUN_ATTEMPT':'2'},{'REVIEWED_SOURCE':'b'*40},
                                {'GITHUB_REPOSITORY':'foreign/repo'},{'OCF_DESKTOP_GUIDED_PRODUCTION':'1'},
                                {'OCF_DESKTOP_GUIDED_HOST_PRODUCTION':'1'}):
                    with mock.patch.dict(M.os.environ,changed):
                        with self.assertRaises(M.Held):M.authorized_checkpoint(SOURCE,out)
                with self.assertRaises(M.Held):M.authorized_checkpoint(SOURCE,temp/'foreign.json')
                out.write_text('synthetic preexisting')
                with self.assertRaises(M.Held):M.authorized_checkpoint(SOURCE,out)
                self.assertEqual(out.read_text(),'synthetic preexisting')

    def test_named_scope_failure_writes_only_after_authorized_checkpoint(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);out=root/'guided-linux-ordinary-ui-checkpoint.json'
            argv=['driver','run',str(root),str(root),str(out),SOURCE]
            with mock.patch.object(M.sys,'argv',argv),mock.patch.object(M,'authorized_checkpoint',return_value=out),mock.patch.object(M,'scope',side_effect=M.ScopeHeld('home','env-mismatch')),mock.patch.object(M,'Driver') as driver:
                self.assertEqual(M.main(),1)
                driver.assert_not_called()
            v=M.checked_result(out,SOURCE,'1')
            self.assertFalse(v['passed']);self.assertEqual(v['observation']['scopeComponent'],'home')
            self.assertEqual(v['observation']['scopeReason'],'env-mismatch')
            bad={**v['observation'],'scopeReason':'/private/path'}
            out.write_text(json.dumps(bad));self.assertIsNone(M.checked_result(out,SOURCE,'1')['observation'])
            out.unlink()
            with mock.patch.object(M.sys,'argv',argv),mock.patch.object(M,'authorized_checkpoint',side_effect=M.Held()),mock.patch.object(M,'scope') as scope:
                self.assertEqual(M.main(),1);scope.assert_not_called()
            self.assertFalse(out.exists())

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
        boundary=job.split('unshare --net --setuid',1)[1]
        after=boundary.split('-- /usr/bin/env',1)[1]
        for key in M.PROFILE_COMPONENTS:
            self.assertIn(key+'="$work/profile/',after)
        self.assertLess(after.index('HOME='),after.index('dbus-run-session'))
        preserve=job.split('sudo -n --preserve-env=',1)[1].split(' unshare ',1)[0]
        for key in M.PROFILE_COMPONENTS:
            self.assertNotIn(key,preserve)
