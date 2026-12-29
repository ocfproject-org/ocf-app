#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held disposable F-Droid-shaped equality proof; never developer admission."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import tempfile

import verify_guided_candidate as gate

# This is intentionally a separate, synthetic-only reviewed tool identity.
# The real developer comparison policy's apksigcopier_tool remains null.
TOOL_SHA256='5598b876d481726c67bb98f820e27a9ce3288ecc05229c74d66c7e62a6d3dd1a'
TOOL_VERSION='1.1.1'
SCOPE='fdroid-held-disposable-synthetic-equivalence'


def require(ok,message):
    if not ok:raise ValueError(message)


def private_local(path,runner,*,directory=False):
    path=Path(path)
    require(not path.is_symlink(),'Redirected synthetic input')
    actual=path.resolve(strict=True)
    require(actual!=runner and actual.is_relative_to(runner) and path.absolute()==actual,'Expected canonical disposable runner-local synthetic input')
    require(actual.is_dir() if directory else actual.is_file(),'Unexpected synthetic input type')
    return actual


def run(args,env,timeout=180):
    # Only fixed, bounded diagnostics; never print ephemeral password argv or
    # subprocess output (including a hostile or unexpected tool error).
    try:
        result=subprocess.run([str(a) for a in args],env=env,capture_output=True,timeout=timeout)
    except subprocess.TimeoutExpired:
        raise ValueError('Synthetic qualification tool exceeded fixed deadline') from None
    require(result.returncode==0,'Synthetic qualification tool rejected the requested proof')
    require(len(result.stdout)<=2<<20,'Oversized synthetic tool observation')
    return result.stdout


def builder_input(directory,source,version,code,frozen,frozen_sha,sdk):
    name=f'ocf_{version}_fdroid_android_armv7-arm64-x64_unsigned.apk'
    apk=directory/name
    renderer=gate.locale.read_regular(directory,'renderer/SHA256SUMS.txt',64<<10)
    unsigned=gate.inspect(apk,source,version,code,renderer,frozen,frozen_sha,sdk)
    expected=gate.expected_receipt(gate.ROOT,source,version,code,renderer,frozen,frozen_sha)
    source_receipt=gate.locale.read_regular(directory,'qualification-source-receipt.json',64<<10)
    candidate_receipt=gate.locale.read_regular(directory,'unsigned-candidate-receipt.json',64<<10)
    require(gate.decode(source_receipt)==expected and gate.decode(candidate_receipt)==unsigned,
            'Builder receipts differ from independent actual artifact re-inspection')
    require(unsigned['static_verified'] is True and unsigned['developer_signature_verified'] is False
            and unsigned['publication_authorized'] is False and unsigned['admitted'] is False,
            'Builder did not supply held unsigned static evidence')
    checksums=gate.locale.read_regular(directory,'SHA256SUMS.txt',4096)
    require(checksums==f"{unsigned['apk_sha256']}  {name}\n".encode(),'Builder output checksum differs')
    return {'apk':apk,'renderer':renderer,'inspection':unsigned,
            'source_receipt_sha256':gate.sha(source_receipt),'candidate_receipt_sha256':gate.sha(candidate_receipt)}


def synthetic_signed_compare(first,second,source,version,code,frozen,frozen_sha,sdk,tool,runner,policy,receipt):
    # Full unsigned inspection and byte equality are prerequisites; no key is
    # created until both exact source/locale/assets/native verification passes.
    receipt['failure_stage']='unsigned-byte-equality'
    require(first['renderer']==second['renderer'],'Independent renderer manifests differ')
    one=first['inspection']['apk_sha256'];two=second['inspection']['apk_sha256']
    require(one==two and not os.path.samefile(first['apk'],second['apk']),'Separate actual unsigned APK bytes must be identical')
    receipt['unsigned_apk_bytes_equal']=True
    receipt['failure_stage']='reviewed-synthetic-tool'
    signer,env=gate.signer_environment(sdk)
    require(gate.digest_file(tool)==TOOL_SHA256 and os.access(tool,os.X_OK),'Synthetic comparator executable differs from reviewed bytes')
    version_text=run([tool,'--version'],env).decode().strip()
    require(re.fullmatch(r'(?:apksigcopier(?:, version)?\s+)?'+re.escape(TOOL_VERSION),version_text),'Unexpected synthetic comparator version')
    keytool=Path('/usr/bin/keytool')
    require(keytool.is_file() and os.access(keytool,os.X_OK),'Expected fixed disposable system keytool')
    zipalign=signer.with_name('zipalign')
    with tempfile.TemporaryDirectory(prefix='fdroid-synthetic-compare-',dir=runner) as directory:
        scratch=Path(directory);key=scratch/'qa.p12';signed=scratch/'qa-reference.apk'
        receipt['failure_stage']='disposable-synthetic-signer'
        password=secrets.token_hex(16)
        run([keytool,'-genkeypair','-storetype','PKCS12','-keystore',key,'-storepass',password,'-keypass',password,
             '-alias','qa','-keyalg','RSA','-keysize','2048','-validity','2','-dname','CN=OCF Disposable F-Droid Equivalence QA'],env)
        cert_der=run([keytool,'-exportcert','-keystore',key,'-storepass',password,'-alias','qa'],env)
        require(0<len(cert_der)<=64<<10,'Unexpected disposable certificate bytes')
        cert=hashlib.sha256(cert_der).hexdigest()
        require(cert!=policy['draft_developer_signer_sha256'],'Synthetic signer may not be developer signing identity')
        # Prior independently verified SDK36 synthetic fixture demonstrated why
        # alignment preservation is required; this never edits Play/Preview.
        run([signer,'sign','--ks',key,'--ks-key-alias','qa','--ks-pass','pass:'+password,'--key-pass','pass:'+password,
             '--v1-signing-enabled','false','--v2-signing-enabled','true','--v3-signing-enabled','true','--v4-signing-enabled','false',
             '--alignment-preserved','--out',signed,first['apk']],env)
        key.unlink()
        receipt['failure_stage']='synthetic-reference-verification'
        signed_sha=gate.digest_file(signed)
        verified=run([signer,'verify','--verbose','--print-certs',signed],env).decode()
        certs=re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([a-f0-9]+)$',verified,re.M)
        require(certs==[cert] and all(re.search(r'^Verified using v'+n+r' scheme .+: true$',verified,re.M)
                    for n in ('2','3')),'Synthetic reference must retain exact single signer and v2/v3 signatures')
        run([zipalign,'-c','-P','16','4',signed],env)
        gate.verify_payload(gate.ROOT,signed,source,version,code,first['renderer'],frozen,frozen_sha,signed=True)
        require(gate.signer_environment(sdk)==(signer,env) and gate.digest_file(tool)==TOOL_SHA256,
                'Synthetic comparator or SDK tool binding changed')
        # Compare against the other independently supplied unsigned artifact,
        # not the unsigned input that was used for the synthetic signature.
        receipt['failure_stage']='synthetic-signature-comparison'
        run([tool,'compare',signed,'--unsigned',second['apk']],env)
        require(gate.digest_file(first['apk'])==one and gate.digest_file(second['apk'])==two
                and gate.digest_file(signed)==signed_sha,'Synthetic comparison input changed')
        receipt.update({'synthetic_reference_sha256':signed_sha,'synthetic_signer_sha256':cert,
                        'synthetic_v2_v3_signature_verified':True,'synthetic_16k_zip_verified':True,
                        'synthetic_signature_equivalence_verified':True})
    # TemporaryDirectory removes both the signed reference and even a failed
    # key-generation/signing output. Only the receipt may survive this stage.


def held_host_environment(env):
    require(all(env.get(k)==v for k,v in {
        'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted',
        'GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_RUN_ATTEMPT':'1'
    }.items()),'Held synthetic qualifier requires the exact first-attempt disposable GitHub-hosted repository')
    require(not (env.get('GITHUB_EVENT_NAME')=='push' and env.get('GITHUB_REF')=='refs/heads/main'),
            'Protected production push cannot run synthetic qualification')
    require(not any(k in env for k in ('OCF_ANDROID_SIGNING_DIR','OCF_ANDROID_DIRECT_GITHUB_INSTALL',
        'OCF_RELEASE_SOURCE','OCF_MAIN_GUIDED_RELEASE_CANDIDATE','OCF_GUIDED_RELEASE_POLICY_SHA256','GH_TOKEN','GITHUB_TOKEN')),
        'Production or provider environment cannot run synthetic qualification')


def qualify(a):
    held_host_environment(os.environ)
    runner=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    require(re.fullmatch(r'0\.1\.0-alpha\.[1-9][0-9]{0,8}',a.version) and 0<a.build<=999999999,
            'Expected the existing held single-ordinal F-Droid version shape')
    gate.clean_source(a.source)
    _,policy=gate.policy(gate.ROOT)
    require(policy['apksigcopier_tool'] is None,'Synthetic qualifier cannot replace the real developer tool policy')
    first=private_local(a.builder_a,runner,directory=True);second=private_local(a.builder_b,runner,directory=True)
    require(first!=second and not first.is_relative_to(second) and not second.is_relative_to(first),
            'Two distinct disposable builder-output directories required')
    frozen_path=private_local(a.frozen_notes,runner);tool=private_local(a.reviewed_tool,runner)
    receipt_path=a.receipt
    receipt_parent=receipt_path.parent.resolve(strict=True)
    require(receipt_parent.is_relative_to(runner) and receipt_path.parent.absolute()==receipt_parent
            and not receipt_parent.is_relative_to(first) and not receipt_parent.is_relative_to(second)
            and not receipt_path.exists() and not receipt_path.is_symlink()
            and receipt_path.name=='fdroid-synthetic-equivalence-receipt.json','Expected new bounded synthetic receipt destination')
    frozen=gate.locale.read_regular(frozen_path.parent,frozen_path.name,gate.notes.LIMIT)
    require(gate.sha(frozen)==a.frozen_notes_sha256,'Frozen source notes differ')
    receipt={'schema':1,'scope':SCOPE,'source':a.source,'version_name':a.version,'version_code':a.build,
             'status':'held-not-verified','failure_stage':'builder-a-static','admitted':False,'publication_authorized':False,'developer_signature_verified':False,
             'independent_build_verified':False,'installed_runtime_verified':False,'frozen_notes_sha256':a.frozen_notes_sha256,
             'production_recipe_verified':False,'metadata_submission_verified':False,'unsigned_apk_bytes_equal':False,
             'synthetic_signature_equivalence_verified':False,'synthetic_v2_v3_signature_verified':False,
             'synthetic_16k_zip_verified':False,'synthetic_tool_sha256':TOOL_SHA256}
    try:
        left=builder_input(first,a.source,a.version,a.build,frozen,a.frozen_notes_sha256,a.android_sdk)
        receipt['failure_stage']='builder-b-static'
        right=builder_input(second,a.source,a.version,a.build,frozen,a.frozen_notes_sha256,a.android_sdk)
        receipt['builder_observations']=[{k:v for k,v in b.items() if k.endswith('_sha256')}|{
            'apk_sha256':b['inspection']['apk_sha256'],'renderer_manifest_sha256':gate.sha(b['renderer'])} for b in (left,right)]
        synthetic_signed_compare(left,right,a.source,a.version,a.build,frozen,a.frozen_notes_sha256,a.android_sdk,tool,runner,policy,receipt)
        receipt['status']='synthetic-equality-only';receipt['failure_stage']=None
    finally:
        # Even mismatch/failure receives a bounded held result, never a success
        # admission; do not retain arbitrary errors or absolute runner paths.
        fd=os.open(receipt_path,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
        with os.fdopen(fd,'w',encoding='utf-8') as f:json.dump(receipt,f,indent=2,sort_keys=True);f.write('\n')
    return receipt


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--held-synthetic-compare',required=True,action='store_true')
    p.add_argument('--source',required=True);p.add_argument('--version',required=True);p.add_argument('--build',required=True,type=int)
    for x in ('builder-a','builder-b','frozen-notes','reviewed-tool','android-sdk','receipt'):
        p.add_argument('--'+x,required=True,type=Path)
    p.add_argument('--frozen-notes-sha256',required=True)
    a=p.parse_args()
    try:qualify(a)
    except (ValueError,OSError,KeyError,subprocess.SubprocessError):p.error('Held synthetic comparison failed; no admission. See bounded observation if initialized.')
    print('Held synthetic equality observation only; developer signature, independent builder provenance and F-Droid admission unproved.')


if __name__=='__main__':main()
