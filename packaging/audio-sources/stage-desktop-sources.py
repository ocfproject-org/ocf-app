#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify exact native SDK bridge bytes and notices before enabling ordinary desktop Sources packaging."""
import argparse,hashlib,json,os,re,shutil,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
PINS={'sdk':'c9b4bb1648595a27a566f0854694332bca58dd78','vcpkg':'9e593bb18ea69cc5095e012465dcd675a822ed0d'}
LIB={'windows-x64':'ocf_desktop_audio_sources.dll','linux-x64':'libocf_desktop_audio_sources.so'}
def require(value):
    if not value:raise ValueError('Native Sources bridge receipt/source mismatch')
def digest(path):
    require(path.is_file() and not path.is_symlink());return hashlib.sha256(path.read_bytes()).hexdigest()
def verify(prepared,target):
    require(prepared.is_dir() and not prepared.is_symlink());receipt=prepared/'bridge-receipt.json';require(receipt.is_file() and not receipt.is_symlink())
    value=json.loads(receipt.read_text())
    if (ROOT/'.git').exists():source=subprocess.check_output(['git','-C',str(ROOT),'rev-parse','HEAD'],text=True).strip()
    else:
        source=os.environ.get('OCF_DESKTOP_LOCALE_REVISION','');receipt_path=ROOT/'assets/locale-package/receipt.json'
        require(os.environ.get('OCF_DESKTOP_LOCALE_PAYLOAD')=='1' and bool(re.fullmatch('[0-9a-f]{40}',source)) and receipt_path.is_file() and not receipt_path.is_symlink())
        locale=json.loads(receipt_path.read_text());require(locale['app_revision']==source and locale['channel']==('github-linux-deb' if target=='linux-x64' else 'github-windows-preview'))
    require(value['schema']==1 and value['provider']=='mega' and value['target']==target and value['app_source']==source and value['sdk']==PINS['sdk'] and value['vcpkg']==PINS['vcpkg'] and value['library']==LIB[target]);require(value['sha256']==digest(prepared/LIB[target]))
    inputs={f.relative_to(ROOT).as_posix():digest(f) for f in sorted((ROOT/'native/audio_sources').iterdir()) if f.is_file() and f.suffix in ('.h','.cpp','.txt')};require(value['source_files']==inputs)
    notice=prepared/'notices';require(notice.is_dir() and not notice.is_symlink());observed={}
    for f in sorted(notice.rglob('*')):
        require(not f.is_symlink())
        if f.is_file():observed[f.relative_to(notice).as_posix()]=digest(f)
    require(observed==value['notices'] and 'mega-sdk-license.txt' in observed and any(k.startswith('vcpkg/') for k in observed));require({f.name for f in prepared.iterdir()}=={LIB[target],'bridge-receipt.json','notices'})
    return value

def stage(prepared,target,bundle):
    value=verify(prepared,target);require(bundle.is_dir() and not bundle.is_symlink());binary=(bundle/'lib' if target=='linux-x64' else bundle)/LIB[target];notice=bundle/'data'/'ocf_audio_sources_notices';require(not binary.exists() and not binary.is_symlink() and not notice.exists() and not notice.is_symlink());shutil.copyfile(prepared/LIB[target],binary);shutil.copytree(prepared/'notices',notice);shutil.copyfile(prepared/'bridge-receipt.json',notice/'bridge-receipt.json');require(digest(binary)==value['sha256'])

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--prepared',type=Path,required=True);p.add_argument('--target',choices=LIB,required=True);p.add_argument('--bundle',type=Path);a=p.parse_args()
    if a.bundle is None:verify(a.prepared,a.target)
    else:stage(a.prepared,a.target,a.bundle)
    print('Verified exact desktop Sources bridge and dependency notices')
