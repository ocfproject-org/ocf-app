#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Patch only the exact disposable vcpkg helper for held offline codegen proof."""
import argparse
import hashlib
import os
from pathlib import Path
import subprocess

HERE = Path(__file__).resolve().parent
REGISTRY = '7147ac1294ef9647e8679e1183ac440a5d0a63b7'
HELPER = Path('ports/vcpkg-get-python-packages/x_vcpkg_get_python_packages.cmake')
HELPER_SHA256 = '1a42f1c2ae6178563d085bd03f90042316fd1e349d0e92ebc0ae346dedbb45af'
ANGLE = 'ports/angle/portfile.cmake'
ANGLE_BLOB = '97e4c6b908abcae4a77fc939c5e6481fb7cb0e25'
ANCHOR = '    get_filename_component(python_dir "${arg_PYTHON_EXECUTABLE}" DIRECTORY)'


def literal(path):
    value = path.as_posix()
    if any(c in value for c in ('"', '$', ';', '\n', '\r', '\\')):
        raise ValueError('Unexpected CMake path characters')
    return '"' + value + '"'


def patch_helper(original, vcpkg, wheelhouse, installer):
    if hashlib.sha256(original).hexdigest() != HELPER_SHA256:
        raise ValueError('Pinned vcpkg helper bytes differ')
    ending = '\r\n' if b'\r\n' in original else '\n'
    text = original.decode('utf-8').replace('\r\n', '\n')
    if text.count(ANCHOR) != 1:
        raise ValueError('Expected one exact codegen helper injection site')
    block = '''
    # OCF held offline qualification, in disposable registry only.
    if(NOT CMAKE_HOST_WIN32 OR NOT "${PORT}" STREQUAL "angle"
        OR NOT "${TARGET_TRIPLET}" STREQUAL "x64-windows-projectm-release"
        OR NOT "${arg_PYTHON_VERSION}" STREQUAL "3"
        OR NOT "${arg_PACKAGES}" STREQUAL "ply"
        OR DEFINED arg_REQUIREMENTS_FILE)
        message(FATAL_ERROR "Unexpected invocation of held offline ANGLE helper")
    endif()
    vcpkg_execute_required_process(
        COMMAND "${arg_PYTHON_EXECUTABLE}" -I -X utf8 OFFLINE_INSTALLER
            --vcpkg VCPKG_ROOT --wheelhouse LOCKED_WHEELHOUSE
        WORKING_DIRECTORY "${CURRENT_BUILDTREES_DIR}"
        LOGNAME "ocf-offline-codegen-${TARGET_TRIPLET}")
    set(venv_path "${CURRENT_BUILDTREES_DIR}/${TARGET_TRIPLET}-venv")
    vcpkg_add_to_path(PREPEND "${venv_path}/Scripts")
    set(ENV{VIRTUAL_ENV} "${venv_path}")
    unset(ENV{PYTHONHOME})
    unset(ENV{PYTHONPATH})
    set(${arg_OUT_PYTHON_VAR} "${venv_path}/Scripts/python.exe" PARENT_SCOPE)
    set(${arg_OUT_PYTHON_VAR} "${venv_path}/Scripts/python.exe" CACHE PATH "" FORCE)
    return()
'''
    block = (block.replace('OFFLINE_INSTALLER', literal(installer))
             .replace('VCPKG_ROOT', literal(vcpkg))
             .replace('LOCKED_WHEELHOUSE', literal(wheelhouse)))
    return text.replace(ANCHOR, ANCHOR + '\n' + block).replace('\n', ending).encode('utf-8')


def prepare(vcpkg, wheelhouse):
    if os.name != 'nt' or os.environ.get('RUNNER_OS') != 'Windows' or os.environ.get('RUNNER_ARCH') != 'X64':
        raise ValueError('Expected disposable Windows x64 worker')
    scratch = Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    if not vcpkg.is_relative_to(scratch) or not wheelhouse.is_relative_to(scratch):
        raise ValueError('Expected isolated runner scratch')
    def git(*args):
        return subprocess.check_output(['git', '-C', str(vcpkg), *args], timeout=30)
    if git('rev-parse', 'HEAD').decode().strip() != REGISTRY:
        raise ValueError('Wrong pinned vcpkg registry')
    if git('rev-parse', 'HEAD:' + ANGLE).decode().strip() != ANGLE_BLOB:
        raise ValueError('Wrong ANGLE dependency recipe')
    original = git('show', 'HEAD:' + HELPER.as_posix())
    path = vcpkg / HELPER
    if path.read_bytes().replace(b'\r\n', b'\n') != original.replace(b'\r\n', b'\n'):
        raise ValueError('Registry helper already differs from exact source')
    patched = patch_helper(original, vcpkg, wheelhouse, HERE / 'install-offline-codegen.py')
    path.write_bytes(patched)
    print('Pinned disposable ANGLE helper bound to verified offline installer; ordinary registry unchanged.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vcpkg', type=Path, required=True)
    parser.add_argument('--wheelhouse', type=Path, required=True)
    args = parser.parse_args()
    prepare(args.vcpkg.resolve(strict=True), args.wheelhouse.resolve(strict=True))
