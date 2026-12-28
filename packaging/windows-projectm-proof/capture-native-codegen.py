#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Capture the actual disposable ANGLE codegen environment, not workstation Python.

Only portable sanitized graph data is exported. A graph is not proof of offline
rebuild, corresponding-source distribution, product activation, or publication.
"""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

TRIPLET = 'x64-windows-projectm-release'
REGISTRY = '7147ac1294ef9647e8679e1183ac440a5d0a63b7'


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


def validate_identity(codegen, bootstrap, actual, base):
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
    if failed:
        # Fixed constraint names only; never expose raw runner paths or graphs.
        raise ValueError('Codegen virtual environment identity mismatch: ' + ', '.join(failed))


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
    validate_identity(codegen, bootstrap, actual, base)
    if not equal_path(actual['prefix'], root):
        raise ValueError('Codegen virtual environment root differs from actual ANGLE build path')
    if args.output.exists():
        raise ValueError('Output must be new')
    with tempfile.TemporaryDirectory(prefix='ocf-private-pip-inspect-', dir=scratch) as private:
        paths = []
        for label, executable in [('bootstrap', bootstrap), ('codegen', codegen)]:
            out = Path(private) / (label + '.json')
            subprocess.run([str(executable), '-I', '-m', 'pip', 'check'], check=True, stdout=subprocess.DEVNULL, timeout=60)
            with out.open('xb') as stream:
                subprocess.run([str(executable), '-I', '-m', 'pip', 'inspect', '--local'], stdout=stream, check=True, timeout=60)
            paths.append(out)
        subprocess.run([sys.executable, str(Path(__file__).with_name('capture-codegen-graph.py')),
                        '--bootstrap', str(paths[0]), '--codegen', str(paths[1]), '--output', str(args.output)], check=True, timeout=60)
    print('Actual ANGLE Windows x64 bootstrap and codegen graphs captured; offline rebuild and publication remain held.')


if __name__ == '__main__':
    main()
