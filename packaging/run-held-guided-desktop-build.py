#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Consume the ordinary staged source on an authorized held hosted package job."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parents[1]
M=runpy.run_path(str(ROOT/'packaging/guided-desktop-production.py'))
R=runpy.run_path(str(ROOT/'packaging/prepare-held-guided-desktop-review.py'))

def run(args,env):
    subprocess.run([str(x) for x in args],cwd=ROOT,env=env,check=True)

def build(channel,out,sdk_receipt):
    source=os.environ['OCF_DESKTOP_LOCALE_REVISION'];version=os.environ['OCF_DESKTOP_LOCALE_VERSION'];build=os.environ['OCF_DESKTOP_LOCALE_BUILD']
    platform=M['CHANNELS'][channel][0]
    expected={'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted','GITHUB_REPOSITORY':'ocfproject-org/ocf-app',
              'GITHUB_EVENT_NAME':'pull_request','GITHUB_RUN_ATTEMPT':'1',
              'GITHUB_JOB':platform+'-package','REVIEWED_SOURCE':source}
    ordinary=runpy.run_path(str(ROOT/'packaging/guided-desktop-ordinary-review.py'))['protected_build_scope'](ROOT,source,platform,os.environ)
    M['require'](ordinary or all(os.environ.get(k)==v for k,v in expected.items()),'held hosted or exact reviewed ordinary candidate scope required')
    M['require'](not (ROOT/'.git').exists() and not os.environ.get('OCF_DESKTOP_GUIDED_HOST_PROOF')
                 and not os.environ.get('OCF_DESKTOP_GUIDED_ADMISSION_RECORD') and not os.environ.get('OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE'),
                 'candidate cannot use proof or distribution authorization')
    temp=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    M['require'](not out.exists() and out.parent.resolve(strict=True)==temp and out.name=='ocf-held-guided-package-'+platform,
                 'candidate output must be fresh and runner-local')
    out.mkdir()
    review_path=out/'build-review.json'
    review,dep=R['prepare'](ROOT,channel,source,version,build,sdk_receipt)
    review_path.write_bytes(M['canonical'](review))
    (out/'dependency-receipt').write_bytes(dep)
    env={**os.environ,'OCF_DESKTOP_GUIDED_BUILD_REVIEW':str(review_path),'PYTHONDONTWRITEBYTECODE':'1'}
    # Workflow-level proof mark is explicitly empty for this held candidate.
    # Pass no proof marker at all to the production-mode CMake scope.
    env.pop('OCF_DESKTOP_GUIDED_HOST_PROOF',None)
    artifacts={}
    if platform=='linux':
        package=out/f'ocf-held-guided_{version}_linux_amd64.deb'
        env['OCF_OFFICIAL_GITHUB_LINUX_DEB']='1'
        M['require'](env.get('OCF_LINUX_VISUALIZER_PREFIX') and env.get('OCF_LINUX_EXPERIMENTAL_VISUAL_SOURCES')=='1',
                     'ordinary pinned measured renderer required')
        run(['bash','packaging/build-linux-preview.sh',package,'--staged-locale-source','--guided-held-candidate'],env)
        for field,wanted in [('Package','ocf-preview'),('Architecture','amd64'),('Version',version.replace('-','~')+'-1')]:
            M['require'](subprocess.check_output(['dpkg-deb','--field',str(package),field],text=True).strip()==wanted,'wrong held DEB identity')
        # The real builder validates package layout and native linkage; inspect
        # the assembled archive, not the intermediate Flutter build alone.
        extract=out/'extracted';run(['dpkg-deb','-x',package,extract],env)
        M['verify_candidate_bundle'](extract/'usr/lib/ocf-preview',review)
        artifacts['deb']=package
    else:
        package=out/f'ocf-held-guided_{version}_windows-x64.zip'
        setup=out/f'ocf-held-guided_{version}_windows-x64-setup.exe'
        run(['pwsh','-NoProfile','-NonInteractive','-File','packaging/build-windows-preview.ps1',
             '-OutputDirectory',out,'-PlannedVersion',version+'+'+build,'-SmokeLaunch','-SmokeNativeAudio',
             '-StagedLocaleSource','-GuidedHeldCandidate'],env)
        run(['pwsh','-NoProfile','-NonInteractive','-File','packaging/build-windows-setup.ps1',
             '-Zip',package,'-ZipSha256',M['hash_file'](package),'-PlannedVersion',version+'+'+build,
             '-OutputDirectory',out,'-GuidedHeldCandidate'],env)
        artifacts={'zip':package,'setup':setup}
    record={'schema':1,'kind':'held-guided-package-build-only','source':source,'platform':platform,'version':version,'build':build,
            'build_review_sha256':M['hash_file'](review_path),'artifacts':{role:{'sha256':M['hash_file'](path),'bytes':path.stat().st_size} for role,path in artifacts.items()},
            'packageBuilt':True,'actualInstalledGuidedRuntimeVerified':False,'productionAdmission':False,'distributionAuthorized':False}
    (out/'package-build-result.json').write_bytes(M['canonical'](record))
    print('Held ordinary package bytes built; installed runtime evidence remains independent.')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--channel',required=True,choices=M['CHANNELS']);p.add_argument('--output',required=True,type=Path)
    p.add_argument('--sdk-receipt',type=Path)
    a=p.parse_args()
    try:build(a.channel,a.output,a.sdk_receipt)
    except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError) as e:p.error(str(e))
if __name__=='__main__':main()
