#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Capture the actual disposable ANGLE codegen environment, not workstation Python.

Only portable sanitized graph data is exported. A graph is not proof of offline
rebuild, corresponding-source distribution, product activation, or publication.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import zipfile

TRIPLET = 'x64-windows-projectm-release'
REGISTRY = '7147ac1294ef9647e8679e1183ac440a5d0a63b7'
EMBED_ARCHIVE_SHA512 = ('d72d4f036c4dd563c4ac15c7162bf63406d3fd83a44877300ff87e4168f211d66b82'
                        '09fdd3ad39ea549b8bc46c092b4ecab3b24b0da2f8950e0e5642828e99f2')


def identity(executable):
    code = ('import json,platform,sys;print(json.dumps({"executable":sys.executable,'
            '"base_executable":sys._base_executable,"prefix":sys.prefix,'
            '"base_prefix":sys.base_prefix,"system":platform.system(),'
            '"machine":platform.machine(),"python":platform.python_version()}))')
    raw = subprocess.check_output([str(executable), '-I', '-c', code], timeout=30)
    if len(raw) > 16384:
        raise ValueError('Interpreter identity exceeded bound')
    return json.loads(raw)


def equal_path(first, second):
    return os.path.normcase(os.path.realpath(first)) == os.path.normcase(os.path.realpath(second))


def stream_digest(stream, algorithm):
    digest = hashlib.new(algorithm)
    for block in iter(lambda: stream.read(1024 * 1024), b''):
        digest.update(block)
    return digest.hexdigest()


def verify_copied_embedded_runtime(vcpkg, root, codegen, bootstrap, actual, base):
    """Prove the alternative CPython prefix only for vcpkg's pinned copied stdlib.

    The pinned vcpkg virtualenv helper explicitly copies the embedded stdlib zip
    into Scripts; CPython 3.14.2 getpath.py prefers a zip beside the loaded DLL
    when determining base_prefix. Require independent origin and byte witnesses.
    """
    expected = vcpkg / 'downloads' / 'tools' / 'python' / 'python-3.14.2-x64-1'
    archive = vcpkg / 'downloads' / 'python-3.14.2-embed-amd64.zip'
    config = {}
    for line in (root / 'pyvenv.cfg').read_text(encoding='utf-8').splitlines():
        key, delimiter, value = line.partition('=')
        if delimiter:
            key = key.strip().lower()
            if key in config:
                raise ValueError('Duplicate virtualenv configuration key')
            config[key] = value.strip()
    checks = {
        'pinned-bootstrap-location': equal_path(bootstrap, expected / 'python.exe'),
        'pinned-bootstrap-prefix': equal_path(base['prefix'], expected),
        'copied-stdlib-prefix': equal_path(actual['base_prefix'], codegen.parent),
        'pinned-python-version': actual['python'] == base['python'] == '3.14.2',
        'config-home': equal_path(config.get('home', ''), expected),
        'config-base-executable': equal_path(config.get('base-executable', ''), bootstrap),
        'config-base-prefix': equal_path(config.get('base-prefix', ''), expected),
        'config-isolation': config.get('include-system-site-packages', '').lower() == 'false',
    }
    failed = sorted(name for name, passed in checks.items() if not passed)
    if failed:
        raise ValueError('Copied embedded runtime identity mismatch: ' + ', '.join(failed))
    with archive.open('rb') as stream:
        if stream_digest(stream, 'sha512') != EMBED_ARCHIVE_SHA512:
            raise ValueError('Pinned embedded Python archive hash mismatch')
    with zipfile.ZipFile(archive) as source:
        for member in ('python.exe', 'python314.dll', 'python314.zip'):
            digest = hashlib.sha256(source.read(member)).hexdigest()
            paths = [expected / member]
            if member != 'python.exe':
                paths.append(codegen.parent / member)
            for target in paths:
                with target.open('rb') as stream:
                    if stream_digest(stream, 'sha256') != digest:
                        raise ValueError('Copied embedded Python byte mismatch: ' + member)
    return True


def validate_identity(codegen, bootstrap, actual, base, *, copied_runtime_proof=None):
    for row in (actual, base):
        if (row.get('system') != 'Windows' or str(row.get('machine')).lower() not in {'amd64', 'x86_64'}
                or not re.fullmatch(r'3\.\d+\.\d+', str(row.get('python')))):
            raise ValueError('Expected genuine Windows x64 Python interpreter')
    checks = {
        'actual-codegen-executable': equal_path(actual['executable'], codegen),
        'actual-bootstrap-executable': equal_path(actual['base_executable'], bootstrap),
        'base-executable': equal_path(base['executable'], bootstrap),
        'base-self-executable': equal_path(base['base_executable'], bootstrap),
        'base-prefix-agreement': equal_path(actual['base_prefix'], base['prefix']),
        'base-self-prefix': equal_path(base['prefix'], base['base_prefix']),
        'distinct-virtual-prefix': not equal_path(actual['prefix'], base['prefix']),
        'python-version-agreement': actual['python'] == base['python'],
    }
    failed = sorted(name for name, passed in checks.items() if not passed)
    if failed == ['base-prefix-agreement'] and copied_runtime_proof is not None:
        if copied_runtime_proof() is True:
            return
    if failed:
        # Fixed constraint names only; never expose raw runner paths or graphs.
        raise ValueError('Codegen virtual environment identity mismatch: ' + ', '.join(failed))


def inspect_environment(executable, output):
    # Isolated mode ignores PYTHONIOENCODING. Explicit -X utf8 also applies
    # to Windows redirected stdout containing non-ASCII package descriptions.
    prefix = [str(executable), '-I', '-X', 'utf8', '-m', 'pip']
    subprocess.run(prefix + ['check'], check=True, stdout=subprocess.DEVNULL, timeout=60)
    with output.open('xb') as stream:
        subprocess.run(prefix + ['inspect', '--local'], stdout=stream, check=True, timeout=60)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vcpkg', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    if os.name != 'nt' or os.environ.get('RUNNER_OS') != 'Windows' or os.environ.get('RUNNER_ARCH') != 'X64':
        raise ValueError('Run only on the reviewed disposable hosted Windows x64 runner')
    vcpkg = args.vcpkg.resolve(strict=True)
    scratch = Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    if not vcpkg.is_relative_to(scratch) or not args.output.resolve().is_relative_to(scratch):
        raise ValueError('Expected isolated runner scratch')
    source = subprocess.check_output(['git', '-C', str(vcpkg), 'rev-parse', 'HEAD'], text=True, timeout=30).strip()
    if source != REGISTRY:
        raise ValueError('Incorrect registry revision')
    angle = vcpkg / 'ports' / 'angle' / 'portfile.cmake'
    if 'x_vcpkg_get_python_packages(PYTHON_VERSION "3" OUT_PYTHON_VAR "PYTHON3" PACKAGES ply)' not in angle.read_text():
        raise ValueError('Unexpected ANGLE code generation recipe')
    root = vcpkg / 'buildtrees' / 'angle' / (TRIPLET + '-venv')
    codegen = root / 'Scripts' / 'python.exe'
    if not codegen.is_file() or not (root / 'pyvenv.cfg').is_file():
        raise ValueError('Actual ANGLE-generated virtual environment not retained')
    actual = identity(codegen)
    bootstrap = Path(actual['base_executable']).resolve(strict=True)
    base = identity(bootstrap)
    validate_identity(codegen, bootstrap, actual, base, copied_runtime_proof=
                      lambda: verify_copied_embedded_runtime(vcpkg, root, codegen, bootstrap, actual, base))
    if not equal_path(actual['prefix'], root):
        raise ValueError('Codegen virtual environment root differs from actual ANGLE build path')
    if args.output.exists():
        raise ValueError('Output must be new')
    with tempfile.TemporaryDirectory(prefix='ocf-private-pip-inspect-', dir=scratch) as private:
        paths = []
        for label, executable in [('bootstrap', bootstrap), ('codegen', codegen)]:
            out = Path(private) / (label + '.json')
            inspect_environment(executable, out)
            paths.append(out)
        subprocess.run([sys.executable, str(Path(__file__).with_name('capture-codegen-graph.py')),
                        '--bootstrap', str(paths[0]), '--codegen', str(paths[1]), '--output', str(args.output)], check=True, timeout=60)
    print('Actual ANGLE Windows x64 bootstrap and codegen graphs captured; offline rebuild and publication remain held.')


if __name__ == '__main__':
    main()
