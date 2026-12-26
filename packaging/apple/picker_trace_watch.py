#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# Host watcher attaches only to the exact disposable installed Simulator
# executable verified by process path. Raw LLDB console remains scratch;
# only fixed-form marker/count lines may be emitted to CI.
from pathlib import Path
import ctypes,hashlib,os,re,subprocess,sys,time

udid,expected_sha,script,out=sys.argv[1:]
assert re.fullmatch(r'[0-9a-f]{64}',expected_sha)
script=os.path.realpath(script); out=Path(out)
markers=out/'selector-markers'; raw=out/'selector-raw.log'
lib=ctypes.CDLL('/usr/lib/libproc.dylib')
lib.proc_pidpath.argtypes=[ctypes.c_int,ctypes.c_void_p,ctypes.c_uint32]
lib.proc_pidpath.restype=ctypes.c_int

def exact_pid():
    try:
        rows=subprocess.check_output(['xcrun','simctl','spawn',udid,'launchctl','list'],text=True,stderr=subprocess.DEVNULL,timeout=10).splitlines()
    except (subprocess.SubprocessError,OSError):return None
    matches=[]
    for row in rows:
        fields=row.split(maxsplit=2)
        if len(fields)!=3 or not fields[0].isdigit() or not re.match(r'^UIKitApplication:org\.ocfproject\.ocfPreview(?:\[|$)',fields[2]):continue
        pid=int(fields[0]); buf=ctypes.create_string_buffer(4096)
        if lib.proc_pidpath(pid,buf,ctypes.sizeof(buf))<=0:continue
        # XCTest may reinstall the same bundle at a new simulator container
        # path. Query only the exact bundle and independently pin its normal
        # installed executable digest before checking this process's path.
        try:
            container=subprocess.check_output(['xcrun','simctl','get_app_container',udid,'org.ocfproject.ocfPreview','app'],text=True,stderr=subprocess.DEVNULL,timeout=10).strip()
            expected=os.path.realpath(os.path.join(container,'Runner'))
            if os.path.realpath(os.fsdecode(buf.value))!=expected:continue
            with open(expected,'rb') as file:
                digest=hashlib.sha256()
                for block in iter(lambda:file.read(128*1024),b''):digest.update(block)
                if digest.hexdigest()!=expected_sha:continue
        except (subprocess.SubprocessError,OSError):continue
        matches.append(pid)
    return matches[0] if len(matches)==1 else None

end=time.monotonic()+240; pid=None
while time.monotonic()<end and pid is None:
    pid=exact_pid()
    if pid is None:time.sleep(1)
if pid is None:
    print('OCF_TRACE_EXACT_PID_NOT_OBSERVED',flush=True);raise SystemExit(0)
print('OCF_TRACE_EXACT_PROCESS_VERIFIED',flush=True)
env=os.environ.copy();env.update(OCF_TRACE_MARKER_PATH=str(markers),OCF_TRACE_PID=str(pid))
# Never print raw debugger console or source/addresses/argument contents.
with raw.open('wb') as handle:
    try:
        done=subprocess.run(['xcrun','lldb','--no-lldbinit','--batch','--attach-pid',str(pid),
            '-o',f'command script import "{script}"','-o','script picker_selector_trace.install(lldb.debugger)',
            '-o','continue','-o','quit'],env=env,stdout=handle,stderr=subprocess.STDOUT,timeout=300)
        print('OCF_TRACE_DEBUGGER_EXIT',done.returncode,flush=True)
    except subprocess.TimeoutExpired:print('OCF_TRACE_DEBUGGER_TIMED_OUT',flush=True)
# Explicit attach denial evidence is safe, but no underlying log is exposed.
raw_text=raw.read_text(errors='replace').lower()
if 'not allowed to attach' in raw_text or 'attach failed' in raw_text or 'operation not permitted' in raw_text or 'permission denied' in raw_text:
    print('OCF_TRACE_ATTACH_DENIED',flush=True)
if markers.is_file():
    for row in markers.read_text().splitlines():
        if re.fullmatch(r'OCF_TRACE_[A-Z0-9_]+',row):print(row,flush=True)
else:print('OCF_TRACE_NO_MARKERS',flush=True)
