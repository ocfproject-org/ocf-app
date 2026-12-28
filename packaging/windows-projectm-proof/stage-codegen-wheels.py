#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Stage exact public wheel bytes separately from any offline native rebuild."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
from urllib.parse import quote, urlsplit
from urllib.request import urlopen

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from windows_renderer_source import verify_codegen_resolution

HERE = Path(__file__).resolve().parent
LOCK = HERE / 'codegen-lock/wheel-lock.json'
GRAPH = HERE / 'codegen-lock/runner-graph.json'
GRAPH_SHA256 = '64de84ae79208bbb41a31bb12425355b32f00ab8abec8f7846fa62f4e33f3f87'
LOCK_SHA256 = '00ada501bfd986cf35b0b19a5f38705b241f9ce47a5deb382da2195adbb2b9e6'


def checked_source(path, digest):
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError('Reviewed codegen source digest differs')
    return data


def choose_wheel(row, metadata):
    matches = [x for x in metadata['urls'] if x['filename'] == row['file']
               and x['packagetype'] == 'bdist_wheel' and not x['yanked']]
    if len(matches) != 1:
        raise ValueError('Exact non-yanked wheel not found')
    match = matches[0]
    url = urlsplit(match['url'])
    if (url.scheme != 'https' or url.netloc != 'files.pythonhosted.org'
            or url.query or url.fragment or not url.path.endswith('/' + row['file'])
            or match['digests']['sha256'] != row['sha256']
            or not 0 < match['size'] <= 64 * 1024**2):
        raise ValueError('Exact wheel upstream identity differs')
    return match


def stage(output):
    if output.exists():
        raise ValueError('Wheelhouse output must be new')
    lock_bytes = checked_source(LOCK, LOCK_SHA256)
    graph = json.loads(checked_source(GRAPH, GRAPH_SHA256))
    lock = json.loads(lock_bytes)
    output.mkdir(parents=True)
    for row in lock['wheels']:
        name, version, filename = (row[k] for k in ('name', 'version', 'file'))
        if (not re.fullmatch(r'[a-z0-9]+(?:-[a-z0-9]+)*', name)
                or not re.fullmatch(r'[0-9][A-Za-z0-9.+!_-]{0,95}', version)
                or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl', filename)):
            raise ValueError('Invalid locked identity')
        with urlopen('https://pypi.org/pypi/' + quote(name, safe='') + '/' +
                     quote(version, safe='') + '/json', timeout=45) as response:
            raw_metadata = response.read(2 * 1024**2 + 1)
            if len(raw_metadata) > 2 * 1024**2:
                raise ValueError('Oversized wheel metadata')
            metadata = json.loads(raw_metadata)
        match = choose_wheel(row, metadata)
        with urlopen(match['url'], timeout=60) as response:
            if response.geturl() != match['url']:
                raise ValueError('Unexpected wheel download redirect')
            raw = response.read(match['size'] + 1)
        if len(raw) != match['size'] or hashlib.sha256(raw).hexdigest() != row['sha256']:
            raise ValueError('Exact wheel content differs: ' + filename)
        with (output / filename).open('xb') as stream:
            stream.write(raw)
    with (output / 'wheel-lock.json').open('xb') as stream:
        stream.write(lock_bytes)
    receipt = verify_codegen_resolution(output, graph)
    print(json.dumps({k: receipt[k] for k in ('wheels', 'sha256', 'resolution_sha256',
                                             'offline_rebuild_verified', 'distribution_authorized')},
                     sort_keys=True))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    stage(args.output)
