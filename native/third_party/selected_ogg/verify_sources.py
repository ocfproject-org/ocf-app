#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check the exact upstream byte inventory, including notices, without network."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PINS = {
    'ogg': '5c8253428e181840cd20d41f3ca16557a9cc04bad4a3d04cce84808677fa1061',
    'vorbis': 'b33cc4934322bcbf6efcbacf49e3ca01aadbea4114ec9589d1b1e9d20f72954b',
    'opus': '6ffcb593207be92584df15b32466ed64bbec99109f007c82205f0194572411a1',
    'opusfile': '118d8601c12dd6a44f52423e68ca9083cc9f2bfe72da7a8c1acb22a80ae3550b',
}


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


if __name__ == '__main__':
    verify()
