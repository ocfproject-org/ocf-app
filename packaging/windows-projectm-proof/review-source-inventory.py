#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Retain bounded, portable source-review identities, not source/binary delivery."""
import argparse
import hashlib
import importlib
import json
import os
from pathlib import Path
import re

from verify_prefix import EXPECTED, PACKAGE_NOTICES, manifest_files

COLLECT = importlib.import_module('collect-source-witness')
OFFLINE = importlib.import_module('offline-package-witness')
HERE = Path(__file__).resolve().parent
SOURCE_ARCHIVES = {'projectm-original.tar', 'projectm-eval.tar',
                   'angle-chromium-zlib.tar', 'registry-ports-and-build-scripts.tar',
                   *(name for name in COLLECT.DOWNLOADS if name.endswith('.tar.gz'))}
RECIPES = {'projectm-portability.patch', 'gni-to-cmake.py', 'include_CMakeLists.txt',
           'recipe/CMakeLists.txt', 'recipe/prepare-pinned-source.py', 'recipe/vcpkg.json',
           'recipe/stage_prefix.py', 'recipe/verify_prefix.py',
           'recipe/triplets/x64-windows-projectm-release.cmake',
           *('offline-codegen/recipe/' + name for name in
             ('stage-codegen-wheels.py', 'prepare-offline-vcpkg.py', 'install-offline-codegen.py',
              'capture-native-codegen.py', 'capture-codegen-graph.py', 'windows_renderer_source.py',
              'codegen-lock/runner-graph.json', 'codegen-lock/wheel-lock.json', 'codegen-lock/.gitattributes'))}
EVIDENCE = {'offline-codegen/receipt.json', 'offline-codegen/ocf-codegen-graph.json',
            'offline-codegen/wheelhouse/wheel-lock.json'}
NOTICES = {name.replace('licenses/', 'notices/', 1) for name in PACKAGE_NOTICES}
NOTICES.update('notices/SOIL2-source-notices/' + name for name in
               ('SOIL2.h', 'image_DXT.c', 'stb_image_write.h'))
NOTICES.update('notices/' + name + '-copyright.txt' for name in
               ('angle', 'libarchive', 'zlib', 'egl-registry', 'opengl-registry',
                'vcpkg-cmake', 'vcpkg-cmake-config', 'vcpkg-get-python-packages'))


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read_json(path):
    if path.is_symlink() or not path.is_file() or not 0 < path.stat().st_size <= 1 << 20:
        raise ValueError('Expected bounded exact receipt')
    raw = path.read_bytes()
    return raw, json.loads(raw)


def review(witness, package_receipt, source, output):
    if (not re.fullmatch('[0-9a-f]{40}', source) or not witness.is_dir() or witness.is_symlink()
            or (hasattr(os.path, 'isjunction') and os.path.isjunction(witness))):
        raise ValueError('Expected exact held source and witness')
    source_raw, receipt = read_json(witness / 'receipt.json')
    package_raw, package = read_json(package_receipt)
    if (receipt.get('schema') != 1 or receipt.get('status') != 'held-source-witness-only'
            or receipt.get('distribution_authorized') is not False
            or receipt.get('app_revision') != source
            or any(receipt.get(k) != EXPECTED[k] for k in ('projectm', 'evaluator', 'registry'))
            or receipt.get('chromium_zlib') != COLLECT.CHROMIUM_ZLIB
            or receipt.get('download_sha512') != COLLECT.DOWNLOADS
            or package.get('schema') != 1 or package.get('status') != 'held-package-rehearsal-only'
            or package.get('distribution_authorized') is not False
            or package.get('source') != source or package.get('version') != '0.1.0-alpha.355+60002'
            or package.get('source_witness') != sha(source_raw)
            or package.get('prefix_receipt') != receipt.get('prefix_receipt_sha256')
            or package.get('offline_codegen_receipt_sha256') != receipt.get('offline_codegen_receipt_sha256')):
        raise ValueError('Review inventory not bound to exact held package')
    files = receipt.get('files')
    if not isinstance(files, dict) or not 0 < len(files) <= 256:
        raise ValueError('Held source inventory differs')
    lock_raw, lock = read_json(HERE / 'codegen-lock/wheel-lock.json')
    if sha(lock_raw) != OFFLINE.LOCK_SHA:
        raise ValueError('Exact reviewed wheel lock differs')
    tools = {'offline-codegen/python-3.14.2-embed-amd64.zip',
             *('offline-codegen/wheelhouse/' + row['file'] for row in lock['wheels'])}
    required = SOURCE_ARCHIVES | RECIPES | EVIDENCE | tools | {
        name.replace('licenses/', 'notices/', 1) for name in PACKAGE_NOTICES}
    if not required.issubset(files):
        raise ValueError('Required source-review identities missing')
    groups = {name: {} for name in ('original_sources', 'rebuild_recipes', 'license_evidence',
                                     'build_tool_binaries', 'verification_metadata')}
    for path, identity in sorted(files.items()):
        if path in SOURCE_ARCHIVES:
            group = 'original_sources'
        elif path in RECIPES:
            group = 'rebuild_recipes'
        elif path in tools:
            group = 'build_tool_binaries'
        elif path in EVIDENCE:
            group = 'verification_metadata'
        elif path in NOTICES or re.fullmatch(r'notices/ANGLE-source-notices/[0-9a-f]{64}\.txt', path):
            group = 'license_evidence'
        else:
            raise ValueError('Unexpected source-review member')
        if (set(identity) != {'bytes', 'sha256'} or type(identity['bytes']) is not int
                or not 0 < identity['bytes'] <= 200 << 20
                or not re.fullmatch('[0-9a-f]{64}', identity['sha256'])):
            raise ValueError('Invalid portable identity')
        groups[group][path] = identity
    # Check the actual names/types before reading member contents. An unexpected
    # file cannot be hashed into a review artifact or mistaken for source.
    actual = set()
    for path in witness.rglob('*'):
        if path.is_symlink() or (hasattr(os.path, 'isjunction') and os.path.isjunction(path)):
            raise ValueError('Unexpected source-review link')
        if path.is_file():
            actual.add(path.relative_to(witness).as_posix())
        elif not path.is_dir():
            raise ValueError('Unexpected source-review member type')
    if actual != set(files) | {'receipt.json'} or files != manifest_files(witness):
        raise ValueError('Held source inventory differs')
    for key in ('prefix_receipt', 'source_witness', 'offline_codegen_receipt_sha256', 'zip_sha256'):
        if not isinstance(package.get(key), str) or not re.fullmatch('[0-9a-f]{64}', package[key]):
            raise ValueError('Invalid package identity')
    result = {'schema': 1, 'status': 'held-review-inventory-only', 'distribution_authorized': False,
              'source': source, 'package_receipt_sha256': sha(package_raw),
              'source_witness_sha256': sha(source_raw), 'package_zip_sha256': package['zip_sha256'],
              'prefix_receipt_sha256': package['prefix_receipt'],
              'offline_codegen_receipt_sha256': package['offline_codegen_receipt_sha256'],
              'groups': groups, 'files': len(files)}
    with output.open('x', encoding='utf-8', newline='\n') as out:
        json.dump(result, out, sort_keys=True, indent=2)
        out.write('\n')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('witness', type=Path)
    parser.add_argument('package_receipt', type=Path)
    parser.add_argument('source')
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    review(args.witness, args.package_receipt, args.source, args.output)
