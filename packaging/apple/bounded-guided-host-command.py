#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Fixed stage bounds for one actual disposable Apple host proof phase."""
import argparse
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time

BOUNDS={'swift-contract':180,'list-runtimes':60,'list-types':60,'create':60,'boot':60,
        'boot-ready':300,'archive':180,'dependencies':300,'analyze':300,'build':1500,
        'install':180,'installed-container':60,'launch':90,'terminate':60,'uninstall':60,
        'shutdown':60,'delete':60,'native-log':30}
OUTPUT={'list-runtimes','list-types','create','installed-container','native-log'}
STAGES=set(BOUNDS)|{'driver'}
STATES={'start','pass','fail','timeout'}


def record(path,phase,operation,state,elapsed=None,*,env=os.environ):
    if path is None:return
    source=env['EXPECTED_HEAD']; run=env['GITHUB_RUN_ID']; attempt=env['GITHUB_RUN_ATTEMPT']; platform=env['PLATFORM']
    if (not re.fullmatch(r'[0-9a-f]{40}',source) or not re.fullmatch(r'[1-9][0-9]{0,17}',run)
        or attempt!='1' or platform not in ('ios','macos') or phase not in ('unmarked','marked')
        or operation not in STAGES or state not in STATES or
        (elapsed is not None and (type(elapsed) is not int or not 0<=elapsed<=2000000))):
        raise ValueError('Invalid bounded phase diagnostic')
    expected={'schema':1,'source':source,'run':run,'attempt':attempt,'target':platform,'phase':phase,'native_runtime_qualified':False}
    if path.is_symlink():raise ValueError('Unsafe diagnostic path')
    if path.exists():
        if not path.is_file() or not 0<path.stat().st_size<=4096:raise ValueError('Invalid bounded phase diagnostic')
        def unique(pairs):
            row={}
            for key,value in pairs:
                if key in row:raise ValueError('Duplicate diagnostic field')
                row[key]=value
            return row
        row=json.loads(path.read_text(),object_pairs_hook=unique)
        if type(row) is not dict or set(row)!=set(expected)|{'stages'} or any(row[k]!=v for k,v in expected.items()) or type(row['stages']) is not dict or not set(row['stages'])<=STAGES:
            raise ValueError('Diagnostic identity drift')
        for entry in row['stages'].values():
            if type(entry) is not dict or set(entry)!={'state','elapsedMs'} or entry['state'] not in STATES or (entry['elapsedMs'] is not None and (type(entry['elapsedMs']) is not int or not 0<=entry['elapsedMs']<=2000000)):
                raise ValueError('Invalid prior diagnostic stage')
    else:row={**expected,'stages':{}}
    row['stages'][operation]={'state':state,'elapsedMs':elapsed}
    staged=path.with_name(path.name+'.next')
    with staged.open('x',encoding='utf-8') as f:json.dump(row,f,sort_keys=True);f.write('\n')
    staged.replace(path)



def run(phase,operation,log,command,*,output=None,deadline=None,progress=None):
    if phase not in ('unmarked','marked') or operation not in BOUNDS or not command:
        raise ValueError('Invalid fixed host proof phase')
    if (output is not None)!=(operation in OUTPUT):raise ValueError('Unexpected command output routing')
    bound=BOUNDS[operation]
    if deadline is None:deadline=bound
    if not 0<deadline<=bound:raise ValueError('Invalid fixed operation bound')
    started=time.monotonic()
    record(progress,phase,operation,'start')
    print(f'GUIDED_APPLE_PHASE {phase} {operation} start limit={bound}',file=sys.stderr,flush=True)
    with log.open('x',encoding='utf-8') as diagnostics:
        target=output.open('x',encoding='utf-8') if output is not None else diagnostics
        try:
            child=subprocess.Popen(command,stdout=target,stderr=diagnostics,start_new_session=True)
            timed_out=False
            try:status=child.wait(timeout=deadline)
            except subprocess.TimeoutExpired:
                try:os.killpg(child.pid,signal.SIGTERM)
                except ProcessLookupError:pass
                try:child.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    try:os.killpg(child.pid,signal.SIGKILL)
                    except ProcessLookupError:pass
                    child.wait()
                status=124;timed_out=True
        finally:
            if output is not None:target.close()
    elapsed=int((time.monotonic()-started)*1000)
    state='pass' if status==0 else 'timeout' if timed_out else 'fail'
    record(progress,phase,operation,state,elapsed)
    print(f'GUIDED_APPLE_PHASE {phase} {operation} {state} elapsedMs={elapsed}',file=sys.stderr,flush=True)
    if status:
        # Only fixed categorical error counts. No paths, URLs, raw compiler
        # messages, asset contents or command arguments leave private logs.
        categories={'compiler':0,'simulator':0,'dependency':0,'other':0}
        with log.open(encoding='utf-8',errors='replace') as f:
            for line in f:
                if not re.search(r'(?i)\b(error|failed|failure|timed out)\b',line):continue
                key='compiler' if re.search(r'(?i)xcode|compiler|swift|clang|linker',line) else 'simulator' if re.search(r'(?i)simctl|simulator|coresimulator',line) else 'dependency' if re.search(r'(?i)pub|package|dependency',line) else 'other'
                categories[key]=min(999,categories[key]+1)
        print('GUIDED_APPLE_PHASE_ERROR_COUNTS '+' '.join(f'{k}={v}' for k,v in categories.items()),file=sys.stderr,flush=True)
    return status if status>=0 else 128-status


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--phase',choices=('unmarked','marked'),required=True)
    p.add_argument('--operation',choices=sorted(STAGES),required=True);p.add_argument('--log',type=Path)
    p.add_argument('--output',type=Path);p.add_argument('--progress',type=Path);p.add_argument('--checkpoint',choices=sorted(STATES));p.add_argument('command',nargs=argparse.REMAINDER);a=p.parse_args()
    if a.checkpoint is not None:
        if a.operation!='driver' or a.progress is None or a.command or a.log or a.output:p.error('Fixed driver checkpoint only')
        record(a.progress,a.phase,a.operation,a.checkpoint)
        print(f'GUIDED_APPLE_PHASE {a.phase} driver {a.checkpoint}',flush=True)
        return
    if a.log is None or a.operation not in BOUNDS:p.error('Fixed bounded command required')
    raise SystemExit(run(a.phase,a.operation,a.log,a.command[1:] if a.command and a.command[0]=='--' else a.command,output=a.output,progress=a.progress))

if __name__=='__main__':main()
