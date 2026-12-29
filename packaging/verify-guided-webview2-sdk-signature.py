#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Hosted Windows signature-only proof: fixed official SDK bytes, no extraction."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

PACKAGE = 'Microsoft.Web.WebView2'
VERSION = '1.0.2903.40'
FILENAME = 'microsoft.web.webview2.1.0.2903.40.nupkg'
URL = ('https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/'
       '1.0.2903.40/microsoft.web.webview2.1.0.2903.40.nupkg')
CATALOG = ('https://api.nuget.org/v3/catalog0/data/2024.11.18.06.53.26/'
           'microsoft.web.webview2.1.0.2903.40.json')
SIZE = 8769233
SHA256 = 'ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74'
SHA512 = 'pDLSrpyma3xyOGXlw3Aowy7XceBdeJbukZzKLVdPCFvyfnn8PrCLylMn6c456ja0TcOOal8IdQCVONDRU2OGkw=='
AUTHOR = '566a31882be208be4422f7cfd66ed09f5d4524a5994f50ccc8b05ec0528c1353'
REPOSITORY = '1f4b311d9acc115c8dc8018b5a49e00fce6da8e2855f9f014ca6f34570bc482d'
MAX_LOG = 128 * 1024
HEX64 = re.compile(r'[a-f0-9]{64}')
HASH_LINE = re.compile(r'^\s*(?:trace:\s*)?SHA256 hash:\s*([a-fA-F0-9]{64})\s*$', re.M)
CONFIG = '''<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <packageSources><clear /></packageSources>
  <config><add key="signatureValidationMode" value="require" /></config>
</configuration>
'''

def verify_archive(path):
    # No zip extraction, assembly loading or post-install scripts.
    if path.is_symlink() or not path.is_file() or path.stat().st_size != SIZE:
        raise ValueError('archive size differs')
    h256 = hashlib.sha256()
    h512 = hashlib.sha512()
    with path.open('rb') as stream:
        for part in iter(lambda: stream.read(1 << 20), b''):
            h256.update(part)
            h512.update(part)
    if h256.hexdigest() != SHA256 or base64.b64encode(h512.digest()).decode() != SHA512:
        raise ValueError('archive digest differs')

def fingerprints(block):
    result = list(dict.fromkeys(x.lower() for x in HASH_LINE.findall(block)))
    if not 1 <= len(result) <= 16:
        raise ValueError('missing/bounds certificate chain')
    return result

def verify_output(raw, exit_code):
    # Exit code from the trusted verifier is mandatory; a success string
    # never overrides a warning, failed trust chain, or an unexpected log.
    if exit_code != 0 or not 0 < len(raw) <= MAX_LOG:
        raise ValueError('NuGet verification failed or output exceeded bounds')
    text = raw.decode('utf-8', errors='strict').replace('\r\n', '\n')
    if re.search(r'(?im)\bNU\d{4}\b|^\s*(?:warn(?:ing)?|error)\s*:|not trusted|not valid|no timestamp|revocation.*(?:unknown|offline|failed)|signature.*(?:invalid|failed)|verification.*(?:failed|unsupported)', text):
        raise ValueError('NuGet verification warning or trust error')
    success = re.compile(r"^\s*Successfully verified package 'Microsoft\.Web\.WebView2\.1\.0\.2903\.40'\.\s*$", re.I | re.M)
    if len(success.findall(text)) != 1:
        raise ValueError('missing exact successful package verification')
    a = re.search(r'(?im)^\s*Verifying the author primary signature with certificate:\s*$', text)
    r = re.search(r'(?im)^\s*Verifying the repository countersignature with certificate:\s*$', text)
    if not a or not r or a.start() >= r.start():
        raise ValueError('missing author or repository verifier sections')
    if 'https://api.nuget.org/v3/index.json' not in text[a.end():r.start()]:
        raise ValueError('missing official NuGet repository service identity')
    # Timestamp headings are emitted by the trusted verifier at detailed
    # verbosity. Unrecognized output is held instead of inferred.
    author = text[a.end():r.start()]
    repo = text[r.end():]
    result = {}
    for role, block, expected, subject in (
        ('author',author,AUTHOR,'Microsoft Corporation'),
        ('repository',repo,REPOSITORY,'NuGet.org Repository by Microsoft')):
        timestamp = re.search(r'(?im)^\s*Timestamp:\s*([^\r\n]{1,80})\s*$',block)
        timestamp_heading = re.search(r"(?im)^\s*Verifying (?:the )?(?:author primary signature|repository countersignature)'s timestamp with timestamping service certificate:\s*$",block)
        if not timestamp or not timestamp_heading or timestamp.start() >= timestamp_heading.start():
            raise ValueError('missing verified timestamp evidence')
        signer = block[:timestamp.start()]
        chain = fingerprints(signer)
        if chain[0] != expected or subject not in signer:
            raise ValueError('unexpected signer certificate')
        stamp_chain = fingerprints(block[timestamp_heading.end():])
        value = timestamp.group(1).strip()
        if not re.fullmatch(r'[A-Za-z0-9 /:.,+\-]{4,80}',value) or not re.search(r'\d{4}',value):
            raise ValueError('unexpected timestamp format')
        result[role] = {'signer_sha256':chain[0], 'chain_sha256':chain,
                        'timestamp_reported':value,'timestamp_chain_sha256':stamp_chain}
    return result

def verifier_environment():
    # Keep Windows process/runtime locations only. Never forward GitHub
    # tokens, NuGet credential-provider/plugin variables or proxy credentials.
    allowed = {'SYSTEMROOT','WINDIR','PATH','PATHEXT','COMSPEC','TEMP','TMP',
               'USERPROFILE','APPDATA','LOCALAPPDATA','PROGRAMDATA',
               'PROGRAMFILES','PROGRAMFILES(X86)','COMMONPROGRAMFILES',
               'COMMONPROGRAMFILES(X86)','SYSTEMDRIVE','NUMBER_OF_PROCESSORS',
               'PROCESSOR_ARCHITECTURE','PROCESSOR_IDENTIFIER','OS'}
    env = {key:value for key,value in os.environ.items() if key.upper() in allowed}
    env['NUGET_CERT_REVOCATION_MODE'] = 'online'
    return env

def trusted_executable():
    path = shutil.which('nuget.exe')
    if not path:
        raise ValueError('preinstalled NuGet executable unavailable')
    p = Path(path)
    if not p.is_absolute() or p.is_symlink() or not p.is_file() or not 0 < p.stat().st_size <= 64 << 20:
        raise ValueError('unexpected NuGet executable')
    # Native Windows trust provider, no changes to trusted root store.
    # The executable path enters a process-only environment variable, not
    # interpolated PowerShell code. No user profile/config or credentials.
    ps = Path(os.environ['SystemRoot'])/'System32'/'WindowsPowerShell'/'v1.0'/'powershell.exe'
    command = ("$ErrorActionPreference='Stop';"
               "$p=$env:OCF_GUIDED_NUGET_EXE;"
               "$s=Get-AuthenticodeSignature -LiteralPath $p;"
               "$i=Get-Item -LiteralPath $p;"
               "if($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch '(^|,\\s*)CN=Microsoft Corporation(,|$)' -or $i.VersionInfo.CompanyName -ne 'Microsoft Corporation' -or $i.VersionInfo.ProductName -notmatch 'NuGet'){exit 1};"
               "$i.VersionInfo.FileVersion")
    env=dict(verifier_environment(),OCF_GUIDED_NUGET_EXE=str(p))
    result=subprocess.run([str(ps),'-NoProfile','-NonInteractive','-Command',command],
                          env=env,capture_output=True,timeout=30,check=True)
    version=result.stdout.decode('utf-8',errors='strict').strip()
    if not re.fullmatch(r'\d+(?:\.\d+){1,3}',version):
        raise ValueError('unrecognized NuGet version')
    digest=hashlib.sha256(p.read_bytes()).hexdigest()
    return p,version,digest

def proof(source, out):
    if (os.name != 'nt' or os.environ.get('GITHUB_ACTIONS') != 'true'
            or os.environ.get('RUNNER_OS') != 'Windows'
            or os.environ.get('GITHUB_REPOSITORY') != 'ocfproject-org/ocf-app'
            or re.fullmatch(r'[a-f0-9]{40}',source) is None):
        raise ValueError('expected exact isolated hosted Windows qualification')
    temp=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    expected=temp/'ocf-guided-webview2-sdk-signature-receipt.json'
    if out.resolve() != expected or out.exists():
        raise ValueError('unexpected receipt destination')
    receipt={'schema':1,'source':source,'package':PACKAGE,'version':VERSION,
             'archive_sha256_expected':SHA256,'official_catalog_sha512_expected':SHA512,
             'catalog':CATALOG,'product_route_enabled':False,'source_pin_authorized':False,
             'distribution_authorized':False,'native_build':False,'passed':False}
    stage='trusted-preinstalled-verifier'
    try:
        nuget, version, digest=trusted_executable()
        receipt.update({'nuget_version':version,'nuget_executable_sha256':digest,
                        'nuget_authenticode_microsoft_valid':True})
        with tempfile.TemporaryDirectory(prefix='ocf-guided-sdk-signature-',dir=temp) as folder:
            root=Path(folder);p=root/FILENAME
            stage='official-byte-identity'
            curl=Path(os.environ['SystemRoot'])/'System32'/'curl.exe'
            result=subprocess.run([str(curl),'-q','--proto','=https','--tlsv1.2','--fail','--silent',
                        '--show-error','--connect-timeout','15','--max-time','90',
                        '--max-filesize',str(SIZE),'--output',str(p),'--write-out','%{http_code}',URL],
                        env=verifier_environment(),capture_output=True,timeout=100,check=True)
            if result.stdout!=b'200':
                raise ValueError('unexpected official feed response')
            verify_archive(p)
            receipt.update({'archive_bytes':SIZE,'archive_hashes_verified':True})
            config=root/'NuGet.Config';config.write_text(CONFIG,encoding='utf-8')
            stage='trusted-nuget-signature-and-timestamps'
            # No restore/install. Revocation policy is explicitly online, no
            # untrusted-root bypass, and a fresh isolated NuGet config.
            env=verifier_environment()
            result=subprocess.run([str(nuget),'verify','-Signatures',str(p),
                        '-CertificateFingerprint',AUTHOR.upper(),'-Verbosity','detailed',
                        '-NonInteractive','-ForceEnglishOutput','-ConfigFile',str(config)],
                        cwd=root,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                        timeout=150,check=False)
            raw=result.stdout
            receipt['nuget_log_sha256']=hashlib.sha256(raw).hexdigest()
            receipt['nuget_exit_code']=result.returncode
            receipt['nuget_diagnostic_codes']=sorted(set(re.findall(r'\bNU[0-9]{4}\b',raw.decode('utf-8',errors='replace'))))[:32]
            receipt['signer_and_timestamp_chains']=verify_output(raw,result.returncode)
            receipt['passed']=True
    except (OSError,ValueError,KeyError,subprocess.SubprocessError):
        receipt['held_at']=stage
    with out.open('x',encoding='utf-8') as stream:
        json.dump(receipt,stream,sort_keys=True,indent=2)
        stream.write('\n')
    if not receipt['passed']:
        raise SystemExit('Held signature-only qualification: '+stage)
    print('Trusted exact package signature-only proof passed; product admission unchanged')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('source')
    cli.add_argument('receipt',type=Path)
    args=cli.parse_args()
    proof(args.source,args.receipt)
