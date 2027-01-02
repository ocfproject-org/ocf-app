#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bounded external-storage readiness for the owned hosted Android QA guest.

The caller verifies the disposable AVD/isolated ADB identity before any guest
write. No device discovery, credential access, product commands, media sourcing,
transfer retries or actual runtime claims here. Only fixed synthetic filenames.
"""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import time
import wave

DOWNLOAD = '/sdcard/Download'
PROBE = DOWNLOAD + '/.ocf-guided-qa-writable-v1'
PROBE_BYTES = b'OCF_GUIDED_QA_WRITABLE_V1'
FIXTURES = ('ocf-qa-bed.wav', 'ocf-qa-narration.wav', 'ocf-qa-ambience.wav')
# Keep only exact matched safe failure phrases, never arbitrary subprocess
# output, full host paths, URLs, keys or UI contents in public QA evidence.
ERRORS = (
    ('device-offline', r'\bdevice offline\b'),
    ('not-connected', r'\b(?:no devices/emulators found|device not found|device \'emulator-5568\' not found|cannot connect to daemon|connection refused)\b'),
    ('missing-path', r'\b(?:no such file or directory|not a directory)\b'),
    ('permission-denied', r'\b(?:permission denied|operation not permitted)\b'),
    ('read-only', r'\bread-only file system\b'),
    ('no-space', r'\bno space left on device\b'),
    ('storage-unavailable', r'\b(?:transport endpoint is not connected|device or resource busy|input/output error|stale file handle)\b'),
    ('protocol-error', r'\b(?:protocol fault|protocol error|connection reset by peer|closed|broken pipe)\b'),
    ('remote-create-failed', r"\bremote couldn.t create file\b"),
    ('copy-failed', r'\bfailed to copy\b'),
    ('unknown-command', r'\b(?:unknown command|not found)\b'),
)
SAFE_OPERATIONS = {'devices','emu','shell','exec-out','push','install'}
SAFE_SHELL = {'getprop','am','cmd','sm','readlink','test','mkdir','rm','stat','input','svc','wm','dumpsys','uiautomator','cat'}


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def as_bytes(raw):
    if raw is None:
        return b''
    return raw if isinstance(raw, bytes) else raw.encode('utf-8','replace')


def operation(args):
    # Fixed ADB subcommand labels only; don't record argv or host paths.
    words = list(args[1:])
    if words[:2] == ['-P','5049']:
        words = words[2:]
    if words[:2] == ['-s','emulator-5568']:
        words = words[2:]
    verb = words[0] if words else ''
    if verb not in SAFE_OPERATIONS:
        return 'adb-other'
    if verb=='shell' and len(words)>1:
        label=words[1]
        return 'shell-'+(label if label in SAFE_SHELL else 'fixed-probe')
    return verb


def diagnostic(args, returncode, stdout, stderr, *, timed_out=False):
    stdout, stderr = as_bytes(stdout), as_bytes(stderr)
    text=(stderr[:8192]+b'\n'+stdout[:8192]).decode('utf-8','replace')
    matches=[]
    for name, pattern in ERRORS:
        match=re.search(pattern,text,re.IGNORECASE)
        if match:
            # The match is a fixed known diagnostic phrase, not a raw line.
            matches.append((name,match.group(0)))
    category='timeout' if timed_out else matches[0][0] if matches else 'exit-nonzero'
    return {'operation':operation(args),'returncode':returncode,'category':category,
            'safe_phrases':[match for _,match in matches],
            'stderr_bytes':len(stderr),'stderr_sha256':digest(stderr),
            'stdout_bytes':len(stdout),'stdout_sha256':digest(stdout)}


class CommandFailure(subprocess.SubprocessError):
    def __init__(self, row):
        self.row=row
        super().__init__(f"ADB {row['operation']} failed ({row['category']}, exit={row['returncode']}): {', '.join(row['safe_phrases']) or 'no whitelisted diagnostic phrase'}")


def record_error(evidence, row):
    path=evidence/'adb-errors.json'
    previous=json.loads(path.read_bytes()) if path.exists() else []
    # Ring retains the last 64 bounded failures, including terminal transfer
    # failure; do not let expected UI/readiness polls grow an artifact forever.
    path.write_text(json.dumps((previous+[row])[-64:],sort_keys=True,indent=2)+'\n')


def checked_run(args, timeout, evidence, *, runner=subprocess.run):
    try:
        r=runner(args,check=False,capture_output=True,timeout=timeout)
    except subprocess.TimeoutExpired as exc:
        row=diagnostic(args,None,exc.stdout,exc.stderr,timed_out=True)
        record_error(evidence,row)
        raise CommandFailure(row) from None
    if r.returncode:
        row=diagnostic(args,r.returncode,r.stdout,r.stderr)
        # A fixed shell test's ordinary false result is an observation,
        # not an ADB error. The caller still distinguishes it from failures.
        if not (row['operation']=='shell-test' and row['returncode']==1 and row['stderr_bytes']==row['stdout_bytes']==0):
            record_error(evidence,row)
        raise CommandFailure(row)
    return r.stdout


def ready_volume(raw):
    # Android API35 VolumeInfo.isPrimaryEmulatedForUser uses the exact
    # ID_EMULATED_INTERNAL + ';' + userId identity. Other users, legacy
    # ambiguous IDs and public/private volumes cannot qualify Download.
    rows=[line.split() for line in raw.decode('utf-8','replace').splitlines()]
    return any(len(row)==3 and row[0]=='emulated;0' and row[1]=='mounted' for row in rows)


def wait_external_storage(shell, adb, own, evidence, *, seconds=35, clock=time.monotonic, sleep=time.sleep):
    """Poll only observable boot/user/mount readiness; no transfer retry."""
    start=clock(); end=start+seconds; attempts=0; mkdir_attempted=False; stable_since=None
    state={'boot_completed':False,'current_user_zero':False,'user_unlocked':False,
           'primary_emulated_mounted':False,'primary_alias_verified':False,
           'primary_writable':False,'download_path_verified':False,'download_writable':False,'probe_readback':False,'probe_removed':False}
    out=evidence/'external-storage-readiness.json'

    def observe():
        out.write_text(json.dumps({'schema':1,'directory':DOWNLOAD,'attempts':attempts,
            'elapsed_ms':round((clock()-start)*1000),'state':state,'qualified':all(state.values()),
            'installed_runtime_verified':False},sort_keys=True,indent=2)+'\n')

    def call(fn,*args):
        remaining=end-clock()
        if remaining<=0:
            raise TimeoutError('Bounded external storage readiness deadline expired')
        return fn(*args,timeout=min(5,remaining))

    def test(*args):
        try:
            call(shell,'test',*args)
            return True
        except CommandFailure as exc:
            if exc.row['returncode']==1 and exc.row['stderr_bytes']==0 and exc.row['stdout_bytes']==0:
                return False  # exact boolean test result, never swallow an ADB error
            raise

    try:
        call(own)
        while clock()<end:
            attempts+=1
            # Reset later state for a coherent fresh observation; no stale
            # mounted/unlocked flags may qualify a new observation.
            for key in state: state[key]=False
            state['boot_completed']=call(shell,'getprop','sys.boot_completed').strip()==b'1'
            user=call(shell,'am','get-current-user').strip()
            if user!=b'0':
                raise AssertionError('Disposable guest current user is not owner user 0')
            state['current_user_zero']=True
            # Android 15's ActivityManagerShellCommand exposes
            # get-started-user-state. The UserManager shell command
            # is-user-unlocked is not implemented in this API35 image.
            # Require the exact RUNNING_UNLOCKED state; do not accept
            # a generic boot-completed flag or an unknown result.
            started=call(shell,'am','get-started-user-state','0').strip()
            if started not in (b'BOOTING', b'RUNNING_LOCKED', b'RUNNING_UNLOCKING',
                               b'RUNNING_UNLOCKED', b'STOPPING', b'SHUTDOWN',
                               b'User is not started: 0'):
                raise AssertionError('Unexpected started-user-state response')
            state['user_unlocked']=started==b'RUNNING_UNLOCKED'
            state['primary_emulated_mounted']=ready_volume(call(shell,'sm','list-volumes','all'))
            if all(state[key] for key in ('boot_completed','current_user_zero','user_unlocked','primary_emulated_mounted')):
                if test('-d','/sdcard') and test('-d','/storage/emulated/0'):
                    # Compare exact canonical current-user paths. Never create
                    # a local substitute /sdcard before its mount exists.
                    alias=call(shell,'readlink','-f','/sdcard').strip()
                    primary=call(shell,'readlink','-f','/storage/emulated/0').strip()
                    if alias!=primary or alias not in (b'/storage/emulated/0',b'/mnt/user/0/primary'):
                        raise AssertionError('Unexpected or redirected primary storage alias')
                    state['primary_alias_verified']=True
                    state['primary_writable']=test('-w','/sdcard')
                if state['primary_writable']:
                    # The API35 hosted guest may report mounted/unlocked and
                    # test -w before MediaProvider's FUSE database is ready
                    # (observed checking → mounted and missing LevelDB setup
                    # immediately before the first probe on 35ada). Require
                    # three continuous seconds of coherent read-only readiness
                    # before the single mkdir/write. Never retry a failed write.
                    if stable_since is None: stable_since=clock()
                else:
                    stable_since=None
                if state['primary_writable'] and clock()-stable_since>=3:
                    # A single mkdir only after verified primary mount and
                    # ownership; any actual mkdir/transfer failure is terminal.
                    call(own)
                    if not test('-d',DOWNLOAD):
                        if mkdir_attempted: raise AssertionError('Created Download directory did not remain present')
                        mkdir_attempted=True
                        call(shell,'mkdir','-p',DOWNLOAD)
                    if test('-d',DOWNLOAD):
                        resolved=call(shell,'readlink','-f',DOWNLOAD).strip()
                        if resolved!=primary+b'/Download':
                            raise AssertionError('Unexpected or redirected Download directory')
                        state['download_path_verified']=True
                        state['download_writable']=test('-w',DOWNLOAD)
                    if state['download_writable']:
                        if test('-e',PROBE) or test('-L',PROBE):
                            raise AssertionError('Unexpected existing synthetic readiness probe')
                        try:
                            # Static shell expression, exact file on the proven
                            # guest, no external interpolation or file picker bypass.
                            call(shell,"printf '%s' OCF_GUIDED_QA_WRITABLE_V1 > /sdcard/Download/.ocf-guided-qa-writable-v1")
                            received=call(adb,'exec-out','cat',PROBE)
                            if received!=PROBE_BYTES:
                                raise AssertionError('External storage probe byte readback differs')
                            state['probe_readback']=True
                        except Exception:
                            # Preserve the original write/read error; a bounded
                            # cleanup error is separately recorded by checked_run.
                            try: call(shell,'rm','-f',PROBE)
                            except Exception: pass
                            raise
                        # A cleanup failure after a successful probe remains
                        # terminal, even if the guest will also be destroyed.
                        call(shell,'rm','-f',PROBE)
                        state['probe_removed']=not test('-e',PROBE) and not test('-L',PROBE)
                        if not state['probe_removed']:
                            raise AssertionError('Owned readiness probe cleanup not verified')
                        observe()
                        if all(state.values()):
                            print('Verified disposable user 0 primary Download writable/readback',flush=True)
                            return
            if not state['primary_writable']:stable_since=None
            observe()
            remaining=end-clock()
            if remaining>0: sleep(min(.5,remaining))
        raise TimeoutError('External storage readiness not proven within bounded deadline')
    except Exception:
        observe()
        raise


def push_verified_fixture(p, shell, adb, own):
    """One push of one exact 4-second independent test WAV, then byte readback."""
    if p.name not in FIXTURES or not p.is_file() or p.is_symlink():
        raise ValueError('Unexpected synthetic audio fixture path')
    with wave.open(str(p),'rb') as w:
        if (w.getnchannels(),w.getsampwidth(),w.getframerate(),w.getnframes(),w.getcomptype())!=(2,2,48000,192000,'NONE'):
            raise ValueError('Unexpected synthetic PCM audio parameters')
    raw=p.read_bytes()
    if len(raw)!=44+192000*4:
        raise ValueError('Unexpected exact synthetic PCM byte length')
    destination=DOWNLOAD+'/'+p.name
    own(timeout=10)
    if shell('am','get-current-user').strip()!=b'0' or shell('am','get-started-user-state','0').strip()!=b'RUNNING_UNLOCKED':
        raise AssertionError('Disposable guest owner storage no longer unlocked')
    resolved=shell('readlink','-f',DOWNLOAD).strip()
    if resolved not in (b'/storage/emulated/0/Download',b'/mnt/user/0/primary/Download'):
        raise AssertionError('Download directory no longer owned by disposable user 0')
    for flag in ('-e','-L'):
        try:
            shell('test',flag,destination)
        except CommandFailure as exc:
            if not (exc.row['returncode']==1 and exc.row['stderr_bytes']==0 and exc.row['stdout_bytes']==0):
                raise
        else:
            raise AssertionError('Refusing to overwrite existing guest synthetic audio: '+p.name)
    adb('push',str(p),destination)  # No retry; preserve classified exact failure.
    shell('test','-f',destination)
    if shell('readlink','-f',destination).strip()!=resolved+b'/'+p.name.encode():
        raise AssertionError('Pushed synthetic file canonical path differs: '+p.name)
    size=shell('stat','-c','%s',destination).strip()
    if size!=str(len(raw)).encode():
        raise AssertionError('Pushed synthetic file size differs: '+p.name)
    received=adb('exec-out','cat',destination)
    if received!=raw:
        raise AssertionError('Pushed synthetic file bytes differ: '+p.name)
    return {'name':p.name,'guest_path':destination,'bytes':len(raw),'sha256':digest(raw),
            'frames':192000,'sample_rate':48000,'channels':2,'guest_readback_verified':True}
