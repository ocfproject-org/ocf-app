#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check the exact upstream byte inventory, including notices, without network."""
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PINS = {
    'ogg': '5c8253428e181840cd20d41f3ca16557a9cc04bad4a3d04cce84808677fa1061',
    'vorbis': 'b33cc4934322bcbf6efcbacf49e3ca01aadbea4114ec9589d1b1e9d20f72954b',
    'opus': '6ffcb593207be92584df15b32466ed64bbec99109f007c82205f0194572411a1',
    'opusfile': '118d8601c12dd6a44f52423e68ca9083cc9f2bfe72da7a8c1acb22a80ae3550b',
}

# Exact upstream fixes on top of the unmodified release inventory.
BACKPORTS = {
    'security/opusfile-0a4cd79.patch': (
        'opusfile/src/opusfile.c', 'src/opusfile.c', 'security/opusfile.c',
        'ab20a4912937b503e5fff0ad8a8f8ba2b2cadd6d1a663a47377254781892efdc',
        '8e0e4653af41b664b47820dd01465f5c4c5b7e5f3fa57bb4e62baa3388addee2',
        'https://github.com/xiph/opusfile/commit/0a4cd796df5b030cb866f3f4a5e41a4b92caddf5',
    ),
    'security/vorbis-28965ed.patch': (
        'vorbis/lib/sharedbook.c', 'lib/sharedbook.c', 'security/sharedbook.c',
        '654f7822cc421342ad061c2aa8eb912aeaff59a277ffbc49b4959d168ac24082',
        '8655ee1d54f12ad24d5147703726f9dcf481f4bea92ed672d499e4fa63d80daf',
        'https://github.com/xiph/vorbis/commit/28965ede851bb9c1ce5cc0ed733fdf4ebd3d4241',
    ),
}


def verify_backports():
    manifest=json.loads((ROOT/'security/manifest.json').read_text())
    entries=manifest['patches']
    if manifest['schema'] != 1 or len(entries) != len(BACKPORTS):
        raise ValueError('Unexpected security backport manifest')
    found=set()
    for entry in entries:
        patch=entry['patch']
        source,relative,patched,patch_sha,source_sha,url=BACKPORTS[patch]
        if patch in found:
            raise ValueError('Duplicate security backport')
        found.add(patch)
        original=(ROOT/source).read_bytes()
        patch_bytes=(ROOT/patch).read_bytes()
        patched_bytes=(ROOT/patched).read_bytes()
        expected={'source':source,'source_sha256':hashlib.sha256(original).hexdigest(),
                  'patch':patch,'patch_sha256':patch_sha,'patched':patched,
                  'patched_sha256':source_sha,'upstream_commit':url}
        if (entry != expected or hashlib.sha256(patch_bytes).hexdigest() != patch_sha or
                hashlib.sha256(patched_bytes).hexdigest() != source_sha):
            raise ValueError('Unexpected security backport bytes')
        # Replay the pinned patch without a repository, network, or index.
        with tempfile.TemporaryDirectory(prefix='ocf-ogg-backport-') as temp:
            path=Path(temp)/relative
            path.parent.mkdir(parents=True)
            path.write_bytes(original)
            subprocess.run(['git','apply','--no-index',str(ROOT/patch)],cwd=temp,check=True)
            if path.read_bytes()!=patched_bytes:
                raise ValueError('Security backport replay differs')
    actual={p.name for p in (ROOT/'security').iterdir()}
    expected_names={'manifest.json'}|{Path(p).name for p in BACKPORTS}|{Path(v[2]).name for v in BACKPORTS.values()}
    if actual!=expected_names:
        raise ValueError('Unexpected security source inventory')
    print('Exact upstream security backports independently replayed')


def verify():
    lock = json.loads((ROOT / 'source-lock.json').read_text())
    if lock.get('schema') != 1 or set(lock.get('upstream', {})) != set(PINS):
        raise ValueError('Unexpected selected codec source lock')
    for name, archive_sha in PINS.items():
        entry = lock['upstream'][name]
        if entry['archive_sha256'] != archive_sha:
            raise ValueError('Unexpected approved upstream archive digest')
        root = ROOT / name
        paths = list(root.rglob('*'))
        if any(p.is_symlink() for p in paths):
            raise ValueError('Symlink in selected codec source')
        actual = {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                  for p in paths if p.is_file()}
        if actual != entry['files'] or 'COPYING' not in actual:
            raise ValueError(f'Unexpected selected codec source bytes: {name}')
    if (ROOT / 'opusfile/src/http.c').exists() or (ROOT / 'opus/dnn').exists():
        raise ValueError('Unadmitted URL or model source')
    print('Exact local-only Xiph source/notice inventory verified')
    verify_backports()
    verify_local_qualification()


def verify_local_qualification():
    root=ROOT/'qualification'
    original=(ROOT/'security/sharedbook.c').read_bytes()
    old=b'ogg_uint32_t word=i<<(32-c->dec_firsttablen);'
    new=b'ogg_uint32_t word=(ogg_uint32_t)i<<(32-c->dec_firsttablen);'
    if not root.is_dir() or root.is_symlink() or set(p.name for p in root.iterdir())!={'sharedbook.c'}:
        raise ValueError('Unexpected local qualification inventory')
    target=root/'sharedbook.c'
    if (not target.is_file() or target.is_symlink() or original.count(old)!=1
            or target.read_bytes()!=original.replace(old,new)
            or hashlib.sha256(target.read_bytes()).hexdigest()!=
               '528a85788b79c4477b3204c8ea8fefcb833007cb857fffcd7d953a207d747708'):
        raise ValueError('Unexpected local Vorbis qualification bytes')
    print('Exact local unsigned-codeword qualification independently replayed')


if __name__ == '__main__':
    verify()
