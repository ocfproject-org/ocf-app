#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Validate exact actual native host witnesses; never admit a release."""
from pathlib import Path
import json
import re
import sys

def require(value, message):
    if not value:
        raise ValueError(message)

def unique(pairs):
    result={}
    for k,v in pairs:
        require(k not in result, 'Duplicate receipt member'); result[k]=v
    return result

def read(path):
    require(path.is_file() and not path.is_symlink() and 0 < path.stat().st_size <= 16384, 'Invalid receipt file')
    return json.loads(path.read_bytes(),object_pairs_hook=unique)

def verify_unmarked(unmarked,platform):
    require(isinstance(unmarked,dict) and set(unmarked)=={'schema','platform','marked','nativeAvailable'} and type(unmarked['schema']) is int and unmarked['schema']==1 and unmarked['platform']==platform and unmarked['marked'] is False and unmarked['nativeAvailable'] is False,'Unmarked capability guard failed')

def verify_marked(marked,platform):
    expected={'schema','platform','marked','nativeAvailable','pixels','privateDesignRestored','ordinaryModuleControls','flutterLifecycle','physicalVerified','distributionAuthorized'}
    require(isinstance(marked,dict) and set(marked)==expected and type(marked['schema']) is int and marked['schema']==1 and marked['platform']==platform,'Unexpected marked receipt')
    require(all(marked[k] is True for k in ('marked','nativeAvailable','privateDesignRestored','ordinaryModuleControls','flutterLifecycle')),'Incomplete native route witness')
    require(marked['physicalVerified'] is False and marked['distributionAuthorized'] is False,'Proof cannot claim physical or distribution admission')
    rows=marked['pixels'];runtime=['stillwater']*4+['stillwater-light-box']*4+['stillwater-paths']*2
    require(isinstance(rows,list) and len(rows)==10,'Expected ten actual native captures')
    for i,row in enumerate(rows):
        require(isinstance(row,dict) and set(row)=={'runtime','width','height','colors','nonDark','opaque','sha256'} and row['runtime']==runtime[i],'Unexpected witness order or fields')
        for key,lo,hi in [('width',16,4096),('height',16,4096),('colors',12,9216),('nonDark',32,9216),('opaque',128,9216)]:
            require(type(row[key]) is int and lo<=row[key]<=hi,'Invalid native pixel statistics')
        require(isinstance(row['sha256'],str) and re.fullmatch(r'[0-9a-f]{64}', row['sha256']) is not None,'Invalid pixel hash')
    require(all(rows[i]['sha256']!=rows[i+1]['sha256'] for i in range(0,10,2)), 'Detailed native scene pixels did not change')

def verify(unmarked, marked, platform, source):
    require(platform in ('ios','macos') and re.fullmatch(r'[0-9a-f]{40}',source),'Invalid target or head')
    verify_unmarked(unmarked,platform)
    verify_marked(marked,platform)
    return {'schema':1,'source':source,'target':platform,'runner_arch':'x86_64' if platform=='ios' else 'arm64',
            'xcode':'26.5','xcode_build':'17F42','sdk':'26.5','flutter':'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
            'unmarked':unmarked,'marked':marked,'native_host_probe_only':True,'physical_verified':False,'distribution_authorized':False}

if __name__=='__main__':
    if len(sys.argv)!=6: raise SystemExit('usage: UNMARKED MARKED PLATFORM SOURCE OUTPUT')
    val=verify(read(Path(sys.argv[1])),read(Path(sys.argv[2])),sys.argv[3],sys.argv[4]);out=Path(sys.argv[5])
    with out.open('x',encoding='utf-8') as f: json.dump(val,f,sort_keys=True,indent=2);f.write('\n')
    print('GUIDED_APPLE_NATIVE_HOST_RECEIPT_PASS; physical/release admission still held')
