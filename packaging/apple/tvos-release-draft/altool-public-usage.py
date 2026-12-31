#!/usr/bin/env python3
"""Credential-free public CLI usage capture; informational, never upload proof."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

PIN='/Applications/Xcode_26.5.app/Contents/Developer'
LIMIT=128*1024
P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('old_diagnostic',P/'altool-diagnostic.py')
diag=importlib.util.module_from_spec(spec);spec.loader.exec_module(diag)

def clean_env(home,developer=PIN):
    # No inherited Apple, GitHub, signing, provider, keychain-password or
    # project variables. No file to validate/upload and no authentication.
    return {'PATH':'/usr/bin:/bin:/usr/sbin:/sbin','HOME':str(home),'TMPDIR':str(home),
            'DEVELOPER_DIR':developer,'LANG':'C','LC_ALL':'C','TERM':'dumb','MANPAGER':'cat','PAGER':'cat'}

def probes(developer=PIN):
    return [
        ('xcode-version',['/usr/bin/xcodebuild','-version']),
        ('altool-path',['/usr/bin/xcrun','--find','altool']),
        ('general-help',['/usr/bin/xcrun','altool','--help']),
        ('validate-help',['/usr/bin/xcrun','altool','--validate-app','--help']),
        ('upload-help',['/usr/bin/xcrun','altool','--upload-app','--help']),
        ('installed-man',['/usr/bin/man','-P','cat','altool']),
        ('xcode-man',['/usr/bin/man','-P','cat','-M',developer+'/usr/share/man','altool']),
    ]

def scrub_public(raw,home):
    # These are public usage texts from an isolated, credential-free HOME.
    # Strip terminal escapes and private temporary path only; retain complete
    # option syntax, flags, defaults, examples and natural language.
    text=raw.decode('utf-8','replace')
    text=re.sub(r'\x1b\[[0-?]*[ -/]*[@-~]','',text)
    text=re.sub(r'.\x08','',text)
    return text.replace(str(home),'<isolated-home>')

def capture(run=subprocess.run,developer=PIN):
    records={};raw_help=[];raw_man=[]
    with tempfile.TemporaryDirectory(prefix='ocf-altool-public-') as scratch:
        env=clean_env(scratch,developer)
        for label,cmd in probes(developer):
            try:
                result=run(cmd,env=env,cwd=scratch,stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT,timeout=20,check=False)
                raw=result.stdout or b'';rc=result.returncode;timed_out=False
            except subprocess.TimeoutExpired as exc:
                raw=exc.stdout or b'';rc=None;timed_out=True
            except OSError:
                raw=b'';rc=None;timed_out=False
            digest=hashlib.sha256(raw).hexdigest()
            truncated=len(raw)>LIMIT
            bounded=raw[:LIMIT]
            row={'exit_code':rc,'timed_out':timed_out,'bytes':len(raw),'sha256':digest,'truncated':truncated}
            records[label]=row
            print('TVOS_PUBLIC_ALTOOL_USAGE_BEGIN '+json.dumps({'probe':label,**row},sort_keys=True,separators=(',',':')),flush=True)
            print(scrub_public(bounded,scratch),flush=True)
            print('TVOS_PUBLIC_ALTOOL_USAGE_END '+label,flush=True)
            if not truncated and not timed_out:
                if label in ('general-help','validate-help','upload-help'):raw_help.append(raw)
                if label in ('installed-man','xcode-man'):raw_man.append(raw)
    # Best-effort prior parser provides an advisory, never a private proof
    # gate and never authority to choose a provider mutation.
    platform,evidence,xml=None,[],False
    try:platform,evidence,xml=diag.platform_argv(b'\n'.join(raw_help),b'\n'.join(raw_man))
    except (ValueError,TypeError):pass
    witness={'help_exit':records['general-help']['exit_code'],'platform':platform,'evidence':evidence,'xml_advertised':xml}
    print('TVOS_ALTOOL_HELP_WITNESS '+json.dumps(witness,sort_keys=True,separators=(',',':')),flush=True)
    print('TVOS_PUBLIC_ALTOOL_USAGE_CAPTURE_COMPLETE informational_private_proof_no_provider_operation',flush=True)
    return records,witness

if __name__=='__main__':
    capture()
