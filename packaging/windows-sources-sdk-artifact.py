#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify an exact same-run Windows-2022 Sources SDK handoff before 2025 runtime QA.

This receives only a disposable build artifact, not a publishable installer.
The existing stage verifier independently checks the native inputs, SDK pins,
binary and notice inventory against the current protected source checkout.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import runpy
import stat
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
STAGE = runpy.run_path(str(ROOT / 'packaging/audio-sources/stage-desktop-sources.py'))
DLL = 'ocf_desktop_audio_sources.dll'
RECEIPT = 'bridge-receipt.json'
MAX_ARCHIVE = 256 * 1024 * 1024
MAX_METADATA = 64 * 1024
MAX_NOTICE = 4 * 1024 * 1024
MAX_DLL = 128 * 1024 * 1024
RESERVED_WINDOWS_NAMES = {'con', 'prn', 'aux', 'nul', *[f'com{i}' for i in range(1, 10)], *[f'lpt{i}' for i in range(1, 10)]}
NOTICE = re.compile(r'notices/(?:mega-sdk-license\.txt|vcpkg/[A-Za-z0-9][A-Za-z0-9_.+-]*\.txt)\Z')


def require(ok, message):
    if not ok:
        raise ValueError(message)


def unique(pairs):
    result = {}
    for key, val in pairs:
        require(key not in result, 'Duplicate SDK artifact metadata field')
        result[key] = val
    return result


def read_regular(path, maximum):
    require(path.is_file() and not path.is_symlink() and 0 < path.stat().st_size <= maximum,
            'Expected bounded regular SDK artifact file')
    return path.read_bytes()


def verify_identity(metadata, *, artifact_id, artifact_digest, source, run, attempt):
    require(all(re.fullmatch(r'[1-9][0-9]*', v) for v in (artifact_id, run, attempt)) and
            re.fullmatch(r'[a-f0-9]{40}', source) and re.fullmatch(r'[a-f0-9]{64}', artifact_digest),
            'Invalid exact SDK artifact identity')
    require(isinstance(metadata, dict) and type(metadata.get('id')) is int and
            str(metadata['id']) == artifact_id and metadata.get('expired') is False and
            metadata.get('name') == f'ocf-windows-sources-bridge-{source}-{run}-{attempt}' and
            metadata.get('digest') == 'sha256:' + artifact_digest and
            type(metadata.get('size_in_bytes')) is int and 0 < metadata['size_in_bytes'] <= MAX_ARCHIVE,
            'SDK artifact metadata does not match exact successful job output')
    workflow = metadata.get('workflow_run')
    require(isinstance(workflow, dict) and type(workflow.get('id')) is int and
            str(workflow['id']) == run and workflow.get('head_sha') == source,
            'SDK artifact belongs to a different protected source or run')


def extract(archive, metadata, output, *, artifact_id, artifact_digest, source, run, attempt):
    verify_identity(metadata, artifact_id=artifact_id, artifact_digest=artifact_digest,
                    source=source, run=run, attempt=attempt)
    require(archive.is_file() and not archive.is_symlink() and
            archive.stat().st_size == metadata['size_in_bytes'], 'Exact SDK ZIP length differs')
    digest = hashlib.sha256()
    with archive.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(block)
    require(digest.hexdigest() == artifact_digest, 'Exact SDK ZIP digest differs')
    require(not output.exists() and not output.is_symlink(), 'Fresh SDK bridge destination required')
    require(not output.parent.is_symlink() and output.parent.parent.is_dir() and
            not output.parent.parent.is_symlink(), 'SDK bridge destination must be runner-owned')
    with ZipFile(archive) as z:
        members = {}
        seen = set()
        total = 0
        for info in z.infolist():
            name = info.filename
            folded = name.rstrip('/').casefold()
            require(folded not in seen and len(seen) < 133,
                    'Duplicate or excessive SDK artifact members')
            seen.add(folded)
            mode = stat.S_IFMT(info.external_attr >> 16)
            if info.is_dir():
                require(name in ('notices/', 'notices/vcpkg/') and mode in (0, stat.S_IFDIR),
                        'Unexpected SDK artifact directory')
                continue
            require((name in (DLL, RECEIPT) or NOTICE.fullmatch(name)) and
                    name.rsplit('/', 1)[-1].split('.', 1)[0].casefold() not in RESERVED_WINDOWS_NAMES,
                    'Unexpected or unsafe SDK artifact member')
            require(mode in (0, stat.S_IFREG) and not (info.flag_bits & 1),
                    'Nonregular or encrypted SDK artifact member')
            limit = MAX_DLL if name == DLL else MAX_NOTICE
            require(0 < info.file_size <= limit, 'Invalid SDK artifact member size')
            total += info.file_size
            require(total <= MAX_ARCHIVE, 'Excessive SDK artifact expanded size')
            members[name] = info
        require(DLL in members and RECEIPT in members and 'notices/mega-sdk-license.txt' in members and
                any(p.startswith('notices/vcpkg/') for p in members), 'Missing SDK artifact contents')
        # Never use extractall() on runner artifacts. Validate the complete
        # bounded path inventory before writing exclusively created files.
        output.mkdir(parents=True)
        for name, info in members.items():
            target = output / name
            target.parent.mkdir(parents=True, exist_ok=True)
            payload = z.read(info)
            require(len(payload) == info.file_size, 'Incomplete SDK artifact member')
            with target.open('xb') as stream:
                stream.write(payload)
    receipt = STAGE['verify'](output, 'windows-x64')
    require(receipt['app_source'] == source, 'SDK bridge receipt identifies another source')
    return receipt


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for key in ('metadata', 'archive', 'output'):
        p.add_argument('--' + key, type=Path, required=True)
    for key in ('artifact-id', 'artifact-digest', 'source', 'run', 'attempt'):
        p.add_argument('--' + key, required=True)
    a = p.parse_args()
    metadata = json.loads(read_regular(a.metadata, MAX_METADATA), object_pairs_hook=unique)
    extract(a.archive, metadata, a.output, artifact_id=a.artifact_id, artifact_digest=a.artifact_digest,
            source=a.source, run=a.run, attempt=a.attempt)
    print('Verified exact same-run VS2022 SDK bridge, source, native inputs and notices on Windows 2025')


if __name__ == '__main__':
    main()
