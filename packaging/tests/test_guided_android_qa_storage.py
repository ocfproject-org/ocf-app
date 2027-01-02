# SPDX-License-Identifier: Apache-2.0
"""Synthetic transport/readiness fixtures; never spawn an emulator or ADB."""
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import wave

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
import guided_android_qa_storage as storage

ADB=['/synthetic/platform-tools/adb','-P','5049','-s','emulator-5568']


def failed(args, stderr=b'', stdout=b'', rc=1):
    return storage.CommandFailure(storage.diagnostic(ADB+list(args),rc,stdout,stderr))


class FakeGuest:
    def __init__(self):
        self.time=0.; self.files={}; self.calls=[]; self.download=False
        self.ready_after=1.; self.user=b'0'; self.bad_probe=False; self.bad_remove=False
        self.corrupt_fixture=False; self.push_error=None; self.started_override=None; self.probe_error=None; self.mount_loss=None

    def clock(self):return self.time
    def sleep(self, seconds):self.time+=seconds
    def own(self,timeout=10):
        assert timeout>0
        self.calls.append((self.time,'own',()))
    def shell(self,*args,timeout=45):
        assert timeout>0
        self.calls.append((self.time,'shell',args))
        if args==('getprop','sys.boot_completed'):return b'1\n'
        if args==('am','get-current-user'):return self.user+b'\n'
        if args==('am','get-started-user-state','0'):return self.started_override or (b'RUNNING_UNLOCKED\n' if self.time>=self.ready_after else b'RUNNING_LOCKED\n')
        if args==('sm','list-volumes','all'):
            stable=self.time>=self.ready_after and not (self.mount_loss and self.mount_loss[0]<=self.time<self.mount_loss[1])
            return b'private mounted null\nemulated;0 mounted null\n' if stable else b'private mounted null\nemulated;0 checking null\n'
        if args[0]=='readlink':return (args[-1].replace('/sdcard','/storage/emulated/0').encode()+b'\n')
        if args[0]=='test':
            flag,path=args[1:]
            yes=False if flag=='-L' else (self.download if path==storage.DOWNLOAD else (path in self.files if flag in ('-e','-f') else True))
            if not yes:raise failed(('shell','test',flag,path))
            return b''
        if args==('mkdir','-p',storage.DOWNLOAD):
            self.download=True;return b''
        if args==(f"printf '%s' OCF_GUIDED_QA_WRITABLE_V1 > {storage.PROBE}",):
            if self.probe_error:raise self.probe_error
            self.files[storage.PROBE]=b'bad' if self.bad_probe else storage.PROBE_BYTES;return b''
        if args==('rm','-f',storage.PROBE):
            if self.bad_remove:raise failed(('shell','rm','-f',storage.PROBE),b'Permission denied')
            self.files.pop(storage.PROBE,None);return b''
        if args[0]=='stat':return str(len(self.files[args[-1]])).encode()+b'\n'
        raise AssertionError(args)
    def adb(self,*args,timeout=45):
        assert timeout>0
        self.calls.append((self.time,'adb',args))
        if args[0]=='push':
            if self.push_error:raise self.push_error
            raw=Path(args[1]).read_bytes()
            self.files[args[2]]=raw[:-1]+bytes([raw[-1]^1]) if self.corrupt_fixture else raw
            return b'1 file pushed'
        if args[:2]==('exec-out','cat'):return self.files[args[2]]
        raise AssertionError(args)


class StorageReadinessTest(unittest.TestCase):
    def wait(self, guest, folder, seconds=6):
        storage.wait_external_storage(guest.shell,guest.adb,guest.own,folder,seconds=seconds,clock=guest.clock,sleep=guest.sleep)
    def read(self, folder):return json.loads((folder/'external-storage-readiness.json').read_bytes())

    def test_waits_for_actual_user_and_volume_then_one_mkdir_and_readback(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp); g=FakeGuest(); self.wait(g,root); evidence=self.read(root)
            self.assertTrue(evidence['qualified']);self.assertTrue(evidence['state']['probe_readback']);self.assertTrue(evidence['state']['probe_removed'])
            self.assertFalse(evidence['installed_runtime_verified']);self.assertEqual(evidence['attempts'],9)
            writes=[(when,args) for when,kind,args in g.calls if kind=='shell' and args[0].startswith(('mkdir','printf'))]
            self.assertEqual(len(writes),2);self.assertTrue(all(when>=g.ready_after+3 for when,_ in writes))
            self.assertEqual(sum(args[0]=='mkdir' for _,args in writes),1)
            self.assertNotIn(storage.PROBE,g.files)
            self.assertFalse(any(kind=='adb' and args[0]=='push' for _,kind,args in g.calls))

    def test_mount_transition_resets_stable_readiness_without_writing(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);g=FakeGuest();g.mount_loss=(2.,3.)
            self.wait(g,root,seconds=8)
            writes=[(t,a) for t,k,a in g.calls if k=="shell" and a[0].startswith(("mkdir","printf"))]
            self.assertEqual(len(writes),2)
            self.assertTrue(all(t>=6. for t,_ in writes))
            self.assertTrue(self.read(root)["qualified"])

    def test_storage_permission_failure_is_terminal_after_stable_observation(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);g=FakeGuest()
            g.probe_error=failed(("shell",f"printf '%s' OCF_GUIDED_QA_WRITABLE_V1 > {storage.PROBE}"),b"Operation not permitted")
            with self.assertRaises(storage.CommandFailure):self.wait(g,root)
            probes=[(t,a) for t,k,a in g.calls if k=="shell" and a[0].startswith("printf")]
            self.assertEqual(len(probes),1)
            self.assertGreaterEqual(probes[0][0],g.ready_after+3)
            self.assertFalse(self.read(root)["qualified"])

    def test_bounded_timeout_no_write_and_wrong_user_terminal(self):
        for user in (b'0',b'10'):
            with self.subTest(user=user),tempfile.TemporaryDirectory() as temp:
                root=Path(temp);g=FakeGuest();g.ready_after=999;g.user=user
                with self.assertRaises((TimeoutError,AssertionError)):self.wait(g,root,seconds=2)
                self.assertFalse(self.read(root)['qualified'])
                self.assertLessEqual(g.time,2)
                self.assertFalse(any(kind=='shell' and args[0].startswith(('mkdir','printf')) for _,kind,args in g.calls))

    def test_api35_started_user_state_requires_exact_unlocked_and_waits_on_locked_states(self):
        for state in (b'BOOTING', b'RUNNING_LOCKED', b'RUNNING_UNLOCKING',
                      b'STOPPING', b'SHUTDOWN', b'User is not started: 0',
                      b'true', b'Unknown command', b'RUNNING_UNLOCKED unexpected'):
            with self.subTest(state=state),tempfile.TemporaryDirectory() as temp:
                root=Path(temp);g=FakeGuest();g.time=2.;g.started_override=state+b'\n'
                with self.assertRaises((TimeoutError,AssertionError)):self.wait(g, root, seconds=2)
                self.assertFalse(self.read(root)['state']['user_unlocked'])
                self.assertFalse(self.read(root)['qualified'])
                self.assertFalse(any(kind=='shell' and args[0].startswith(('mkdir','printf')) for _,kind,args in g.calls))
                self.assertTrue(any(kind=='shell' and args==('am','get-started-user-state','0') for _,kind,args in g.calls))
                self.assertFalse(any(kind=='shell' and args[:2]==('cmd','user') for _,kind,args in g.calls))

    def test_bad_probe_or_cleanup_is_terminal_not_qualified(self):
        for attr in ('bad_probe','bad_remove'):
            with self.subTest(attr=attr),tempfile.TemporaryDirectory() as temp:
                root=Path(temp);g=FakeGuest();setattr(g,attr,True)
                with self.assertRaises((AssertionError,storage.CommandFailure)):self.wait(g,root)
                self.assertFalse(self.read(root)['qualified'])
                self.assertEqual(sum(kind=='shell' and args[0].startswith('printf') for _,kind,args in g.calls),1)

    def test_primary_mount_does_not_infer_other_or_read_only_volume(self):
        self.assertTrue(storage.ready_volume(b'private mounted null\nemulated;0 mounted null\n'))
        for row in (b'emulated mounted null',b'public:123 mounted null',b'emulated;10 mounted null',b'emulated;0 mounted_ro null',b'emulated;0 checking null'):
            self.assertFalse(storage.ready_volume(row))

    def fixture(self, root):
        p=root/storage.FIXTURES[0]
        with wave.open(str(p),'wb') as w:
            w.setparams((2,2,48000,0,'NONE','not compressed'));w.writeframes(bytes(192000*4))
        return p

    def test_one_push_exact_download_path_size_and_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            p=self.fixture(Path(temp));g=FakeGuest();g.time=1.;receipt=storage.push_verified_fixture(p,g.shell,g.adb,g.own)
            self.assertEqual(receipt['guest_path'],storage.DOWNLOAD+'/'+p.name)
            self.assertEqual(receipt['sha256'],sha256(p.read_bytes()).hexdigest())
            self.assertEqual(receipt['bytes'],768044);self.assertTrue(receipt['guest_readback_verified'])
            self.assertEqual(sum(kind=='adb' and args[0]=='push' for _,kind,args in g.calls),1)

    def test_unlock_rechecked_before_each_fixture_push(self):
        with tempfile.TemporaryDirectory() as temp:
            p=self.fixture(Path(temp));g=FakeGuest();g.time=2.;g.started_override=b'RUNNING_LOCKED\n'
            with self.assertRaisesRegex(AssertionError,'no longer unlocked'):
                storage.push_verified_fixture(p,g.shell,g.adb,g.own)
            self.assertFalse(any(kind=='adb' and args[0]=='push' for _,kind,args in g.calls))

    def test_same_length_corruption_or_failed_push_never_retries(self):
        for transfer_failed in (True,False):
            with self.subTest(transfer_failed=transfer_failed),tempfile.TemporaryDirectory() as temp:
                p=self.fixture(Path(temp));g=FakeGuest();g.time=1.
                if transfer_failed:g.push_error=failed(('push',str(p),storage.DOWNLOAD+'/'+p.name),b'remote couldn\'t create file: No such file or directory')
                else:g.corrupt_fixture=True
                with self.assertRaises((AssertionError,storage.CommandFailure)):storage.push_verified_fixture(p,g.shell,g.adb,g.own)
                self.assertEqual(sum(kind=='adb' and args[0]=='push' for _,kind,args in g.calls),1)

    def test_checked_run_preserves_errno_without_paths_or_unknown_sensitive_text(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);argv=ADB+['push','/synthetic/private/file.wav',storage.DOWNLOAD+'/ocf-qa-bed.wav']
            raw=b"adb: error: failed to copy '/synthetic/private/file.wav' to '/sdcard/Download/ocf-qa-bed.wav': remote couldn't create file: Permission denied"
            def runner(*args,**kwargs):return subprocess.CompletedProcess(argv,1,b'',raw)
            with self.assertRaisesRegex(storage.CommandFailure,'permission-denied'):storage.checked_run(argv,5,root,runner=runner)
            row=json.loads((root/'adb-errors.json').read_bytes())[0]
            self.assertEqual(row['stderr_sha256'],sha256(raw).hexdigest());self.assertIn('Permission denied',row['safe_phrases'])
            self.assertNotIn('/synthetic/private',json.dumps(row));self.assertNotIn('/sdcard/',json.dumps(row))
            unknown=storage.diagnostic(argv,1,b'',b'unknown sensitive value https://local/path')
            self.assertEqual(unknown['category'],'exit-nonzero');self.assertEqual(unknown['safe_phrases'],[])
            self.assertNotIn('sensitive',json.dumps(unknown));self.assertEqual(storage.diagnostic(argv,1,b'',b'device offline')['category'],'device-offline')
            self.assertEqual(storage.diagnostic(argv,1,b'',b'No space left on device')['category'],'no-space')
            self.assertEqual(storage.diagnostic(argv,1,b'',b'No such file or directory')['category'],'missing-path')
            for i in range(80):storage.record_error(root,unknown)
            self.assertEqual(len(json.loads((root/'adb-errors.json').read_bytes())),64)

    def test_held_runtime_assertions_still_require_actual_route(self):
        source=(ROOT/'packaging/guided-android-runtime-qa.py').read_text()
        self.assertIn('wait_external_storage(shell,adb,own,EVIDENCE)\n    make_samples()',source)
        self.assertIn("adb('install',str(APK),timeout=120)",source)
        for phrase in ('pick_fixture(heading,fixture)',"verify_followed_phase(600, 'Expand around the body')",
                       "verify_followed_phase(300, 'Let the field circulate')",'Saved selection not restored:', 'runtime-receipt.txt'):
            self.assertIn(phrase,source)

if __name__=='__main__':unittest.main()
