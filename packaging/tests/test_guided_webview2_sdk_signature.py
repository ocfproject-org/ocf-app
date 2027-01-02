# SPDX-License-Identifier: Apache-2.0
import base64
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import subprocess
import unittest
import xml.etree.ElementTree as ET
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

    def test_exact_closed_required_trusted_signers_config(self):
        root=ET.fromstring(M.CONFIG)
        self.assertEqual(root.tag,'configuration')
        self.assertEqual([x.tag for x in root],['packageSources','config','trustedSigners'])
        sources,config,signers=list(root)
        self.assertEqual([(x.tag,x.attrib) for x in sources],[('clear',{})])
        self.assertEqual([(x.tag,x.attrib) for x in config],
                         [('add',{'key':'signatureValidationMode','value':'require'})])
        self.assertEqual([(x.tag,x.attrib) for x in signers],[
            ('clear',{}),('author',{'name':'microsoft'}),
            ('repository',{'name':'nuget.org','serviceIndex':'https://api.nuget.org/v3/index.json'})])
        self.assertEqual([(x.tag,x.attrib) for x in signers[1]],[
            ('certificate',{'fingerprint':'566A31882BE208BE4422F7CFD66ED09F5D4524A5994F50CCC8B05EC0528C1353',
                            'hashAlgorithm':'SHA256','allowUntrustedRoot':'false'})])
        self.assertEqual([(x.tag,x.attrib) for x in signers[2]],[
            ('certificate',{'fingerprint':'1F4B311D9ACC115C8DC8018B5A49E00FCE6DA8E2855F9F014CA6F34570BC482D',
                            'hashAlgorithm':'SHA256','allowUntrustedRoot':'false'})])
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'NuGet.Config'
            raw=M.CONFIG.encode('utf-8')
            path.write_bytes(raw)
            self.assertEqual(M.verify_config(path),hashlib.sha256(raw).hexdigest())
            for bad in (
                raw.replace(b'<clear />',b'',1),
                raw.replace(b'    <clear />',b''),
                raw.replace(M.AUTHOR.upper().encode(),b'C'*64),
                raw.replace(M.REPOSITORY.upper().encode(),b'C'*64),
                raw+b' ',
                raw.replace(b'allowUntrustedRoot="false"',b'allowUntrustedRoot="true"',1),
                raw.replace(b'value="require"',b'value="accept"'),
                raw.replace(b'https://api.nuget.org/v3/index.json',b'https://example.invalid/v3/index.json'),
                raw.split(b'  <trustedSigners>')[0]+b'</configuration>',
                raw.replace(b'</author>',b'<certificate fingerprint="'+b'C'*64+b'" hashAlgorithm="SHA256" allowUntrustedRoot="false"/></author>')):
                path.write_bytes(bad)
                with self.assertRaises(ValueError): M.verify_config(path)
            path.unlink()
            with self.assertRaises(ValueError): M.verify_config(path)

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
            log()+b'\nNU3034 trusted signer missing',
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

    def test_held_native_destination_requires_exact_separate_scope(self):
        source='a'*40
        with tempfile.TemporaryDirectory() as d:
            root=Path(d).resolve()
            target=root/M.FILENAME
            env={'GITHUB_RUN_ATTEMPT':'1','OCF_DESKTOP_GUIDED_HOST_PROOF':'1',
                 'REVIEWED_SOURCE':source,'REVIEWED_SDK_HASH':M.SHA256}
            with mock.patch.dict(M.os.environ,env,clear=True):
                self.assertIsNone(M.held_archive_destination(root,None,source))
                self.assertEqual(M.held_archive_destination(root,target,source),target)
                for bad in ({'GITHUB_RUN_ATTEMPT':'2'},{'OCF_DESKTOP_GUIDED_HOST_PROOF':'0'},
                            {'REVIEWED_SOURCE':'b'*40},{'REVIEWED_SDK_HASH':'c'*64},
                            {'OCF_DESKTOP_GUIDED_PRODUCTION':'1'},
                            {'OCF_DESKTOP_GUIDED_HOST_PRODUCTION':'1'}):
                    with mock.patch.dict(M.os.environ,bad):
                        with self.assertRaises(ValueError): M.held_archive_destination(root,target,source)
                with self.assertRaises(ValueError): M.held_archive_destination(root,root/'other.nupkg',source)
                target.write_bytes(b'preexisting')
                with self.assertRaises(ValueError): M.held_archive_destination(root,target,source)
                self.assertEqual(target.read_bytes(),b'preexisting')

    def test_held_package_destination_requires_exact_private_test_event(self):
        source='a'*40
        with tempfile.TemporaryDirectory() as d:
            root=Path(d).resolve(); target=root/M.FILENAME; event=root/'event.json'
            payload={'action':'edited','number':601,'repository':{'full_name':'ocfproject-org/ocf-app'},
                     'changes':{'body':{'from':'prior'}},'pull_request':{'number':601,'draft':True,
                     'state':'open','body':f'<!-- ocf-guided-native-proof: windows-package:{source} -->',
                     'head':{'repo':{'full_name':'ocfproject-org/ocf-app'},'ref':'supervisor/guided-desktop-ordinary-20261230','sha':source},
                     'base':{'repo':{'full_name':'ocfproject-org/ocf-app'},'ref':'main'}}}
            event.write_text(json.dumps(payload))
            env={'GITHUB_RUN_ATTEMPT':'1','OCF_HELD_GUIDED_PACKAGE_SDK_INPUT':'1',
                 'GITHUB_JOB':'windows-package','GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app',
                 'GITHUB_EVENT_NAME':'pull_request','RUNNER_ENVIRONMENT':'github-hosted','RUNNER_OS':'Windows',
                 'GITHUB_EVENT_PATH':str(event),'REVIEWED_SOURCE':source,'REVIEWED_SDK_HASH':M.SHA256}
            with mock.patch.dict(M.os.environ,env,clear=True):
                self.assertEqual(M.held_archive_destination(root,target,source),target)
                for bad in ({'GITHUB_JOB':'windows-app'},{'GITHUB_EVENT_NAME':'push'},
                            {'RUNNER_ENVIRONMENT':'self-hosted'},{'GITHUB_RUN_ATTEMPT':'2'},
                            {'OCF_HELD_GUIDED_PACKAGE_SDK_INPUT':''},{'OCF_DESKTOP_GUIDED_HOST_PROOF':'1'},
                            {'OCF_DESKTOP_GUIDED_HOST_PRODUCTION':'1'},{'OCF_DESKTOP_GUIDED_PRODUCTION':'1'},
                            {'REVIEWED_SOURCE':'b'*40},{'REVIEWED_SDK_HASH':'c'*64}):
                    with mock.patch.dict(M.os.environ,bad):
                        with self.assertRaises(ValueError): M.held_archive_destination(root,target,source)
                payload['pull_request']['draft']=False; event.write_text(json.dumps(payload))
                with self.assertRaises(ValueError): M.held_archive_destination(root,target,source)

    def test_retained_archive_rechecks_both_hashes_and_never_replaces(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);source=root/'input';target=root/'output'
            raw=b'synthetic package bytes';source.write_bytes(raw)
            with mock.patch.multiple(M,SIZE=len(raw),SHA256=hashlib.sha256(raw).hexdigest(),
                 SHA512=base64.b64encode(hashlib.sha512(raw).digest()).decode()):
                M.retain_verified_archive(source,target)
                self.assertEqual(target.read_bytes(),raw)
                with self.assertRaises(OSError): M.retain_verified_archive(source,target)
                self.assertEqual(target.read_bytes(),raw)
                target.unlink();source.write_bytes(b'x'+raw[1:])
                with self.assertRaises(ValueError): M.retain_verified_archive(source,target)
                self.assertFalse(target.exists())
                source.write_bytes(raw)
                real=M.verify_archive
                with mock.patch.object(M,'verify_archive',side_effect=[None,ValueError('changed copy')]):
                    with self.assertRaises(ValueError): M.retain_verified_archive(source,target)
                self.assertFalse(target.exists())
                real(source)
        # Archive retention follows actual signer and timestamp validation,
        # never the preflight signer/byte checks alone.
        script=Path(M.__file__).read_text()
        self.assertLess(script.index("=verify_output(raw,result.returncode)"),
                        script.index("retain_verified_archive(p,destination)"))
        self.assertLess(script.index("retain_verified_archive(p,destination)"),
                        script.index("receipt['passed']=True"))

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
        self.assertNotIn('allowUntrustedRoot="true"',script)
        self.assertIn("'nuget_fixed_signer_config_verified'",script)
        self.assertNotIn('install -',script)

if __name__=='__main__':
    unittest.main()
