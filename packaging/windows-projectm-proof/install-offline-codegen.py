#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Install only the exact reviewed Windows codegen environments offline.

This runs only inside the disposable held native qualification worker. The
ordinary vcpkg recipe and public product are not changed by this helper.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from windows_renderer_source import verify_codegen_resolution

HERE = Path(__file__).resolve().parent
LOCK = HERE / 'codegen-lock/wheel-lock.json'
GRAPH = HERE / 'codegen-lock/runner-graph.json'
GRAPH_SHA256 = '64de84ae79208bbb41a31bb12425355b32f00ab8abec8f7846fa62f4e33f3f87'
LOCK_SHA256 = '00ada501bfd986cf35b0b19a5f38705b241f9ce47a5deb382da2195adbb2b9e6'
ARCHIVE_SHA512 = ('d72d4f036c4dd563c4ac15c7162bf63406d3fd83a44877300ff87e4168f211d66b82'
                  '09fdd3ad39ea549b8bc46c092b4ecab3b24b0da2f8950e0e5642828e99f2')
TRIPLET = 'x64-windows-projectm-release'
PIP_FROM_WHEEL = ('import runpy,sys;sys.path.insert(0,sys.argv.pop(1));'
                  'runpy.run_module("pip",run_name="__main__")')


def digest(path, algorithm='sha256'):
    h = hashlib.new(algorithm)
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def requirements(graph, lock, label):
    rows = {row['name']: row for row in lock['wheels']}
    result = []
    for item in graph[label]['installed']:
        meta = item['metadata']
        row = rows[meta['name']]
        if row['version'] != meta['version']:
            raise ValueError('Graph differs from locked requirements')
        result.append(row['name'] + '==' + row['version'] + ' --hash=sha256:' + row['sha256'])
    return '\n'.join(sorted(result)) + '\n'


def offline_environment():
    env = {k: v for k, v in os.environ.items()
           if not k.upper().startswith(('PIP_', 'PYTHON', 'VIRTUALENV_'))}
    env.update(PIP_CONFIG_FILE=os.devnull, PIP_NO_INDEX='1',
               PIP_DISABLE_PIP_VERSION_CHECK='1', PIP_NO_CACHE_DIR='1',
               PIP_REQUIRE_HASHES='1', VIRTUALENV_NO_DOWNLOAD='1',
               VIRTUALENV_NO_PERIODIC_UPDATE='1')
    return env


def pip_command(executable, pip_wheel, wheelhouse, requirement):
    return [str(executable), '-I', '-X', 'utf8', '-c', PIP_FROM_WHEEL, str(pip_wheel),
            '--isolated', '--disable-pip-version-check', '--no-cache-dir', 'install',
            '--no-index', '--no-deps', '--require-hashes', '--only-binary=:all:',
            '--find-links', str(wheelhouse), '-r', str(requirement)]


def install(vcpkg, wheelhouse):
    if (os.name != 'nt' or os.environ.get('RUNNER_OS') != 'Windows'
            or os.environ.get('RUNNER_ARCH') != 'X64' or sys.version_info[:3] != (3, 14, 2)):
        raise ValueError('Expected exact disposable Windows x64 embedded Python')
    scratch = Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    if not vcpkg.is_relative_to(scratch) or not wheelhouse.is_relative_to(scratch):
        raise ValueError('Expected disposable runner inputs')
    expected = vcpkg / 'downloads/tools/python/python-3.14.2-x64-1'
    bootstrap = Path(sys.executable).resolve(strict=True)
    if bootstrap != (expected / 'python.exe').resolve(strict=True):
        raise ValueError('Unexpected bootstrap executable')
    archive = vcpkg / 'downloads/python-3.14.2-embed-amd64.zip'
    if digest(archive, 'sha512') != ARCHIVE_SHA512:
        raise ValueError('Pinned embedded archive mismatch')
    with zipfile.ZipFile(archive) as original:
        for name in ('python.exe', 'python314.dll', 'python314.zip'):
            if digest(expected / name) != hashlib.sha256(original.read(name)).hexdigest():
                raise ValueError('Pinned embedded source byte mismatch')
    if (digest(LOCK) != LOCK_SHA256 or digest(GRAPH) != GRAPH_SHA256
            or digest(wheelhouse / 'wheel-lock.json') != LOCK_SHA256):
        raise ValueError('Reviewed codegen lock source mismatch')
    graph = json.loads(GRAPH.read_bytes())
    lock = json.loads(LOCK.read_bytes())
    verify_codegen_resolution(wheelhouse, graph)
    pip_wheel = wheelhouse / next(row['file'] for row in lock['wheels'] if row['name'] == 'pip')
    root = vcpkg / 'buildtrees/angle' / (TRIPLET + '-venv')
    if root.exists():
        raise ValueError('Offline codegen virtualenv must be fresh')
    work = root.parent
    work.mkdir(parents=True, exist_ok=True)
    env = offline_environment()
    for label in ('bootstrap', 'codegen'):
        path = work / ('ocf-' + label + '-locked.txt')
        with path.open('x', encoding='ascii', newline='\n') as stream:
            stream.write(requirements(graph, lock, label))
        if label == 'bootstrap':
            executable = bootstrap
        else:
            # Match pinned vcpkg behavior: copy the embedded stdlib into
            # Scripts before virtualenv creates the redirected interpreter.
            (root / 'Scripts').mkdir(parents=True)
            (expected / 'DLLs').mkdir(exist_ok=True)
            shutil.copyfile(expected / 'python314.zip', root / 'Scripts/python314.zip')
            subprocess.run([str(bootstrap), '-I', '-X', 'utf8', '-m', 'virtualenv',
                            '--no-seed', '--no-download', '--no-periodic-update',
                            '--app-data', str(root / 'data'), str(root)],
                           env=env, check=True, timeout=120)
            executable = root / 'Scripts/python.exe'
        subprocess.run(pip_command(executable, pip_wheel, wheelhouse, path),
                       env=env, check=True, timeout=180)
        subprocess.run([str(executable), '-I', '-X', 'utf8', '-m', 'pip', '--isolated',
                        '--disable-pip-version-check', 'check'], env=env, check=True, timeout=60)
    print('Both exact codegen environments installed from hash-locked wheels without index or seeds.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vcpkg', required=True, type=Path)
    parser.add_argument('--wheelhouse', required=True, type=Path)
    args = parser.parse_args()
    install(args.vcpkg.resolve(strict=True), args.wheelhouse.resolve(strict=True))
