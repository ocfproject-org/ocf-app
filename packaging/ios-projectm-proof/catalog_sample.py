#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Scope native catalog work; independently audit the entire pinned visual pack.

Representative receipts are deliberately not exhaustive or release evidence.
Only the exact original native route can report an actual selected frame.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import zipfile

from catalog_shard_host import PACKS, archive_names, manifest_digest, require, read_json

HERE = Path(__file__).resolve().parent
PLAN = json.loads((HERE/'catalog-sample-plan.json').read_text())
PRESETS, TEXTURES = 552, 67
SAMPLE = tuple(row['ordinal'] for row in PLAN['samples'])
SCOPES = ('representative','exhaustive')
assert len(SAMPLE)==21 and SAMPLE==tuple(sorted(set(SAMPLE))) and SAMPLE[0]==0 and SAMPLE[-1]==551


def order(scope):
    require(scope in SCOPES,'unknown catalog scope')
    return tuple(range(PRESETS)) if scope=='exhaustive' else SAMPLE


def valid_checkpoint(ordinal, accepted, phase, scope):
    selected=order(scope)
    if type(ordinal) is not int or type(accepted) is not int or phase not in ('before','select','pcm','frame','complete'):
        return False
    return (phase=='complete' and accepted==len(selected) and ordinal==selected[-1]
            or phase=='before' and ordinal==-1 and accepted==0
            or phase!='complete' and 0<=accepted<len(selected) and ordinal==selected[accepted])


def renderer_input(path):
    """Conservative input boundary; ordinary screen text/layout is not native code."""
    path=path.lower()
    return (path.startswith(('ios/runner/ocfprojectm','ios/runner/ocforiginalpack',
            'native/','ios/flutter/','ios/runner.xcodeproj/','ios/runner/ocforiginalmotion',
            'packaging/ios-projectm-proof/prepare-','packaging/ios-projectm-proof/cmakelists',
            'assets/visualizer/','assets/presets/','assets/milkdrop/'))
            or path in {'ios/runner/appdelegate.swift','lib/labs_projectm_session.dart',
                        'lib/labs_measured_stereo.dart','lib/labs_projectm_viewer.dart','packaging/build-ios-projectm-proof.sh',
                        'packaging/build-apple-audio.sh','pubspec.yaml','pubspec.lock'}
            or bool(re.search(r'(?:projectm|milkdrop|preset.*pack|texture.*pack).*(?:\.zip|\.json|\.lock|\.swift|\.mm|\.cpp|\.h)$',path)
                    and not path.startswith(('test/','packaging/ios-projectm-proof/catalog-sample-plan.json'))))


def choose_scope(paths, explicit=False):
    return 'exhaustive' if explicit or any(renderer_input(p) for p in paths) else 'representative'


def git_scope(repo, source, base, explicit=False):
    for token in (source,base):require(re.fullmatch('[0-9a-f]{40}',token) is not None,'invalid exact revision')
    def git(*args):return subprocess.check_output(['git','--no-replace-objects','-C',str(repo),*args],stderr=subprocess.DEVNULL)
    require(git('rev-parse','HEAD').decode().strip()==source,'wrong head')
    require(git('rev-parse',base+'^{commit}').decode().strip()==base,'wrong base')
    # --no-renames includes both deletion and addition; no special filename is interpreted as a switch.
    raw=git('diff','--no-ext-diff','--no-renames','--name-only','-z',base,source,'--')
    return choose_scope([p.decode('utf-8','strict') for p in raw.split(b'\0') if p],explicit)


def inspect_cache(active):
    """Exact ZIP bytes, all pinned names, full member CRC/hash reads, no extraction."""
    active=Path(active)
    require(active.is_dir() and not active.is_symlink(),'missing pinned pack directory')
    members=[]
    for filename,size,expected_sha,prefix,count,extensions in PACKS:
        path=active/filename
        names=archive_names(path,size,expected_sha,prefix,count,extensions)
        # The exact originals have ASCII filenames; Python order is therefore
        # identical to Swift String.sorted(). Not an assumption for new packs.
        require(all(n.isascii() for n in names),'new pack name order requires review')
        records={};total=0
        with zipfile.ZipFile(path) as z:
            for name in names:
                info=z.getinfo(prefix+name)
                limit=(128<<10) if count==PRESETS else (4<<20)
                require(0<info.file_size<=limit and 0<info.compress_size<=4<<20,'member size')
                total+=info.file_size;require(total<=16<<20,'pack expansion budget')
                data=z.read(info)  # zipfile verifies member CRC on complete read.
                require(len(data)==info.file_size,'member size drift')
                records[name]=hashlib.sha256(data).hexdigest()
        members.append(records)
    presets,textures=members
    names=sorted(presets)
    require(manifest_digest(names)==PLAN['manifestSha'],'canonical pack names drift')
    for sample in PLAN['samples']:
        require(names[sample['ordinal']]==sample['name'] and presets[sample['name']]==sample['sha256'],'sample source drift')
        require(set(sample['matchingTextureStems']) <= {Path(name).stem.lower() for name in textures},'sample texture drift')
    return {'schema':1,'scope':'static-inventory-only','presetPackSha':PLAN['presetPackSha'],
            'texturePackSha':PLAN['texturePackSha'],'manifestSha':PLAN['manifestSha'],
            'presets':len(presets),'textures':len(textures),
            'presetInventorySha':hashlib.sha256(json.dumps(presets,sort_keys=True,separators=(',',':')).encode()).hexdigest(),
            'textureInventorySha':hashlib.sha256(json.dumps(textures,sort_keys=True,separators=(',',':')).encode()).hexdigest(),
            'runtimeQualified':False,'allPresetsRendered':False,'releaseAdmitted':False}


def verify_receipt(row,phase,scope):
    selected=order(scope)
    expected={
        'first': {'stage':'first','nativeUI':True,'consent':True,'sources':5,
                  'presetsRendered':len(selected),'catalogScope':scope,'catalogOrdinals':list(selected),
                  'allPresetsRendered':scope=='exhaustive','presetsAvailable':PRESETS,'texturesAvailable':TEXTURES,
                  'preservedPlayback':True,'removeRedownload':True},
        'cold': {'stage':'cold','presets':PRESETS,'textures':TEXTURES,'downloadStarts':0,'settingsPreserved':True},
        'corrupt': {'stage':'corrupt','rejected':True,'downloadStarts':0,'consentRetained':True},
    }
    require(phase in expected and json.dumps(row,sort_keys=True)==json.dumps(expected[phase],sort_keys=True),'exact scoped native product receipt')


def main():
    parser=argparse.ArgumentParser(description=__doc__); p=parser.add_subparsers(dest='action',required=True)
    q=p.add_parser('scope');q.add_argument('repo',type=Path);q.add_argument('source');q.add_argument('base');q.add_argument('--explicit',choices=('true','false'),default='false')
    q=p.add_parser('ordinals');q.add_argument('scope',choices=SCOPES)
    q=p.add_parser('verify-receipt');q.add_argument('phase',choices=('first','cold','corrupt'));q.add_argument('scope',choices=SCOPES);q.add_argument('path',type=Path);q.add_argument('--output',type=Path,required=True)
    q=p.add_parser('verify-cache');q.add_argument('container',type=Path);q.add_argument('output',type=Path)
    a=parser.parse_args()
    if a.action=='scope':print(git_scope(a.repo,a.source,a.base,a.explicit=='true'))
    elif a.action=='ordinals':print(','.join(map(str,order(a.scope))))
    elif a.action=='verify-receipt':
        row=read_json(a.path,8192);verify_receipt(row,a.phase,a.scope)
        with a.output.open('x') as f:json.dump({'schema':1,'catalogScope':a.scope,'productRouteObservation':row,'runtimeQualified':False,'releaseAdmitted':False},f,sort_keys=True,indent=2);f.write('\n')
        print(f'Exact {a.phase} {a.scope} Simulator route receipt passed.')
    else:
        active=a.container/'Library/Application Support/ocf-visualizer-pack/.milkdrop-active-v1'
        require(active.resolve().is_relative_to(a.container.resolve()),'foreign pack directory')
        row=inspect_cache(active)
        with a.output.open('x') as f:json.dump(row,f,sort_keys=True,indent=2);f.write('\n')
        print('Independent static pinned cache inventory: all 552 preset and 67 texture member hashes verified; not native rendering.')


if __name__=='__main__':main()
