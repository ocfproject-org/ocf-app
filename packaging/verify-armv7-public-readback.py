#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only final ARMv7 publication verification, never uploads or signs."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

import android_release_abi as abi

ROOT = Path(__file__).resolve().parents[1]
REPOSITORY = 'https://github.com/ocfproject-org/ocf-app/releases'
RECEIPT = 'OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json'
PAIR = 'OCF-ANDROID-PREVIEW-UPDATE.json'
SIGNER = '768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c'


def require(value, message):
    if not value:
        raise ValueError(message)


def bounded_file(directory, name, limit):
    path = directory / name
    require(path.is_file() and not path.is_symlink() and 0 < path.stat().st_size <= limit,
            'Invalid exact readback file: ' + name)
    return path


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024**2), b''):
            value.update(block)
    return value.hexdigest()


def asset_rows(release):
    rows = release.get('assets')
    require(isinstance(rows, list) and all(isinstance(a, dict) for a in rows), 'Invalid release assets')
    by = {a.get('name'): a for a in rows}
    require(len(by) == len(rows), 'Ambiguous duplicate public assets')
    return by


def verify(tag, source, preparation, prepared, downloaded, release, before, tag_ref, selected):
    version = re.fullmatch(r'v0\.1\.0-alpha\.([1-9][0-9]{0,8})', tag)
    require(version and abi.SHA.fullmatch(source) and selected == abi.TRIPLE_PROFILE,
            'ARMv7 readback requires the exact qualified product source')
    require(preparation.get('schema') == 1 and preparation.get('tag') == tag and preparation.get('source') == source
            and preparation.get('run_attempt') == 1 and preparation.get('release_id') == release.get('id') == before.get('id')
            and preparation.get('publication_authorized') is False and set(preparation.get('unsigned', {})) == {'armv7'},
            'Missing exact separate ARMv7 signer preparation')
    require(tag_ref.get('ref') == 'refs/tags/'+tag and tag_ref.get('object', {}).get('type') == 'commit'
            and tag_ref['object'].get('sha') == source, 'Published tag changed')
    for meta in (release, before):
        require(meta.get('tag_name') == tag and meta.get('draft') is False and meta.get('prerelease') is True
                and meta.get('html_url') == REPOSITORY + '/tag/' + tag, 'Not exact public ordinary prerelease')
    require(before.get('body') == release.get('body'), 'Frozen release body changed')
    old, new = asset_rows(before), asset_rows(release)
    apk = f'ocf-preview_{tag[1:]}_android_armv7.apk'
    names = {apk, apk + '.sha256', RECEIPT}
    require(not names.intersection(old) and set(new) == set(old) | names, 'Unexpected or overwritten assets')
    # Original pair, aliases, global checksum, and desktop assets must be byte-identical.
    for name, row in old.items():
        require(all(new[name].get(k) == row.get(k) for k in ('id','name','digest','size','state','browser_download_url')),
                'Existing published asset changed: ' + str(name))
    require(PAIR in old and 'OCF-ANDROID-UPDATE.json' in old
            and old[PAIR].get('digest') == old['OCF-ANDROID-UPDATE.json'].get('digest'), 'Legacy paired receipt aliases missing or changed')
    for name in names:
        limit=512*1024**2 if name==apk else 8192
        expected=bounded_file(prepared,name,limit)
        public=bounded_file(downloaded,name,limit)
        sha=digest(expected)
        require(digest(public)==sha and public.stat().st_size==expected.stat().st_size,
                'Downloaded public bytes differ from exact prepared candidate')
        row=new[name]
        require(type(row.get('id')) is int and row['id']>0 and row.get('state')=='uploaded'
                and row.get('digest')=='sha256:'+sha and row.get('size')==public.stat().st_size
                and row.get('browser_download_url')==REPOSITORY+'/download/'+tag+'/'+name,
                'Unexpected public asset metadata')
    public_apk=downloaded/apk; sha=digest(public_apk)
    require((downloaded/(apk+'.sha256')).read_bytes() == f'{sha}  {apk}\n'.encode(), 'Public ARMv7 checksum differs')
    receipt=json.loads((downloaded/RECEIPT).read_bytes(),object_pairs_hook=abi.unique)
    expected={'schema':1,'tag':tag,'assets':[{'file':apk,'package':'org.ocfproject.ocf.preview','abi':'armeabi-v7a',
               'build':2000+int(version[1]),'minimumSdk':24,'signerSha256':SIGNER,
               'bytes':public_apk.stat().st_size,'sha256':sha}]}
    require(receipt==expected and preparation.get('signed')==expected, 'ARMv7 updater receipt does not bind exact signed candidate')
    return {'tag':tag,'source':source,'apk_sha256':sha,'receipt_sha256':digest(downloaded/RECEIPT),
            'public_readback_verified':True,'legacy_assets_unchanged':True}


def load(path):
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=8*1024**2,'Invalid verification input')
    return json.loads(path.read_bytes(),object_pairs_hook=abi.unique)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('tag','source'):
        p.add_argument('--'+name,required=True)
    for name in ('prepared','downloaded','release','before','tag-ref'):
        p.add_argument('--'+name,required=True,type=Path)
    a=p.parse_args()
    try:
        result=verify(a.tag,a.source,load(a.prepared/'preview-armv7-preparation.json'),a.prepared,a.downloaded,
                      load(a.release),load(a.before),load(a.tag_ref),abi.from_git(ROOT,a.source,'github-preview'))
    except (ValueError, OSError, KeyError) as exc:
        p.error(str(exc))
    print(json.dumps(result,sort_keys=True))

if __name__=='__main__':
    main()
