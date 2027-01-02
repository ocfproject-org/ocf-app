#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare current candidate archive members after actual hosted runtime proof.
No upload or publication; protected workflow independently authenticates them.
"""
import argparse,json,os,runpy,shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
G=runpy.run_path(str(ROOT/'packaging/guided-desktop-ordinary-review.py'));M=G['M'];require=G['require']
def collect(platform,source,version,out):
    require(G['protected_build_scope'](ROOT,source,platform,os.environ),'ordinary guided exact hosted build scope required')
    held=Path(os.environ['RUNNER_TEMP'])/f'ocf-held-guided-package-{platform}'
    require(out.resolve().parent==Path(os.environ['RUNNER_TEMP']).resolve() and out.is_dir() and not out.is_symlink(),'ordinary output outside runner')
    suffix='linux_amd64.deb' if platform=='linux' else 'windows-x64.zip'
    package=held/f'ocf-held-guided_{version}_{suffix}'
    build=M['bounded'](held/'package-build-result.json',32768);review=M['bounded'](held/'build-review.json',32768)
    runtime=M['bounded'](held/'package-runtime-result.json',32768);dep=M['bounded'](held/'dependency-receipt',32768)
    G['exact_package_review'](package,build,review,json.loads(runtime),source=source,version=version,platform=platform)
    G['validate_source_inputs'](ROOT,json.loads(review),dep)
    members={'guided-build-review.json':review,'guided-package-build.json':build,'guided-runtime.json':runtime,'guided-dependency-receipt':dep}
    if platform=='linux':
        # Produced only after actual hosted package downgrade/re-upgrade script.
        rollback=M['bounded'](held/'rollback-result.json',2048)
        G['validate_linux_rollback'](json.loads(rollback),source,version,M['hash_file'](package));members['guided-rollback.json']=rollback
    else:
        setup=held/f'ocf-held-guided_{version}_windows-x64-setup.exe';want=json.loads(build)['artifacts']['setup']
        require({'sha256':M['hash_file'](setup),'bytes':setup.stat().st_size}==want,'exact guided Setup differs')
        with (out/f'ocf-guided-candidate_{version}_windows-x64-setup.exe').open('xb') as f:
            with setup.open('rb') as inp:shutil.copyfileobj(inp,f)
    name=f'ocf-preview_{version}_{suffix}'
    for n,raw in members.items():
        with (out/n).open('xb') as f:f.write(raw)
    with (out/name).open('xb') as f:
        with package.open('rb') as inp:shutil.copyfileobj(inp,f)
    require(M['hash_file'](out/name)==M['hash_file'](package),'candidate transport differs')
    with (out/'SHA256SUMS.txt').open('x',encoding='ascii',newline='\n') as f:f.write(f'{M["hash_file"](package)}  {name}\n')
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('platform',choices=['linux','windows']);p.add_argument('source');p.add_argument('version');p.add_argument('output',type=Path);a=p.parse_args();collect(a.platform,a.source,a.version,a.output)
