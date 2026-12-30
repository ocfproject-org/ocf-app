#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held local consistency observation of already prepared Android unsigned inputs.

No network, device, key, signer, provider, update receipt or release admission.
The existing authoritative preparation gates must still be reverified.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
from zipfile import ZipFile, BadZipFile

import android_release_abi as abi_policy
import guided_android_release_policy as guided

ROOT=Path(__file__).resolve().parents[1]
SHA=re.compile(r'[a-f0-9]{40}\Z')
HEX=re.compile(r'[a-f0-9]{64}\Z')
TAG=re.compile(r'v0\.1\.0-alpha\.([1-9][0-9]{0,8})\Z')
ARCHES={'arm64':'arm64-v8a','x64':'x86_64','armv7':'armeabi-v7a'}
PROFILE='armv7-arm64-x64'
PLAY_SCOPE='held-guided-play-unsigned-observation-only'
MAX_PACKAGE=512<<20
MAX_NOTE=2<<20
MAX_RECEIPT=64<<10


def require(ok,message):
    if not ok:raise ValueError(message)


def positive(n):return type(n) is int and n>0


def digest(raw):return hashlib.sha256(raw).hexdigest()


def held_hash(value):return isinstance(value,str) and HEX.fullmatch(value) and value!='0'*64


def source_hash(value):return isinstance(value,str) and SHA.fullmatch(value) and value!='0'*40


def regular(path,limit):
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=limit,'Expected bounded regular local input')
    return path


def read(path,limit):
    regular(path,limit)
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
    with os.fdopen(fd,'rb') as f:
        before=os.fstat(f.fileno());raw=f.read(limit+1);after=os.fstat(f.fileno())
    require(0<len(raw)<=limit and before.st_size==after.st_size==len(raw) and before.st_mtime_ns==after.st_mtime_ns,'Local input changed or exceeded bound')
    return raw


def file_sha(path,limit=MAX_PACKAGE):
    regular(path,limit);h=hashlib.sha256();count=0
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
    with os.fdopen(fd,'rb') as f:
        before=os.fstat(f.fileno())
        for chunk in iter(lambda:f.read(1<<20),b''):
            count+=len(chunk);require(count<=limit,'Local artifact exceeded bound')
            h.update(chunk)
        after=os.fstat(f.fileno())
    final=path.lstat()
    key=lambda x:(x.st_dev,x.st_ino,x.st_size,x.st_mtime_ns)
    require(key(before)==key(after)==key(final) and count==before.st_size,'Local artifact changed while observed')
    return h.hexdigest()


def unique(pairs):
    d={}
    for k,v in pairs:
        require(k not in d,'Duplicate local receipt field');d[k]=v
    return d


def receipt(path):
    raw=read(path,MAX_RECEIPT)
    return json.loads(raw,object_pairs_hook=unique),digest(raw)


def dir_input(path):
    require(path.is_dir() and not path.is_symlink() and path.absolute()==path.resolve(strict=True),'Expected distinct canonical local prepared directory')
    return path


def identity(row,source):
    m=TAG.fullmatch(row['tag'])
    require(m and source_hash(source) and row['source']==source and int(m[1])>=305
            and positive(row['run_id']) and type(row['run_attempt']) is int and row['run_attempt']==1 and positive(row['release_id'])
            and held_hash(row['public_notes_sha256']) and held_hash(row['bundled_notes_sha256']),'Prepared source/run/version/frozen identity differs')
    return row['tag'][1:],int(m[1])


def frozen(directory,row):
    b=read(directory/'bundled-changelog.md',MAX_NOTE);p=read(directory/'release-notes.md',MAX_NOTE)
    require(digest(b)==row['bundled_notes_sha256'] and digest(p)==row['public_notes_sha256'],'Local frozen notes differ')
    return b


def unsigned_zip(path,format,bundled,locale_sha,expected_abis):
    prefix='base/' if format=='aab' else ''
    with ZipFile(regular(path,MAX_PACKAGE)) as z:
        names=z.namelist()
        require(len(names)==len(set(names)) and not any(re.fullmatch(r'META-INF/[^/]+\.(SF|RSA|DSA|EC)',n,re.I) for n in names),
                'Unexpected signed or duplicate local archive members')
        if format=='apk':
            with path.open('rb') as f:
                f.seek(max(0,z.start_dir-16));require(f.read(16)!=b'APK Sig Block 42','Unexpected APK signing block')
        root=prefix+'assets/flutter_assets/'
        note=z.getinfo(root+'CHANGELOG.md');local=z.getinfo(root+'assets/locale-package/receipt.json')
        require(note.file_size==len(bundled) and z.read(note)==bundled and 0<local.file_size<=MAX_RECEIPT
                and digest(z.read(local))==locale_sha,'Actual embedded notes or locale receipt differs')
        observed={n[len(prefix):].split('/')[1] for n in names if re.fullmatch(re.escape(prefix)+r'lib/[^/]+/[^/]+\.so',n)}
        require(observed==set(expected_abis),'Actual local archive ABI inventory differs')


def preview(directory,arches,source):
    directory=dir_input(directory)
    name='preview-armv7-preparation.json' if arches==('armv7',) else 'preview-preparation.json'
    row,rsha=receipt(directory/name)
    require(set(row)=={'schema','tag','source','run_id','run_attempt','release_id','previous','jobs','artifacts',
                       'bundled_notes_sha256','public_notes_sha256','unsigned','signed','runtime_verified','publication_authorized'}
            and row['schema']==1 and row['signed'] is None and row['runtime_verified'] is False
            and row['publication_authorized'] is False and source_hash(row['previous']),'Expected unsigned-only existing Preview preparation receipt')
    version,ordinal=identity(row,source);bundled=frozen(directory,row)
    jobs={'plan','tag','Freeze the release notes before building',*(f'Android unsigned preview-{arch} signing input' for arch in arches)}
    require(set(row['jobs'])==jobs and all(positive(n) for n in row['jobs'].values())
            and len(set(row['jobs'].values()))==len(jobs) and set(row['artifacts'])==set(arches)
            and set(row['unsigned'])==set(arches),'Prepared original job/ABI inventory differs')
    expected_names={f'ocf-preview_{version}_android_{arch}_unsigned.apk' for arch in arches}
    require({p.name for p in directory.iterdir() if p.suffix.lower()=='.apk'}==expected_names,
            'Unexpected extra/missing Preview APK')
    values={}
    for arch in arches:
        a=row['artifacts'][arch];u=row['unsigned'][arch]
        require(set(a)=={'id','name','size_in_bytes','digest'} and positive(a['id'])
                and a['name']==f'ocf-github-preview-{arch}-unsigned-{source}-{row["run_id"]}-1'
                and type(a['size_in_bytes']) is int and 0<a['size_in_bytes']<=MAX_PACKAGE
                and re.fullmatch(r'sha256:[a-f0-9]{64}',a['digest'])
                and set(u)=={'unsigned_sha256','locale_receipt_sha256'} and all(held_hash(v) for v in u.values()),
                'Prepared artifact identity differs')
        path=directory/f'ocf-preview_{version}_android_{arch}_unsigned.apk'
        require(file_sha(path)==u['unsigned_sha256'],'Prepared unsigned APK bytes differ')
        unsigned_zip(path,'apk',bundled,u['locale_receipt_sha256'],(ARCHES[arch],))
        require(file_sha(path)==u['unsigned_sha256'],'Prepared unsigned APK changed during observation')
        values[arch]={'abi':ARCHES[arch],**u,'artifact':a}
    return row,rsha,values


def observe_play(c,stage,unsigned,selected):
    """Called only in the existing explicit held observation branch, never writer."""
    stage=dir_input(stage)
    require(selected==PROFILE and source_hash(c['source']) and unsigned.parent==stage
            and not any((stage/n).exists() or (stage/n).is_symlink() for n in ('candidate.json','no-release.json','signed.aab')),'Expected exact triple held Play input')
    version,ordinal=identity({**c,'run_attempt':1},c['source'])
    require(c['version']==version and c['build']==ordinal and c.get('android_abi_profile')==PROFILE
            and positive(c['artifact_id']) and held_hash(c['artifact_sha256'])
            and unsigned.name==f'ocf_{version}_android_{PROFILE}_unsigned.aab','Held Play source/filename/ABI identity differs')
    archive=stage/'artifact.zip'
    require(file_sha(archive)==c['artifact_sha256'],'Held Play original archive bytes differ')
    bundled=frozen(stage,c);locale=read(stage/'locale-package-receipt.json',MAX_RECEIPT)
    unsigned_hash=file_sha(unsigned)
    unsigned_zip(unsigned,'aab',bundled,digest(locale),ARCHES.values())
    require(file_sha(unsigned)==unsigned_hash,'Held Play unsigned input changed')
    row={'schema':1,'scope':PLAY_SCOPE,'source':c['source'],'tag':c['tag'],'version':version,'build':ordinal,
         'run_id':c['run_id'],'run_attempt':1,'release_id':c['release_id'],'abi_profile':PROFILE,
         'artifact_id':c['artifact_id'],'artifact_name':f'ocf-android-unsigned-aab-{c["source"]}-{c["run_id"]}-1',
         'artifact_sha256':c['artifact_sha256'],'artifact_size':archive.stat().st_size,'unsigned_sha256':unsigned_hash,
         'public_notes_sha256':c['public_notes_sha256'],'bundled_notes_sha256':c['bundled_notes_sha256'],
         'locale_receipt_sha256':digest(locale),'signed':None,'publication_authorized':False}
    output=stage/'held-guided-play-unsigned-observation.json'
    write(output,row)
    return row


def play(directory,source):
    directory=dir_input(directory);r,rsha=receipt(directory/'held-guided-play-unsigned-observation.json')
    require(set(r)=={'schema','scope','source','tag','version','build','run_id','run_attempt','release_id','abi_profile',
                     'artifact_id','artifact_name','artifact_sha256','artifact_size','unsigned_sha256','public_notes_sha256',
                     'bundled_notes_sha256','locale_receipt_sha256','signed','publication_authorized'}
            and r['schema']==1 and r['scope']==PLAY_SCOPE and r['abi_profile']==PROFILE
            and r['signed'] is None and r['publication_authorized'] is False,'Expected separate held-only Play observation')
    version,ordinal=identity(r,source)
    require(r['version']==version and r['build']==ordinal and positive(r['artifact_id'])
            and r['artifact_name']==f'ocf-android-unsigned-aab-{source}-{r["run_id"]}-1'
            and type(r['artifact_size']) is int and 0<r['artifact_size']<=MAX_PACKAGE
            and all(held_hash(r[k]) for k in ('artifact_sha256','unsigned_sha256','locale_receipt_sha256')),
            'Held Play observation identity differs')
    archive=directory/'artifact.zip'
    require(archive.stat().st_size==r['artifact_size'] and file_sha(archive)==r['artifact_sha256'],'Held Play original archive bytes differ')
    name=f'ocf_{version}_android_{PROFILE}_unsigned.aab'
    path=directory/name
    require({p.name for p in directory.iterdir() if p.suffix.lower()=='.aab'}=={name}
            and file_sha(path)==r['unsigned_sha256'],'Held Play unsigned AAB bytes differ')
    bundled=frozen(directory,r)
    require(digest(read(directory/'locale-package-receipt.json',MAX_RECEIPT))==r['locale_receipt_sha256'],'Held Play locale receipt differs')
    unsigned_zip(path,'aab',bundled,r['locale_receipt_sha256'],ARCHES.values())
    # Independently bind the local AAB to the actually supplied original
    # archive, not merely a receipt provided with a different package.
    with ZipFile(archive) as z:
        expected={name,'SHA256SUMS.txt','eyes-open-native-SHA256SUMS.txt','eyes-open-source-notices.txt','locale-package-receipt.json','bundled-changelog.md','release-notes.md'}
        require(len(z.namelist())==len(expected) and set(z.namelist())==expected,'Original Play archive membership differs')
        n=z.getinfo(name);require(n.file_size==path.stat().st_size,'Original Play archive entry size differs')
        h=hashlib.sha256()
        with z.open(n) as f:
            for data in iter(lambda:f.read(1<<20),b''):h.update(data)
        require(h.hexdigest()==r['unsigned_sha256'],'Original Play archive AAB differs')
        for member,raw in (('bundled-changelog.md',bundled),('release-notes.md',read(directory/'release-notes.md',MAX_NOTE)),
                           ('locale-package-receipt.json',read(directory/'locale-package-receipt.json',MAX_RECEIPT)),
                           ('SHA256SUMS.txt',f'{r["unsigned_sha256"]}  {name}\n'.encode())):
            entry=z.getinfo(member)
            require(entry.file_size==len(raw) and z.read(entry)==raw,'Original Play archive frozen/locale/checksum member differs')
    require(file_sha(path)==r['unsigned_sha256'] and file_sha(archive)==r['artifact_sha256'],'Held Play inputs changed during observation')
    return r,rsha


def local_consistency(pair,arm,store,source):
    paths=[dir_input(p) for p in (pair,arm,store)]
    require(len(set(paths))==3 and not any(a.is_relative_to(b) for a in paths for b in paths if a!=b),
            'Expected distinct nonnested local prepared directories')
    left,lsha,l=preview(pair,('arm64','x64'),source);right,rsha,r=preview(arm,('armv7',),source);p,psha=play(store,source)
    common=('source','tag','run_id','run_attempt','release_id','public_notes_sha256','bundled_notes_sha256')
    require(all(left[k]==right[k]==p[k] for k in common) and left['previous']==right['previous'],
            'Prepared Android source/run/frozen scope differs across channels')
    for name in set(left['jobs'])&set(right['jobs']):
        require(left['jobs'][name]==right['jobs'][name],'Shared original Preview job identity differs')
    jobs={**left['jobs'],**right['jobs']}
    require(len(set(jobs.values()))==len(jobs),'Repeated original Preview job identity')
    combined={**l,**r};ids=[v['artifact']['id'] for v in combined.values()]+[p['artifact_id']]
    require(len(set(ids))==4 and len({v['unsigned_sha256'] for v in combined.values()})==3
            and len({v['locale_receipt_sha256'] for v in combined.values()})==1,
            'Repeated artifact/ABI or inconsistent Preview locale observation')
    return {'schema':1,'scope':'held-android-local-unsigned-consistency-only',**{k:left[k] for k in common},
            'preview_pair_receipt_sha256':lsha,'preview_armv7_receipt_sha256':rsha,'play_observation_sha256':psha,
            'preview_unsigned':combined,'play_unsigned_sha256':p['unsigned_sha256'],'play_artifact_sha256':p['artifact_sha256'],
            'play_artifact_id':p['artifact_id'],'play_locale_receipt_sha256':p['locale_receipt_sha256'],
            'local_unsigned_bytes_consistency_observed':True,'source_policy_shape_verified':False,
            'authoritative_original_metadata_reverified':False,'independent_actual_package_verification':False,
            'private_signing_authorized':False,'production_signer_verified':False,'installed_runtime_verified':False,
            'physical_upgrade_rollback_verified':False,'store_delivery_verified':False,'admitted':False,'publication_authorized':False}


def source_scope(source):
    require(source_hash(source) and subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),'rev-parse','HEAD'],text=True).strip()==source
            and not subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),'status','--porcelain','--untracked-files=no']),
            'Expected exact clean source checkout')
    mode,_,_=guided.selected(ROOT,source)
    require(mode in guided.GUIDED_MODES and abi_policy.from_git(ROOT,source,'preview-alpha-candidates' if mode==guided.PENDING else None)==PROFILE,'Android guided and triple ABI source policies remain held')


def write(path,row):
    raw=(json.dumps(row,sort_keys=True,indent=2)+'\n').encode()
    require(len(raw)<=MAX_RECEIPT,'Held observation exceeds bound')
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
    with os.fdopen(fd,'wb') as f:f.write(raw)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--held-local-observation',required=True,action='store_true')
    p.add_argument('--source',required=True)
    for key in ('preview-pair','preview-armv7','play-stage','receipt'):p.add_argument('--'+key,required=True,type=Path)
    a=p.parse_args()
    try:
        source_scope(a.source)
        row=local_consistency(a.preview_pair,a.preview_armv7,a.play_stage,a.source)
        row['source_policy_shape_verified']=True
        write(a.receipt,row)
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError,BadZipFile):p.error('Held local unsigned observation rejected; no signing or admission.')
    print('Held local unsigned consistency only; authoritative provenance, signing, runtime and delivery require separate review.')


if __name__=='__main__':main()
