# SPDX-License-Identifier: Apache-2.0
"""Bind a held package to its own exact offline dependency/native build."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from windows_renderer_source import verify_codegen_resolution

GRAPH_SHA = '64de84ae79208bbb41a31bb12425355b32f00ab8abec8f7846fa62f4e33f3f87'
LOCK_SHA = '00ada501bfd986cf35b0b19a5f38705b241f9ce47a5deb382da2195adbb2b9e6'
REGISTRY = '7147ac1294ef9647e8679e1183ac440a5d0a63b7'
EMBED_SHA512 = ('d72d4f036c4dd563c4ac15c7162bf63406d3fd83a44877300ff87e4168f211d66b82'
                '09fdd3ad39ea549b8bc46c092b4ecab3b24b0da2f8950e0e5642828e99f2')


def digest(path, algorithm='sha256'):
    h = hashlib.new(algorithm)
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def verify_receipt(evidence, source, renderer_sha):
    graph = evidence / 'ocf-codegen-graph.json'
    receipt = evidence / 'receipt.json'
    if (not graph.is_file() or graph.is_symlink() or not receipt.is_file()
            or receipt.is_symlink() or not 0 < receipt.stat().st_size < 65536
            or digest(graph) != GRAPH_SHA):
        raise ValueError('Missing exact native offline graph/receipt')
    r = json.loads(receipt.read_bytes())
    expected = {'schema': 1, 'source': source, 'registry': REGISTRY,
                'graph_sha256': GRAPH_SHA, 'wheel_lock_sha256': LOCK_SHA,
                'renderer_sha256': renderer_sha, 'offline_codegen_rebuild_verified': True,
                'distribution_authorized': False}
    if r != expected or not re.fullmatch('[a-f0-9]{64}', renderer_sha):
        raise ValueError('Offline receipt differs from actual package renderer/source')
    return digest(receipt)


def collect_offline(evidence, wheelhouse, registry, prefix, source, output):
    renderer_sha = digest(prefix / 'bin/projectM-4.dll')
    receipt_sha = verify_receipt(evidence, source, renderer_sha)
    if digest(wheelhouse / 'wheel-lock.json') != LOCK_SHA:
        raise ValueError('Reviewed wheelhouse lock differs')
    verify_codegen_resolution(wheelhouse, json.loads((evidence / 'ocf-codegen-graph.json').read_bytes()))
    archive = registry / 'downloads/python-3.14.2-embed-amd64.zip'
    if digest(archive, 'sha512') != EMBED_SHA512:
        raise ValueError('Pinned build interpreter archive differs')
    output.mkdir()
    shutil.copyfile(evidence / 'receipt.json', output / 'receipt.json')
    shutil.copyfile(evidence / 'ocf-codegen-graph.json', output / 'ocf-codegen-graph.json')
    shutil.copytree(wheelhouse, output / 'wheelhouse')
    shutil.copyfile(archive, output / 'python-3.14.2-embed-amd64.zip')
    recipe = output / 'recipe'
    recipe.mkdir()
    for name in ('stage-codegen-wheels.py', 'prepare-offline-vcpkg.py',
                 'install-offline-codegen.py', 'capture-native-codegen.py', 'capture-codegen-graph.py'):
        shutil.copyfile(HERE / name, recipe / name)
    shutil.copyfile(HERE.parent / 'windows_renderer_source.py', recipe / 'windows_renderer_source.py')
    shutil.copytree(HERE / 'codegen-lock', recipe / 'codegen-lock')
    if (verify_receipt(output, source, renderer_sha) != receipt_sha
            or digest(output / 'wheelhouse/wheel-lock.json') != LOCK_SHA
            or digest(output / 'python-3.14.2-embed-amd64.zip', 'sha512') != EMBED_SHA512):
        raise ValueError('Copied held source witness differs')
    verify_codegen_resolution(output / 'wheelhouse',
                              json.loads((output / 'ocf-codegen-graph.json').read_bytes()))
    return receipt_sha
