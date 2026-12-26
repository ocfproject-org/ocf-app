#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only admission for the next versioned private Visual Labs candidate.

No key access, signing, installation or upload. The previous delivered APK is
an explicit trust anchor; updating it deliberately requires independent review.
"""
from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
from zipfile import ZipFile

from check_android_visual_labs_engine import verify_engine

PACKAGE = 'org.ocfproject.ocf.labs'
LABEL = 'OCF Labs'
BASE_VERSION = '0.1.0-labs.11'
BASE_CODE = 5011
BASE_SHA = '65f7b2f1f53dd23fe1b34a14b892cf7bffd879d44554c13f03caa22a8e68c0c3'
CERT_SHA = '768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c'
NEXT_VERSION = '0.1.0-labs.12'
NEXT_CODE = 5012


class AdmissionError(ValueError):
    pass


def stream_sha(f) -> str:
    digest = hashlib.sha256()
    for chunk in iter(lambda: f.read(1024 * 1024), b''):
        digest.update(chunk)
    return digest.hexdigest()


def sha(path: Path) -> str:
    with path.open('rb') as f:
        return stream_sha(f)


def read_badging(text: str) -> tuple[str, int, str]:
    first = text.splitlines()[0] if text else ''
    match = re.match(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'(?: |$)", first)
    if not match or f"application-label:'{LABEL}'" not in text.splitlines():
        raise AdmissionError('Unexpected Labs manifest identity or label')
    return match[1], int(match[2]), match[3]


def check_identity(text: str, code: int, name: str) -> None:
    if read_badging(text) != (PACKAGE, code, name):
        raise AdmissionError('Wrong private Labs package/version')


def assert_signer(text: str) -> None:
    lines = text.splitlines()
    fingerprints = re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([a-fA-F0-9]{64})$', text, re.M)
    if (fingerprints != [CERT_SHA] or 'Number of signers: 1' not in lines
            or 'Verified using v2 scheme (APK Signature Scheme v2): true' not in lines
            or 'Verified using v3 scheme (APK Signature Scheme v3): true' not in lines):
        raise AdmissionError('Expected exactly the historical Labs signer and v2/v3 verification')


def payload_digests(path: Path) -> dict[str, str]:
    with ZipFile(path) as z:
        names = z.namelist()
        if len(names) != len(set(names)):
            raise AdmissionError('Duplicate ZIP members')
        if any(re.fullmatch(r'META-INF/[^/]+\.(SF|RSA|DSA|EC)', n, re.I) for n in names):
            raise AdmissionError('Unexpected v1 signature entries')
        digests = {}
        for name in names:
            with z.open(name) as f:
                digests[name] = stream_sha(f)
        return digests


def check_same_payload(unsigned: Path, signed: Path) -> None:
    if payload_digests(unsigned) != payload_digests(signed):
        raise AdmissionError('Signed APK does not preserve every unsigned payload member')


def run(*args: str) -> str:
    return subprocess.run(args, check=True, text=True, capture_output=True).stdout


def verify_candidate(apk: Path, tools: Path, analyzer: Path, *, signed: bool, source_revision: str, receipt_sha: str) -> None:
    check_identity(run(str(tools/'aapt2'), 'dump', 'badging', str(apk)), NEXT_CODE, NEXT_VERSION)
    # Reuse the existing exact Labs permission/provider policy. No updater.
    manifest = run(str(analyzer), 'manifest', 'print', str(apk))
    import tempfile
    with tempfile.TemporaryDirectory(prefix='ocf-labs-manifest-') as tmp:
        path = Path(tmp)/'manifest.xml'
        path.write_text(manifest, encoding='utf-8')
        run(sys.executable, str(Path(__file__).with_name('check-android-installer-manifest.py')), '--channel', 'labs', str(path))
    run(str(tools/'zipalign'), '-c', '-P', '16', '4', str(apk))
    checked = subprocess.run([str(tools/'apksigner'), 'verify', '--verbose', '--print-certs', str(apk)], capture_output=True, text=True)
    if signed:
        if checked.returncode:
            raise AdmissionError('Signature verification failed')
        assert_signer(checked.stdout)
    elif checked.returncode == 0:
        raise AdmissionError('Expected unsigned candidate before signing')
    # Require a separate exact private-Labs receipt, never a Preview/Play one.
    run(sys.executable, str(Path(__file__).with_name('regular-locale-payload.py')),
        '--channel','private-labs','--app-revision',source_revision,'--version-name',NEXT_VERSION,
        '--version-code',str(NEXT_CODE),'verify','--archive-format','apk',str(apk))
    members = payload_digests(apk)
    if members.get('assets/flutter_assets/assets/locale-package/receipt.json') != receipt_sha:
        raise AdmissionError('Private Labs locale receipt does not match the exact expected digest')
    abis = {m.split('/')[1] for m in members if re.fullmatch(r'lib/[^/]+/[^/]+\.so', m)}
    required = {'libapp.so', 'libflutter.so', 'libocf_engine.so', 'libocf_labs_projectm.so', 'libprojectM-4.so', 'libc++_shared.so'}
    if abis != {'arm64-v8a'} or not all(f'lib/arm64-v8a/{name}' in members for name in required):
        raise AdmissionError('Expected only ARM64 and complete native renderer payload')
    # The package may not advertise Alpha.287 features with a stale Labs
    # engine. Inspect only this native library; do not execute it.
    with tempfile.TemporaryDirectory(prefix='ocf-labs-engine-') as tmp:
        import shutil
        engine = Path(tmp) / 'libocf_engine.so'
        with ZipFile(apk) as z, z.open('lib/arm64-v8a/libocf_engine.so') as src, engine.open('xb') as dst:
            shutil.copyfileobj(src, dst)
        try:
            verify_engine(engine, tools.parent.parent)
        except ValueError as exc:
            raise AdmissionError(str(exc)) from exc



def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--historical', required=True, type=Path)
    parser.add_argument('--unsigned', type=Path)
    parser.add_argument('--signed', type=Path)
    parser.add_argument('--source-revision')
    parser.add_argument('--receipt-sha256')
    args = parser.parse_args()
    if args.signed and not args.unsigned:
        parser.error('--signed requires exact --unsigned package')
    if args.unsigned and (not re.fullmatch(r'[a-f0-9]{40}', args.source_revision or '') or
                          not re.fullmatch(r'[a-f0-9]{64}', args.receipt_sha256 or '')):
        parser.error('Candidate requires exact source revision and private Labs receipt SHA-256')
    try:
        sdk = Path(os.environ['ANDROID_HOME'])
        tools = sdk/'build-tools/36.0.0'
        analyzer = Path(os.environ.get('APKANALYZER', str(sdk/'cmdline-tools/latest/bin/apkanalyzer')))
        if sha(args.historical) != BASE_SHA:
            raise AdmissionError('Historical base SHA-256 differs from verified Labs .11')
        check_identity(run(str(tools/'aapt2'), 'dump', 'badging', str(args.historical)), BASE_CODE, BASE_VERSION)
        assert_signer(run(str(tools/'apksigner'), 'verify', '--verbose', '--print-certs', str(args.historical)))
        if not args.unsigned:
            print(NEXT_VERSION, NEXT_CODE)
            return 0
        verify_candidate(args.unsigned, tools, analyzer, signed=False, source_revision=args.source_revision, receipt_sha=args.receipt_sha256)
        print(f'UNSIGNED_LABS_LINEAGE_PASS {NEXT_VERSION} {NEXT_CODE} {sha(args.unsigned)}')
        if args.signed:
            verify_candidate(args.signed, tools, analyzer, signed=True, source_revision=args.source_revision, receipt_sha=args.receipt_sha256)
            check_same_payload(args.unsigned, args.signed)
            print(f'SIGNED_LABS_LINEAGE_PASS {NEXT_VERSION} {NEXT_CODE} {sha(args.signed)}')
    except (AdmissionError, OSError, subprocess.CalledProcessError, KeyError) as exc:
        # Avoid dumping subprocess output or any environment values.
        print(f'Visual Labs lineage rejected: {type(exc).__name__}: {exc if isinstance(exc, AdmissionError) else "verification failed"}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
