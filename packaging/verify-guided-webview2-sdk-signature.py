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
import runpy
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
# Require mode needs an explicit trusted signer allowlist. Both certificate
# pins were independently reviewed before this diagnostic; the official NuGet
# schema lists these exact Microsoft and nuget.org signer fingerprints.
# Clear inherited signers and sources, never trust an untrusted root.
CONFIG = f'''<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <packageSources><clear /></packageSources>
  <config><add key="signatureValidationMode" value="require" /></config>
  <trustedSigners>
    <clear />
    <author name="microsoft">
      <certificate fingerprint="{AUTHOR.upper()}" hashAlgorithm="SHA256" allowUntrustedRoot="false" />
    </author>
    <repository name="nuget.org" serviceIndex="https://api.nuget.org/v3/index.json">
      <certificate fingerprint="{REPOSITORY.upper()}" hashAlgorithm="SHA256" allowUntrustedRoot="false" />
    </repository>
  </trustedSigners>
</configuration>
'''

def verify_config(path):
    # Only the exact fixed temporary config can reach the trusted verifier.
    # No user/machine signer settings, extra feed, roots or mutable defaults.
    expected=CONFIG.encode('utf-8')
    if (path.is_symlink() or not path.is_file() or path.stat().st_size!=len(expected)
            or path.read_bytes()!=expected):
        raise ValueError('fixed trusted signer config differs')
    return hashlib.sha256(expected).hexdigest()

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

def trusted_candidate():
    # The exact windows-2022 runner image publishes NuGet.CommandLine as a
    # preinstalled Chocolatey package. Prefer its fixed actual payload over
    # the Chocolatey PATH shim, which is not the Microsoft NuGet executable.
    # Presence alone is NEVER trust: the same metadata/AuthentiCode checks
    # below must pass. No installation, updater, or arbitrary alternate URL.
    programdata = Path(os.environ.get('ProgramData', r'C:\ProgramData'))
    direct = programdata/'chocolatey'/'lib'/'NuGet.CommandLine'/'tools'/'nuget.exe'
    shim = programdata/'chocolatey'/'bin'/'nuget.exe'
    if direct.is_file():
        p, location = direct, 'runner-chocolatey-package-payload'
    else:
        found = shutil.which('nuget.exe')
        if not found:
            raise ValueError('verifier-missing')
        p, location = Path(found), 'preinstalled-path-direct'
        if os.path.normcase(str(p)) == os.path.normcase(str(shim)):
            raise ValueError('chocolatey-shim-without-direct-payload')
    if (not p.is_absolute() or p.is_symlink() or getattr(os.path,'isjunction',lambda _:False)(p)
            or not p.is_file() or not 0 < p.stat().st_size <= 64 << 20):
        raise ValueError('unexpected-verifier-file')
    return p, location


def hosted_powershell():
    # This workflow already runs with the preinstalled PowerShell 7 host on
    # windows-2022. Do not start the unrelated legacy Windows PowerShell 5.1
    # engine that twice timed out before reading even file version metadata.
    # No PATH search, install, alternate executable or trust fallback.
    root = Path(os.environ['ProgramFiles'])/'PowerShell'/'7'
    ps=root/'pwsh.exe'
    modules=root/'Modules'
    if (not ps.is_absolute() or ps.is_symlink() or not ps.is_file()
            or not modules.is_dir() or modules.is_symlink()
            or any(getattr(os.path,'isjunction',lambda _:False)(p) for p in (root,ps,modules))):
        raise ValueError('preinstalled-powershell7-missing')
    return ps, modules


def probe_json(ps, command, env, timeout):
    # Explicitly close stdin so a noninteractive helper cannot wait on the
    # outer workflow's inherited input stream. The fixed shell receives no
    # GitHub credentials, profile or user-provided module search paths.
    result=subprocess.run([str(ps),'-NoLogo','-NoProfile','-NonInteractive','-Command',command],
                          env=env,stdin=subprocess.DEVNULL,capture_output=True,
                          timeout=timeout,check=True)
    if not 0 < len(result.stdout) <= 8192:
        raise ValueError('verifier-probe-output-bounds')
    value=json.loads(result.stdout.decode('utf-8',errors='strict'))
    if not isinstance(value,dict):
        raise ValueError('verifier-probe-output-format')
    return value


def trusted_executable(receipt):
    # Report bounded stage codes without arbitrary filesystem paths, tool
    # output, environment values or untrusted executable metadata.
    try:
        p, location = trusted_candidate()
    except (OSError,ValueError) as exc:
        status = str(exc)
        receipt['verifier_preflight_status'] = status if status in (
            'verifier-missing','chocolatey-shim-without-direct-payload','unexpected-verifier-file'
        ) else 'candidate-discovery-failed'
        raise ValueError('trusted verifier discovery failed') from exc
    receipt['verifier_location_class']=location
    try:
        receipt['verifier_candidate_sha256']=hashlib.sha256(p.read_bytes()).hexdigest()
    except OSError as exc:
        receipt['verifier_preflight_status']='candidate-read-failed'
        raise ValueError('verifier candidate read failed') from exc
    try:
        ps, modules=hosted_powershell()
    except (KeyError,OSError,ValueError) as exc:
        receipt['verifier_preflight_status']='preinstalled-powershell7-missing'
        raise ValueError('expected preinstalled PowerShell 7 host') from exc
    receipt['verifier_probe_host']='runner-preinstalled-powershell7'
    env=dict(verifier_environment(),OCF_GUIDED_NUGET_EXE=str(p),
             PSModulePath=str(modules),OCF_GUIDED_PS_MODULES=str(modules),POWERSHELL_TELEMETRY_OPTOUT='1',
             POWERSHELL_UPDATECHECK='Off')
    # This stage cannot read the candidate or call Windows trust. A timeout
    # here identifies child shell startup/IPC, not metadata or Authenticode.
    try:
        ready=probe_json(ps,"if($PSVersionTable.PSEdition -ne 'Core' -or $PSVersionTable.PSVersion.Major -ne 7){exit 1};[Console]::Write('{\"Ready\":true}')",env,10)
        if ready != {'Ready':True}:
            raise ValueError('unexpected startup marker')
    except subprocess.TimeoutExpired as exc:
        receipt['verifier_preflight_status']='powershell7-startup-timeout'
        raise ValueError('preinstalled PowerShell startup timeout') from exc
    except (OSError,ValueError,subprocess.SubprocessError) as exc:
        receipt['verifier_preflight_status']='powershell7-startup-failed'
        raise ValueError('preinstalled PowerShell startup failed') from exc
    receipt['verifier_probe_startup_verified']=True
    # FileVersionInfo reads file resources, not executable code, and avoids
    # the filesystem provider and its module initialization in Get-Item.
    metadata = ("$ErrorActionPreference='Stop';$env:PSModulePath=$env:OCF_GUIDED_PS_MODULES;"
                "$i=[System.Diagnostics.FileVersionInfo]::GetVersionInfo($env:OCF_GUIDED_NUGET_EXE);"
                "[pscustomobject]@{Company=$i.CompanyName;Product=$i.ProductName;"
                "Version=$i.FileVersion}|Microsoft.PowerShell.Utility\\ConvertTo-Json -Compress")
    try:
        info=probe_json(ps,metadata,env,20)
    except subprocess.TimeoutExpired as exc:
        receipt['verifier_preflight_status']='metadata-probe-timeout'
        raise ValueError('verifier metadata probe timeout') from exc
    except (OSError,ValueError,subprocess.SubprocessError) as exc:
        receipt['verifier_preflight_status']='metadata-probe-failed'
        raise ValueError('verifier metadata probe failed') from exc
    version=info.get('Version')
    receipt['verifier_microsoft_company_metadata']=info.get('Company')=='Microsoft Corporation'
    receipt['verifier_nuget_product_metadata']=isinstance(info.get('Product'),str) and 'nuget' in info['Product'].lower()
    if isinstance(version,str) and re.fullmatch(r'\d+(?:\.\d+){1,3}',version):
        receipt['verifier_candidate_version']=version
    else:
        receipt['verifier_preflight_status']='verifier-version-unrecognized'
        raise ValueError('unrecognized NuGet version')
    if not receipt['verifier_microsoft_company_metadata'] or not receipt['verifier_nuget_product_metadata']:
        receipt['verifier_preflight_status']='verifier-product-metadata-mismatch'
        raise ValueError('unexpected verifier product metadata')
    # Native Windows trust provider can need network revocation checks. The
    # previous 30s aggregate probe held before archive download. Give this
    # separate trust-only operation a bounded 120s, never disable validation.
    auth = ("$ErrorActionPreference='Stop';$env:PSModulePath=$env:OCF_GUIDED_PS_MODULES;"
            "$s=Microsoft.PowerShell.Security\\Get-AuthenticodeSignature -LiteralPath $env:OCF_GUIDED_NUGET_EXE;"
            "$cert=$s.SignerCertificate;"
            "$fingerprint=if($cert){[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($cert.RawData)).Replace('-','').ToLowerInvariant()}else{''};"
            "[pscustomobject]@{Status=$s.Status.ToString();"
            "MicrosoftSigner=[bool]($cert -and $cert.Subject -match '(^|,\\s*)CN=Microsoft Corporation(,|$)');"
            "Fingerprint=$fingerprint}|Microsoft.PowerShell.Utility\\ConvertTo-Json -Compress")
    try:
        result=probe_json(ps,auth,env,120)
    except subprocess.TimeoutExpired as exc:
        receipt['verifier_preflight_status']='authenticode-probe-timeout'
        raise ValueError('trusted verifier Authenticode timeout') from exc
    except (OSError,ValueError,subprocess.SubprocessError) as exc:
        receipt['verifier_preflight_status']='authenticode-probe-failed'
        raise ValueError('trusted verifier Authenticode probe failed') from exc
    status=result.get('Status')
    receipt['verifier_authenticode_status']=status if status in (
        'Valid','UnknownError','NotSigned','HashMismatch','NotTrusted','NotSupported','Incompatible'
    ) else 'Unrecognized'
    receipt['verifier_microsoft_authenticode_signer']=result.get('MicrosoftSigner') is True
    fingerprint=result.get('Fingerprint')
    if isinstance(fingerprint,str) and HEX64.fullmatch(fingerprint):
        receipt['verifier_authenticode_certificate_sha256']=fingerprint
    if (status!='Valid' or not receipt['verifier_microsoft_authenticode_signer']
            or not isinstance(fingerprint,str) or not HEX64.fullmatch(fingerprint)):
        receipt['verifier_preflight_status']='authenticode-not-admitted'
        raise ValueError('trusted Microsoft Authenticode not verified')
    receipt['verifier_preflight_status']='trusted-preinstalled-verifier-verified'
    return p,version,receipt['verifier_candidate_sha256']

def held_package_sdk_scope(source):
    """Separate, credential-free input for the exact held installer test.

    No production mark is accepted and the existing native-proof stage is
    not impersonated. The workflow separately verifies live draft metadata
    before entering this step; recheck the immutable event locally here.
    """
    env = os.environ
    if (env.get('OCF_HELD_GUIDED_PACKAGE_SDK_INPUT') != '1'
            or env.get('GITHUB_JOB') != 'windows-package'
            or env.get('GITHUB_ACTIONS') != 'true'
            or env.get('GITHUB_REPOSITORY') != 'ocfproject-org/ocf-app'
            or env.get('GITHUB_EVENT_NAME') != 'pull_request'
            or env.get('RUNNER_ENVIRONMENT') != 'github-hosted'
            or env.get('RUNNER_OS') != 'Windows'
            or env.get('OCF_DESKTOP_GUIDED_HOST_PROOF')):
        return False
    try:
        path = Path(env['GITHUB_EVENT_PATH'])
        if not path.is_file() or path.stat().st_size > 2 << 20:
            return False
        route = runpy.run_path(str(Path(__file__).with_name('route-guided-desktop-successor.py')))
        selected = route['select'](json.loads(path.read_bytes()), env.get('GITHUB_RUN_ATTEMPT'))
        return selected == {'platform': 'windows-package', 'source': source,
                            'webview2_sha256': SHA256}
    except (OSError, ValueError, KeyError, TypeError):
        return False

def held_archive_destination(temp, requested, source):
    if requested is None:
        return None
    # Only explicit held native or exact held installer-input proof can
    # retain the verified archive. No production mark, arbitrary destination,
    # user-provided hash, rerun or replacement file.
    expected=temp/FILENAME
    native = (os.environ.get('OCF_DESKTOP_GUIDED_HOST_PROOF') == '1'
              and not os.environ.get('OCF_HELD_GUIDED_PACKAGE_SDK_INPUT'))
    ordinary=runpy.run_path(str(Path(__file__).with_name('guided-desktop-ordinary-review.py')))['protected_build_scope'](Path(__file__).resolve().parents[1],source,'windows',os.environ)
    if ((not ordinary and os.environ.get('GITHUB_RUN_ATTEMPT')!='1')
            or not (native or held_package_sdk_scope(source) or ordinary)
            or os.environ.get('OCF_DESKTOP_GUIDED_PRODUCTION')
            or os.environ.get('OCF_DESKTOP_GUIDED_HOST_PRODUCTION')
            or os.environ.get('REVIEWED_SOURCE')!=source
            or os.environ.get('REVIEWED_SDK_HASH')!=SHA256
            or requested.resolve()!=expected or requested.is_symlink()
            or requested.exists()):
        raise ValueError('unexpected held native archive destination or identity')
    return expected


def retain_verified_archive(source, destination):
    # Only called after full actual NuGet verification. Preserve exactly the
    # signed archive, no extraction or package code execution here. Independently
    # rehash both input and output (CMake stages only its fixed file allowlist).
    verify_archive(source)
    created=False
    try:
        with destination.open('xb') as output:
            created=True
            with source.open('rb') as stream:
                shutil.copyfileobj(stream,output,1 << 20)
        verify_archive(destination)
    except (OSError,ValueError):
        if created:
            destination.unlink(missing_ok=True)
        raise


def proof(source, out, *, held_native_archive=None):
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
    stage='held-native-input-destination' if held_native_archive is not None else 'trusted-preinstalled-verifier'
    try:
        destination=held_archive_destination(temp,held_native_archive,source)
        if destination is not None:
            receipt.update({'held_native_input_only':True,'held_native_archive_verified':False})
        stage='trusted-preinstalled-verifier'
        nuget, version, digest=trusted_executable(receipt)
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
            stage='fixed-trusted-signer-config'
            config=root/'NuGet.Config'
            with config.open('xb') as stream:
                stream.write(CONFIG.encode('utf-8'))
            receipt['nuget_config_sha256']=verify_config(config)
            receipt['nuget_fixed_signer_config_verified']=True
            stage='trusted-nuget-signature-and-timestamps'
            if nuget.is_symlink() or not nuget.is_file() or not 0 < nuget.stat().st_size <= 64 << 20 or hashlib.sha256(nuget.read_bytes()).hexdigest() != digest:
                raise ValueError('trusted verifier identity changed before use')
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
            if destination is not None:
                stage='retain-exact-held-native-input'
                retain_verified_archive(p,destination)
                receipt.update({'held_native_archive_verified':True,'held_native_archive_sha256':SHA256})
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
    cli.add_argument('--held-native-archive',type=Path)
    args=cli.parse_args()
    proof(args.source,args.receipt,held_native_archive=args.held_native_archive)
