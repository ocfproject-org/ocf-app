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
    validate(payload)
    dest=app/'GuidedNative'
    if dest.exists(): raise ValueError('refuse replacing an existing staged resource')
    shutil.copytree(payload,dest)
    if any(digest(p)!=digest(dest/p.name) for p in payload.iterdir()): raise ValueError('copy mismatch')
    print('Verified exact native guided payload staged into unsigned development bundle only')

def validate(payload):
    """Exact shared geometry/cue manifest validator; never copies or modifies a bundle."""
    if payload.is_symlink() or not payload.is_dir():
        raise ValueError('invalid native payload directory')
    if digest(payload/'Manifest.json')!='5ee534e6f045cd56f44d8ae655f6b3a78c8fb5d3b126fdd221755720a3483022':
        raise ValueError('manifest mismatch')
    index=json.loads((payload/'Manifest.json').read_bytes())
    expected={'Manifest.json','seated.bin','standing.bin','supine.bin','box.bin','tokens.bin','EnergyBar.bin','PreparationSeated.webp','PreparationSupine.webp','PersonalBox.bin','BoxNoise.rgba','PathsNoise.rgba','Paths-Falls.metal'} | set(index['modules']['systems']) | {f'Cosmos-{name}.{suffix}' for name in index['cosmos'] for suffix in ('webp','bin')} | {layer['file'] for layers in index['falls']['scenes'].values() for layer in layers} | set(index['sea']['files']) | {'Paths-Woods.metal','Paths-WoodsAtlas.json'} | {l['file'] for v in index['woods']['scenes'].values() for l in v}
    if {p.name for p in payload.iterdir()}!=expected or any(p.is_symlink() or not p.is_file() for p in payload.iterdir()):
        raise ValueError('unexpected native payload membership')
    for name, row in {**index['poses'],'box':index['box']['box'],'tokens':index['box']['tokens']}.items():
        p=payload/(name+'.bin')
        if p.stat().st_size!=row['bufferBytes'] or digest(p)!=row['bufferSha']: raise ValueError('mesh mismatch')
    for name,row in index['modules']['systems'].items():
        p=payload/name
        if p.stat().st_size!=row['bytes'] or digest(p)!=row['sha']: raise ValueError('system map mismatch')
    bar=payload/'EnergyBar.bin'
    if bar.stat().st_size!=index['modules']['barBytes'] or digest(bar)!=index['modules']['barSha']: raise ValueError('bar sample mismatch')
    plate=payload/'PreparationSeated.webp'
    if plate.stat().st_size!=index['preparationPlate']['bytes'] or digest(plate)!=index['preparationPlate']['sha']: raise ValueError('preparation plate mismatch')
    supine=payload/'PreparationSupine.webp'
    if supine.stat().st_size!=index['relaxationRing']['plate']['bytes'] or digest(supine)!=index['relaxationRing']['plate']['sha']:raise ValueError('Relaxation ring plate mismatch')
    personal=payload/'PersonalBox.bin'
    if personal.stat().st_size!=index['personalBox']['bufferBytes'] or digest(personal)!=index['personalBox']['bufferSha']:raise ValueError('Personal box source geometry mismatch')
    box_noise=payload/'BoxNoise.rgba'
    if box_noise.stat().st_size!=index['personalBox']['noise']['bytes'] or digest(box_noise)!=index['personalBox']['noise']['sha']:raise ValueError('Box finish source noise mismatch')
    noise=payload/'PathsNoise.rgba'
    if noise.stat().st_size!=index['paths']['noise']['bytes'] or digest(noise)!=index['paths']['noise']['sha']: raise ValueError('Paths noise mismatch')
    for name,row in index['cosmos'].items():
        for suffix,kind in [('webp','plate'),('bin','geometry')]:
            f=payload/f'Cosmos-{name}.{suffix}'
            if f.stat().st_size!=row[kind]['bytes'] or digest(f)!=row[kind]['sha']: raise ValueError('Cosmos source mismatch')
    shader=payload/'Paths-Falls.metal'
    if shader.stat().st_size!=index['falls']['shader']['bytes'] or digest(shader)!=index['falls']['shader']['sha']: raise ValueError('Falls shader mismatch')
    for layers in index['falls']['scenes'].values():
        for layer in layers:
            f=payload/layer['file']
            if f.stat().st_size!=layer['bytes'] or digest(f)!=layer['sha']: raise ValueError('Falls geometry mismatch')
    for name,item in index['sea']['files'].items():
        f=payload/name
        if f.stat().st_size!=item['bytes'] or digest(f)!=item['sha']:raise ValueError('Sea source mismatch')
    for filename,key in [('Paths-Woods.metal','shader'),('Paths-WoodsAtlas.json','atlas')]:
        f=payload/filename;item=index['woods'][key]
        if f.stat().st_size!=item['bytes'] or digest(f)!=item['sha']:raise ValueError('Woods source mismatch')
    for layers in index['woods']['scenes'].values():
        for l in layers:
            f=payload/l['file']
            if f.stat().st_size!=l['bytes'] or digest(f)!=l['sha']:raise ValueError('Woods geometry mismatch')
    return expected

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--payload',required=True,type=Path);mode=ap.add_mutually_exclusive_group(required=True);mode.add_argument('--app',type=Path);mode.add_argument('--verify-only',action='store_true');a=ap.parse_args()
    if a.verify_only: validate(a.payload.absolute())
    else: stage(a.payload.absolute(),a.app.absolute())
