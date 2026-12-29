#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Stage the exact native resource projection ONLY into a fresh unsigned
OCFTVProduct development application. No signing, distribution, or installer.
"""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import shutil

def digest(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def stage(payload, app):
    if app.name!='OCFTVProduct.app' or app.is_symlink() or (app/'_CodeSignature').exists() or (app/'embedded.mobileprovision').exists():
        raise ValueError('only a fresh unsigned native development application is allowed')
    if plistlib.loads((app/'Info.plist').read_bytes()).get('CFBundleIdentifier')!='org.ocfproject.ocf.tvos.development':
        raise ValueError('development identity mismatch')
    if {p.name for p in payload.iterdir()}!={'Manifest.json','seated.bin','standing.bin','supine.bin'} or any(p.is_symlink() or not p.is_file() for p in payload.iterdir()):
        raise ValueError('unexpected native payload membership')
    if digest(payload/'Manifest.json')!='3a2759f35fbf42d038e67d44ec3ab28f13ed4e5690d142e8874a6fbddf3c6874':
        raise ValueError('manifest mismatch')
    index=json.loads((payload/'Manifest.json').read_bytes()); dest=app/'GuidedNative'
    if dest.exists(): raise ValueError('refuse replacing an existing staged resource')
    for name, row in index['poses'].items():
        p=payload/(name+'.bin')
        if p.stat().st_size!=row['bufferBytes'] or digest(p)!=row['bufferSha']: raise ValueError('mesh mismatch')
    shutil.copytree(payload,dest)
    if any(digest(p)!=digest(dest/p.name) for p in payload.iterdir()): raise ValueError('copy mismatch')
    print('Verified exact native guided payload staged into unsigned development bundle only')

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--payload',required=True,type=Path);ap.add_argument('--app',required=True,type=Path);a=ap.parse_args();stage(a.payload.absolute(),a.app.absolute())
