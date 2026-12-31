#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare/verify exact public detailed runtimes for a held Apple qualification.

No network access, build, signing, private assets or publication. Mutating
preparation is allowed only against a disposable source archive. The marked
Dart build must also use --dart-define=OCF_MAIN_GUIDED_VISUALS=true. Both the
native mark and actual bundled hashes are checked again in the running app.
"""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path

RUNTIMES = ('stillwater', 'stillwater-light-box', 'stillwater-paths')
HOST = 'native/apple/GuidedVisualHost.swift'
MARK = 'private let guidedAppleQualification = false'
PROOF_MARK = 'private let guidedAppleHostProof = false'
DELIVERY_MARK = 'private let guidedAppleDelivery: (bundle: String, version: String, build: String, purpose: String, digest: String)? = nil'
ASSET = 'assets/guided-apple/'

def require(condition, message):
    if not condition:
        raise ValueError(message)

def regular(root, name, limit=12*1024*1024):
    path = root / name
    require(path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(root.resolve()), f'Unsafe file {name}')
    require(0 < path.stat().st_size <= limit, f'Unexpected bounds {name}')
    return path.read_bytes()

def expected(root):
    native = regular(root, HOST, 256*1024).decode()
    assets = {}
    for name in RUNTIMES:
        docs = f'docs/third-party/{name}/'
        receipt = regular(root, docs+'runtime-receipt.json', 32*1024)
        raw = regular(root, f'android/app/src/stillwater/assets/{name}/index.html')
        digest = sha256(raw).hexdigest()
        require(digest == json.loads(receipt)['runtime_html_sha256'] and native.count(digest)==1, f'{name} exact receipt/native binding mismatch')
        assets[f'{name}/index.html'] = raw
        assets[f'{name}/runtime-receipt.json'] = receipt
        assets[f'{name}/INTEGRATION.md'] = regular(root, docs+'INTEGRATION.md', 64*1024)
        if name != 'stillwater':
            for notice in ('OFL-Cormorant.txt','OFL-DM-Sans.txt'):
                assets[f'{name}/{notice}'] = regular(root, docs+notice, 64*1024)
    return assets

def prepare(root, host_proof=False):
    require(root.is_dir() and not root.is_symlink() and not (root/'.git').exists(), 'Use a disposable source archive, never a checkout')
    require(not (root/ASSET).exists(), 'Refusing previous native guided stage')
    source = regular(root, HOST, 256*1024).decode()
    pubspec = regular(root, 'pubspec.yaml', 256*1024).decode()
    require(source.count(DELIVERY_MARK)==1, 'Delivery-bound source cannot be staged as qualification')
    require(source.count(MARK)==1 and source.count(PROOF_MARK)==1 and 'guidedAppleQualification = true' not in source and 'guidedAppleHostProof = true' not in source, 'Unexpected or already bound native mark')
    require(pubspec.count('  assets:\n')==1 and ASSET not in pubspec, 'Unexpected or already bound asset declaration')
    assets = expected(root)
    for name, data in assets.items():
        target = root/ASSET/name; target.parent.mkdir(parents=True, exist_ok=True); target.write_bytes(data)
    lines = ''.join(f'    - {ASSET}{name}\n' for name in sorted(assets))
    (root/'pubspec.yaml').write_text(pubspec.replace('  assets:\n', '  assets:\n'+lines), encoding='utf-8')
    source = source.replace(MARK, MARK.replace('false','true'))
    if host_proof: source = source.replace(PROOF_MARK, PROOF_MARK.replace('false','true'))
    (root/HOST).write_text(source, encoding='utf-8')
    return len(assets)

def verify(root, flutter_assets, marked, host_proof=False, *, delivery_marker=None):
    require(marked or not host_proof, "Unmarked package cannot be a proof package")
    native = regular(root, HOST, 256*1024).decode()
    require(native.count(MARK.replace("false", "true") if marked else MARK)==1, "Incorrect native qualification mark in source archive")
    require(native.count(PROOF_MARK.replace("false", "true") if host_proof else PROOF_MARK)==1, "Proof-only source must not be admitted as normal package")
    require(delivery_marker is None or (marked and not host_proof), "Delivery cannot be unmarked or host-proof")
    require(native.count(DELIVERY_MARK if delivery_marker is None else delivery_marker)==1, "Source delivery marker mismatch")
    assets = expected(root)
    stage = flutter_assets/ASSET
    if not marked:
        require(not stage.exists(), 'Unmarked package contains detailed Apple runtime assets')
        return 0
    require(stage.is_dir() and not stage.is_symlink(), 'Missing detailed Apple asset root')
    actual = {p.relative_to(stage).as_posix() for p in stage.rglob('*') if p.is_file()}
    require(actual == set(assets), f'Unexpected or missing Apple runtime files: {actual ^ set(assets)}')
    for name, data in assets.items():
        require(regular(stage, name) == data, f'Apple bundled byte mismatch {name}')
    return len(assets)

if __name__ == '__main__':
    p=ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('--verify-flutter-assets', type=Path)
    p.add_argument('--unmarked', action='store_true')
    p.add_argument('--host-proof', action='store_true', help='Additional disposable native pixel witness; never for distribution')
    a=p.parse_args()
    if a.verify_flutter_assets:
        print(f'GUIDED_APPLE_ASSETS_PASS {verify(a.source,a.verify_flutter_assets,not a.unmarked,a.host_proof)} files; {"host-proof-only" if a.host_proof else "normal"}; execution proof separate')
    else:
        require(not a.unmarked, 'Unmarked qualification should not be prepared')
        print(f'Prepared {prepare(a.source,a.host_proof)} exact public assets and native mark; no build/signing/publication')
