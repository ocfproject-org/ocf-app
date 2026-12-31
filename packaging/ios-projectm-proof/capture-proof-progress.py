#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read only the owned disposable Simulator's fixed proof progress file.

A checkpoint is diagnostic, never actual native or release admission. Missing,
invalid, stale or redirected data produce a bounded unknown witness, without
copying arbitrary paths, logs, media or raw contents.
"""
import argparse
import json
from pathlib import Path
import re
import stat
from catalog_sample import order, valid_checkpoint

NAME='ocf-ios-projectm-proof-progress-v1.json'
STAGES={'dart-entry','binding-ready','test-entry','capability-probe','capability-ready',
  'library-open','library-ready','cache-reopen','cache-ready','first-fixture',
  'app-main','app-main-returned','startup-ready','playback-start','playback-ready',
  'consent-decline','consent-accept','pack-wait','pack-ready','texture-pcm','pixel-ready',
  'gallery','gallery-ready','source-modes','visual-pause-resume','fullscreen',
  'fullscreen-ready','audio-pause-resume','native-ui-complete','catalog-open','catalog',
  'catalog-complete','second-playback','cache-remove','redownload','first-receipt',
  'cold-check','cold-corrupt-write','cold-receipt','corrupt-check','corrupt-receipt'}
EARLY={'dart-entry','binding-ready','test-entry','capability-probe','capability-ready','library-open'}
COMMON=EARLY|{'library-ready','cache-reopen','cache-ready'}
PHASES={'before','select','pcm','frame','complete'}
TIMING_CAPS={'selection':552,'pcm':4416,'frame':1656,'selectionState':552}
TIMING_BOUNDS_US=(10000,100000,500000,1000000,2000000,5000000)


def validate_timing(timing,elapsed_ms,mode):
    if type(timing) is not dict or set(timing)!=set(TIMING_CAPS):raise ValueError('timing phase')
    total=0
    for phase,cap in TIMING_CAPS.items():
        row=timing[phase]
        if type(row) is not list or len(row)!=9 or any(type(v) is not int or v<0 for v in row):raise ValueError('timing shape')
        count,micros,*bins=row
        if count>cap or sum(bins)!=count or mode!='first' and count:raise ValueError('timing count')
        lower=sum(n*bound for n,bound in zip(bins,(0,)+TIMING_BOUNDS_US))
        upper=sum(n*(bound-1) for n,bound in zip(bins,TIMING_BOUNDS_US))
        if micros<lower or not bins[-1] and micros>upper:raise ValueError('timing total')
        total+=micros
    if total>(elapsed_ms+1)*1000:raise ValueError('timing elapsed')



def unique(pairs):
    row={}
    for key,value in pairs:
        if key in row:raise ValueError('duplicate member')
        row[key]=value
    return row


def validate(row,source,phase,*,continuous_intel=False,catalog_scope='exhaustive'):
    if continuous_intel and (phase!='first' or catalog_scope!='exhaustive'):raise ValueError('long budget exhaustive first phase only')
    keys={'schema','source','mode','stage','step','elapsedMs','ordinal','accepted','catalogPhase','runtimeQualified','catalogTiming'}
    if catalog_scope=='representative':keys.add('catalogScope')
    if type(row) is not dict or set(row)!=keys or (catalog_scope=='representative' and row.get('catalogScope')!='representative') or type(row['schema']) is not int or row['schema']!=2 or row['source']!=source or row['runtimeQualified'] is not False:
        raise ValueError('wrong scope')
    stage=row['stage']; mode=row['mode']
    if stage not in STAGES or not (mode==phase or mode=='unknown' and stage in EARLY):raise ValueError('wrong phase')
    if stage not in COMMON:
        if phase=='cold' and not stage.startswith('cold-') or phase=='corrupt' and not stage.startswith('corrupt-') or phase=='first' and stage.startswith(('cold-','corrupt-')):
            raise ValueError('wrong route')
    if type(row['step']) is not int or not 1<=row['step']<=4096 or type(row['elapsedMs']) is not int or not 0<=row['elapsedMs']<=(5520000 if continuous_intel else 3600000):
        raise ValueError('invalid counter')
    validate_timing(row['catalogTiming'],row['elapsedMs'],mode)
    o,a,c=row['ordinal'],row['accepted'],row['catalogPhase']
    if stage=='catalog':
        if not valid_checkpoint(o,a,c,catalog_scope):
            raise ValueError('invalid catalog checkpoint')
    elif o is not None or a is not None or c is not None:raise ValueError('unexpected catalog data')
    # At the existing persisted checkpoints every completed call is known.
    # Failed/in-flight calls after the last write do not enter this snapshot.
    expected={key:0 for key in TIMING_CAPS}
    if stage=='catalog':
        expected={'selection':a,'pcm':a*8,'frame':a*3,'selectionState':a}
        if c in ('select','pcm','frame'):expected['frame']+=1
        if c in ('pcm','frame'):
            expected['selection']+=1;expected['selectionState']+=1;expected['frame']+=1
        if c=='frame':expected['pcm']+=8
    elif stage in {'catalog-complete','second-playback','cache-remove','redownload','first-receipt'}:
        expected={'selection':len(order(catalog_scope)),'pcm':len(order(catalog_scope))*8,
                  'frame':len(order(catalog_scope))*3,'selectionState':len(order(catalog_scope))}
    if any(row['catalogTiming'][k][0]!=v for k,v in expected.items()):raise ValueError('timing checkpoint counts')
    return row


def capture(container,source,phase,exitcode,*,continuous_intel=False,catalog_scope='exhaustive'):
    result={'schema':1,'source':source,'driver_phase':phase,'driver_exit':exitcode,'state':'absent','checkpoint':None,'native_runtime_qualified':False}
    tmp=container/'tmp'; path=tmp/NAME
    # Only this exact disposable tmp entry, never arbitrary tree traversal or
    # copying a symlink. The caller owns/verifies the Simulator container.
    if not container.is_dir() or container.is_symlink() or tmp.is_symlink() or not tmp.is_dir() or path.is_symlink():
        result['state']='invalid' if container.is_symlink() or tmp.is_symlink() or path.is_symlink() else 'absent';return result
    if not path.exists():return result
    if not stat.S_ISREG(path.stat().st_mode) or not path.resolve().is_relative_to(container.resolve()):
        result['state']='invalid';return result
    try:
        if not 0<path.stat().st_size<=2048:raise ValueError('bounds')
        with path.open('rb') as f: raw=f.read(2049)
        if len(raw)>2048:raise ValueError('bounds')
        row=validate(json.loads(raw,object_pairs_hook=unique),source,phase,continuous_intel=continuous_intel,catalog_scope=catalog_scope)
        result.update(state='verified-diagnostic',checkpoint=row)
    except (ValueError,TypeError,KeyError,OSError):result['state']='invalid'
    # Remove only this owned regular diagnostic before the next disposable
    # launch. No user data or other container entry is modified.
    if exitcode==0:
        path.unlink()
    return result


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--container',type=Path,required=True);p.add_argument('--source',required=True)
    p.add_argument('--phase',choices=('first','cold','corrupt'),required=True);p.add_argument('--driver-exit',type=int,required=True)
    p.add_argument('--output',type=Path,required=True);p.add_argument('--budget',choices=('standard','continuous-intel'),default='standard')
    p.add_argument('--catalog-scope',choices=('representative','exhaustive'),default='exhaustive');a=p.parse_args()
    long_budget=a.budget=='continuous-intel'
    if long_budget and (a.phase!='first' or a.catalog_scope!='exhaustive'):p.error('long budget exhaustive first phase only')
    if not re.fullmatch(r'[0-9a-f]{40}',a.source) or not 0<=a.driver_exit<=255:p.error('invalid exact proof arguments')
    result=capture(a.container,a.source,a.phase,a.driver_exit,continuous_intel=long_budget,catalog_scope=a.catalog_scope)
    with a.output.open('x') as f:json.dump(result,f,sort_keys=True,indent=2);f.write('\n')
    print('OCF app progress witness: '+json.dumps(result,sort_keys=True))
    # A successful driver must also leave its exact final-stage diagnostic;
    # missing/stale/invalid evidence is held, never a product acceptance.
    if a.driver_exit==0 and (result['state']!='verified-diagnostic' or
            result['checkpoint']['stage']!=a.phase+'-receipt'):
        raise SystemExit('Successful driver missing exact final progress witness; qualification held')

if __name__=='__main__':main()
