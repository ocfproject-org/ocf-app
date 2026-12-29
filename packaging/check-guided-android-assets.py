#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify exact public Labs .30 runtime bytes in the ordinary qualification APK/AAB.

This checks runtime identity only, not the WebView renderer or installed UI.
The reviewed source-kit is retained at the immutable public Labs source tag;
private ZIPs, editable models, preview films and designs are not copied here.
"""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
from zipfile import ZipFile

ROOT=Path(__file__).resolve().parents[1]
RUNTIMES=('stillwater', 'stillwater-light-box', 'stillwater-paths')
ART=('cosmos/lightTunnel.webp','cosmos/nebula.webp','cosmos/stars.webp',
     'poses/seated.webp','poses/standing.webp','poses/supine.webp')

def require(condition, message):
    if not condition:
        raise ValueError(message)

def expected_assets(root):
    """Closed set from the exact publicly released .30 assets and receipts."""
    result={}
    for name in RUNTIMES:
        receipt=json.loads((root/'docs/third-party'/name/'runtime-receipt.json').read_text())
        expected=(root/'android/app/src/stillwater/assets'/name/'index.html').read_bytes()
        require(sha256(expected).hexdigest()==receipt['runtime_html_sha256'],f'{name} runtime receipt mismatch')
        result[f'{name}/index.html']=expected
    for name in ART:
        path='assets/labs/'+name
        result['flutter_assets/'+path]=(root/path).read_bytes()
    return result

def verify(root, package, channel, marked):
    prefix='base/assets/' if channel=='aab' else 'assets/'
    expected=expected_assets(root)
    with ZipFile(package) as z:
        names=z.namelist()
        require(len(names)==len(set(names)), 'Duplicate package member')
        actual={p[len(prefix):] for p in names if p.startswith(prefix) and
                (p[len(prefix):].startswith(tuple(x+'/' for x in RUNTIMES)) or
                 p[len(prefix):].startswith('flutter_assets/assets/labs/'))}
        required={p for p in expected if marked or p.startswith('flutter_assets/')}
        require(actual==required, f'Unexpected or missing guided runtime assets: {actual^required}')
        for name in required:
            require(z.read(prefix+name)==expected[name], f'Guided runtime byte mismatch: {name}')
        require(not any(p.lower().endswith(('.blend','.zip','.p12','.jks','.ocfbackup','.mp4')) for p in names),
                'Unexpected editable, private or demo material in package')
    return len(required)

if __name__=='__main__':
    p=ArgumentParser(description=__doc__)
    p.add_argument('package',type=Path);p.add_argument('--channel',choices=('apk','aab'),required=True)
    p.add_argument('--marked',action='store_true')
    args=p.parse_args()
    print(f'GUIDED_VISUAL_ASSET_PASS {verify(ROOT,args.package,args.channel,args.marked)} members; installed native proof separate')
