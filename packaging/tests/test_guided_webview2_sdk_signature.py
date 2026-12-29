# SPDX-License-Identifier: Apache-2.0
import base64
import hashlib
import importlib.util
from pathlib import Path
import tempfile
import subprocess
import unittest
from unittest import mock

SPEC=importlib.util.spec_from_file_location('webview2_sdk_signature',
    Path(__file__).resolve().parents[1]/'verify-guided-webview2-sdk-signature.py')
M=importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)
CHAIN='a'*64
STAMP='b'*64

def log():
    return f'''Verifying Microsoft.Web.WebView2.1.0.2903.40
Signature Hash Algorithm: SHA256
Signature type: Author
Verifying the author primary signature with certificate:
  Subject Name: CN=Microsoft Corporation
  SHA256 hash: {M.AUTHOR.upper()}
trace: SHA256 hash: {CHAIN}
Timestamp: 2024-11-10 8:55:00 AM
Verifying author primary signature's timestamp with timestamping service certificate:
  SHA256 hash: {STAMP}
Signature type: Repository
Service index: https://api.nuget.org/v3/index.json
Owners: Microsoft, webview
Verifying the repository countersignature with certificate:
  Subject Name: CN=NuGet.org Repository by Microsoft
  SHA256 hash: {M.REPOSITORY.upper()}
trace: SHA256 hash: {CHAIN}
Timestamp: 2024-11-18 6:50:00 AM
Verifying repository countersignature's timestamp with timestamping service certificate:
  SHA256 hash: {STAMP}
Successfully verified package 'Microsoft.Web.WebView2.1.0.2903.40'.
'''.encode()

class SDKSignatureOnly(unittest.TestCase):
    def test_bounded_archive_exact_identity(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/M.FILENAME
            raw=b'synthetic not a real archive'
            p.write_bytes(raw)
            with mock.patch.multiple(M,SIZE=len(raw),SHA256=hashlib.sha256(raw).hexdigest(),
                 SHA512=base64.b64encode(hashlib.sha512(raw).digest()).decode()):
                M.verify_archive(p)
                p.write_bytes(b'x'+raw[1:])
                with self.assertRaises(ValueError): M.verify_archive(p)
                p.write_bytes(raw+b'!')
                with self.assertRaises(ValueError): M.verify_archive(p)
        self.assertEqual(M.SIZE,8769233)
        self.assertEqual(M.SHA256,'ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74')
        self.assertEqual(M.SHA512,'pDLSrpyma3xyOGXlw3Aowy7XceBdeJbukZzKLVdPCFvyfnn8PrCLylMn6c456ja0TcOOal8IdQCVONDRU2OGkw==')

    def test_both_signers_and_timestamp_chains_required(self):
        v=M.verify_output(log(),0)
        self.assertEqual(v['author']['signer_sha256'],M.AUTHOR)
        self.assertEqual(v['repository']['signer_sha256'],M.REPOSITORY)
        self.assertEqual(v['author']['timestamp_chain_sha256'],[STAMP])
        self.assertEqual(v['repository']['timestamp_chain_sha256'],[STAMP])
        for bad in (
            log().replace(M.AUTHOR.upper().encode(),b'c'*64),
            log().replace(M.REPOSITORY.upper().encode(),b'c'*64),
            log().replace(b'Timestamp: 2024-11-10 8:55:00 AM',b''),
            log().replace(b"Verifying repository countersignature's timestamp with timestamping service certificate:",b''),
            log().replace(b'https://api.nuget.org/v3/index.json',b'https://example.invalid/index.json'),
            log().replace(b"Successfully verified package 'Microsoft.Web.WebView2.1.0.2903.40'.",b'other'),
            log()+b'\nWARNING: certificate revocation unknown',
            log()+b'\nNU3018 certificate chain invalid',
            log()+b'\nerror: timestamp',
            log()+b'\nrepository signature not trusted',
            log()+b'x'*M.MAX_LOG):
            with self.assertRaises(ValueError): M.verify_output(bad,0)
        with self.assertRaises(ValueError): M.verify_output(log(),1)

    def test_direct_preinstalled_payload_preferred_shim_never_executed(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            shim=root/'chocolatey'/'bin'/'nuget.exe';shim.parent.mkdir(parents=True);shim.write_bytes(b'shim')
            direct=root/'chocolatey'/'lib'/'NuGet.CommandLine'/'tools'/'nuget.exe'
            with mock.patch.dict(M.os.environ,{'ProgramData':str(root)},clear=True), mock.patch.object(M.shutil,'which',return_value=str(shim)):
                with self.assertRaisesRegex(ValueError,'shim-without-direct'):
                    M.trusted_candidate()
                direct.parent.mkdir(parents=True);direct.write_bytes(b'synthetic not a trusted executable')
                self.assertEqual(M.trusted_candidate(),(direct,'runner-chocolatey-package-payload'))

    def test_verifier_metadata_and_authenticode_stages_fail_closed(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'nuget.exe';path.write_bytes(b'synthetic tool')
            ready={'Ready':True}
            good={'Company':'Microsoft Corporation','Product':'NuGet','Version':'8.0.1.101'}
            auth={'Status':'Valid','MicrosoftSigner':True,'Fingerprint':'c'*64}
            with mock.patch.dict(M.os.environ,{'SystemRoot':'C:/Windows'},clear=True), mock.patch.object(M,'trusted_candidate',return_value=(path,'runner-chocolatey-package-payload')), mock.patch.object(M,'hosted_powershell',return_value=(Path('C:/Program Files/PowerShell/7/pwsh.exe'),Path('C:/Program Files/PowerShell/7/Modules'))):
                for info,status in (({'Company':'Other','Product':'NuGet','Version':'8.0.1.101'},'verifier-product-metadata-mismatch'),
                                    ({'Company':'Microsoft Corporation','Product':'NuGet','Version':'unknown'},'verifier-version-unrecognized')):
                    receipt={}
                    with mock.patch.object(M,'probe_json',side_effect=[ready,info]) as probe:
                        with self.assertRaises(ValueError): M.trusted_executable(receipt)
                        self.assertEqual(probe.call_count,2)
                    self.assertEqual(receipt['verifier_preflight_status'],status)
                for effects,status,count in (
                    ([subprocess.TimeoutExpired('startup',10)],'powershell7-startup-timeout',1),
                    ([{'Ready':False}],'powershell7-startup-failed',1),
                    ([ready,subprocess.TimeoutExpired('metadata',20)],'metadata-probe-timeout',2)):
                    receipt={}
                    with mock.patch.object(M,'probe_json',side_effect=effects) as probe:
                        with self.assertRaises(ValueError): M.trusted_executable(receipt)
                        self.assertEqual(probe.call_count,count)
                    self.assertEqual(receipt['verifier_preflight_status'],status)
                    self.assertNotIn('verifier_authenticode_status',receipt)
                receipt={}
                with mock.patch.object(M,'probe_json',side_effect=[ready,good,subprocess.TimeoutExpired('auth',120)]) as probe:
                    with self.assertRaises(ValueError): M.trusted_executable(receipt)
                    self.assertEqual([c.args[-1] for c in probe.call_args_list],[10,20,120])
                self.assertEqual(receipt['verifier_preflight_status'],'authenticode-probe-timeout')
                self.assertNotIn('nuget_authenticode_microsoft_valid',receipt)
                for change in ({'Status':'NotTrusted'},{'MicrosoftSigner':False},{'Fingerprint':''}):
                    receipt={}
                    with mock.patch.object(M,'probe_json',side_effect=[ready,good,{**auth,**change}]):
                        with self.assertRaises(ValueError): M.trusted_executable(receipt)
                    self.assertEqual(receipt['verifier_preflight_status'],'authenticode-not-admitted')
                receipt={}
                with mock.patch.object(M,'probe_json',side_effect=[ready,good,auth]):
                    self.assertEqual(M.trusted_executable(receipt)[1],'8.0.1.101')
                self.assertEqual(receipt['verifier_preflight_status'],'trusted-preinstalled-verifier-verified')
                self.assertEqual(receipt['verifier_authenticode_certificate_sha256'],'c'*64)

    def test_fixed_preinstalled_powershell7_and_closed_input(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);ps=root/'PowerShell'/'7'/'pwsh.exe';modules=ps.parent/'Modules'
            with mock.patch.dict(M.os.environ,{'ProgramFiles':str(root)},clear=True):
                with self.assertRaisesRegex(ValueError,'preinstalled-powershell7-missing'):
                    M.hosted_powershell()
                modules.mkdir(parents=True);ps.write_bytes(b'synthetic shell')
                self.assertEqual(M.hosted_powershell(),(ps,modules))
                with mock.patch.object(M.subprocess,'run',return_value=mock.Mock(stdout=b'{"Ready":true}')) as run:
                    self.assertEqual(M.probe_json(ps,'bounded command',{},10),{'Ready':True})
                    self.assertEqual(run.call_args.args[0],[str(ps),'-NoLogo','-NoProfile','-NonInteractive','-Command','bounded command'])
                    self.assertEqual(run.call_args.kwargs['stdin'],subprocess.DEVNULL)
                    self.assertEqual(run.call_args.kwargs['timeout'],10)
                with mock.patch.object(M.subprocess,'run',return_value=mock.Mock(stdout=b'x'*8193)):
                    with self.assertRaises(ValueError): M.probe_json(ps,'bounded command',{},10)

    def test_host_scope_and_no_tool_install_or_package_extraction(self):
        with mock.patch.dict(M.os.environ,{},clear=True):
            with self.assertRaises(ValueError): M.proof('a'*40,Path('receipt.json'))
        script=Path(M.__file__).read_text()
        self.assertIn('Get-AuthenticodeSignature',script)
        self.assertIn("env['NUGET_CERT_REVOCATION_MODE'] = 'online'",script)
        with mock.patch.dict(M.os.environ,{'SystemRoot':'C:/Windows','GITHUB_TOKEN':'test-secret','NUGET_PLUGIN_PATHS':'test-plugin','HTTPS_PROXY':'test-proxy','NUGET_CERT_REVOCATION_MODE':'offline'},clear=True):
            self.assertEqual(M.verifier_environment(),{'SystemRoot':'C:/Windows','NUGET_CERT_REVOCATION_MODE':'online'})
        self.assertIn("'-CertificateFingerprint',AUTHOR.upper()",script)
        self.assertIn('signatureValidationMode',script)
        self.assertIn("'product_route_enabled':False",script)
        self.assertNotIn('zipfile',script)
        self.assertNotIn('AllowUntrustedRoot',script)
        self.assertNotIn('install -',script)

if __name__=='__main__':
    unittest.main()
