#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Construct a build-only review from exact reviewed inputs; never admit delivery."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
EVIDENCE_DIR = 'packaging/evidence/held-guided-desktop'
PINS = {
    'linux': ('linux-native-52968587879.json','83eac752c797550dac2d895b7b8e57cc56896d8ab8bcad467d4372e39df12682','ab3f82efc537b4f54e2fe35d2ce1f5d12ab98f81'),
    'windows': ('windows-native-52963743577.json','4db72cff1dc500c73b15af56f48001de1d2c8521d66b16cbdb4ef8be171f8b3d','c7a0099cc66129eca512a91ac23654f09e51f61c'),
    'sdk': ('webview2-sdk-signature-52988949385.json','e0d5b032fd35bf73a83c4f7fe9d3ddd51f63842a50634017d80635331704c8ed','ab3f82efc537b4f54e2fe35d2ce1f5d12ab98f81'),
}
REVIEWS = {'security_review','wake_lifecycle','license_notice_review'}
M=runpy.run_path(str(ROOT/'packaging/guided-desktop-production.py'))

def require(ok,why):
    if not ok: raise ValueError(why)

def sha(raw):return hashlib.sha256(raw).hexdigest()

def proof(root,platform):
    filename,digest,source=PINS[platform]
    raw=M['bounded'](root/EVIDENCE_DIR/filename,32768)
    require(sha(raw)==digest,'historical proof digest mismatch')
    obj=json.loads(raw.decode('utf-8-sig'))
    require(obj['source']==source and obj['passed'] is True,'historical proof identity mismatch')
    if platform=='linux':
        checker=runpy.run_path(str(root/'packaging/test/linux-guided-ordinary-ui.py'))
        require(checker['validate'](json.dumps(obj['observation']).encode(),source,obj['processExitCode'])==obj,'Linux native receipt invalid')
    elif platform=='windows':
        checker=runpy.run_path(str(root/'packaging/test/check-windows-guided-ordinary-ui.py'))
        require(checker['check'](obj,source,0),'Windows native receipt invalid')
    else:
        require(obj['nuget_authenticode_microsoft_valid'] is True and obj['archive_hashes_verified'] is True
                and obj['archive_sha256_expected']==M['WEBVIEW2_SHA256'] and obj['distribution_authorized'] is False,
                'SDK historical receipt invalid')
    return digest

def reviewed_inputs(root,platform,source=None):
    # This index is supplied only after actual independent source review.
    # Never generate a missing review/index or substitute a synthetic digest.
    index_path=root/EVIDENCE_DIR/'source-reviews.json'
    require(index_path.is_file(),'HELD: independent security, wake and license review index absent')
    index=json.loads(M['bounded'](index_path,32768),object_pairs_hook=M['unique'])
    require(set(index)=={'schema','platforms'} and index['schema']==1 and set(index['platforms'])=={'linux','windows'},
            'invalid source review index')
    pins=index['platforms'][platform]
    require(set(pins)==REVIEWS,'all independent source reviews are required')
    result={}
    for kind,expected in pins.items():
        require(isinstance(expected,str) and M['HEX64'].fullmatch(expected),'invalid review digest pin')
        raw=M['bounded'](root/EVIDENCE_DIR/f'{platform}-{kind}.json',32768)
        require(sha(raw)==expected,'source review bytes differ')
        r=json.loads(raw,object_pairs_hook=M['unique'])
        require(set(r)=={'schema','kind','platform','source','scope','reviewed_files','observations','limitations','distribution_authorized'} and
                type(r['schema']) is int and r['schema']==1 and r['kind']==kind and r['platform']==platform and
                isinstance(r['source'],str) and M['REV'].fullmatch(r['source']) and r['scope']=='independent-source-review' and
                r['distribution_authorized'] is False,'invalid source review binding')
        require(isinstance(r['reviewed_files'],dict) and 0<len(r['reviewed_files'])<=200 and
                isinstance(r['observations'],list) and r['observations'] and
                isinstance(r['limitations'],list) and r['limitations'] and
                all(isinstance(x,str) and 0<len(x)<=4096 for x in r['observations']+r['limitations']),
                'source review is incomplete')
        if source is not None:
            require(M['REV'].fullmatch(source) and subprocess.check_output(
                ['git','-C',str(root),'rev-parse','HEAD'],text=True).strip()==source,
                'checkout differs from exact held source')
            subprocess.run(['git','-C',str(root),'merge-base','--is-ancestor',r['source'],source],
                           check=True,timeout=15)
        for name,wanted in r['reviewed_files'].items():
            rel=M['safe_relative'](name)
            require(isinstance(wanted,str) and M['HEX64'].fullmatch(wanted) and M['hash_file'](root/rel)==wanted,
                    'reviewed source bytes changed: '+name)
        result[kind]=expected
    return result

def prepare(root,channel,source,version,build,sdk_receipt=None):
    platform=M['CHANNELS'][channel][0]
    reviews=reviewed_inputs(root,platform)
    runtime=M['base_files'](root)
    native=proof(root,platform)
    sdk=None
    if platform=='windows':
        proof(root,'sdk')
        require(sdk_receipt is not None,'fresh SDK signature receipt required')
        raw=M['bounded'](sdk_receipt,32768);doc=json.loads(raw.decode('utf-8-sig'))
        require(doc['source']==source and doc['passed'] is True and doc['archive_hashes_verified'] is True
                and doc['nuget_authenticode_microsoft_valid'] is True
                and doc['nuget_fixed_signer_config_verified'] is True
                and doc['archive_sha256_expected']==M['WEBVIEW2_SHA256']
                and doc['version']==M['WEBVIEW2_VERSION'] and doc['distribution_authorized'] is False,
                'fresh SDK signature evidence invalid')
        path=Path(os.environ['OCF_GUIDED_WEBVIEW2_NUPKG'])
        notices=runpy.run_path(str(root/'packaging/test/held-guided-windows-setup-evidence.py'))['sdk_notice_identities'](path)
        runtime.update({k:v[1] for k,v in notices.items()})
        dep=sha(raw);sdk={'package':'Microsoft.Web.WebView2','version':M['WEBVIEW2_VERSION'],
             'archive_sha256':M['WEBVIEW2_SHA256'],'signature_receipt_sha256':dep}
    else:
        raw=subprocess.check_output(['dpkg-query','-W','-f=${binary:Package}=${Version}\\n',
           'libwebkit2gtk-4.1-dev','libgtk-3-dev','libjavascriptcoregtk-4.1-dev'],timeout=15)
        require(0<len(raw)<2048 and len(raw.splitlines())==3,'Linux native dependencies missing')
        dep=sha(raw)
    record={'schema':1,'kind':'ocf-desktop-guided-build-review','distribution_authorized':False,
            'source':source,'channel':channel,'platform':platform,'version':version,'build':build,
            'locale_receipt_sha256':M['hash_file'](root/'assets/locale-package/receipt.json'),
            'frozen_changelog_sha256':M['hash_file'](root/'CHANGELOG.md'),
            'staged_source_manifest_sha256':M['digest'](M['source_manifest'](root)),
            'evidence':{**reviews,'native_source_proof':native,'native_dependencies':dep},'runtime_files':runtime,'sdk':sdk}
    M['validate_build_review'](record,channel,source,version,build)
    return record,raw

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--channel',required=True,choices=M['CHANNELS'])
    p.add_argument('--output',required=True,type=Path)
    p.add_argument('--sdk-receipt',type=Path)
    a=p.parse_args()
    try:
        record,dependency=prepare(ROOT,a.channel,os.environ['OCF_DESKTOP_LOCALE_REVISION'],
                       os.environ['OCF_DESKTOP_LOCALE_VERSION'],os.environ['OCF_DESKTOP_LOCALE_BUILD'],a.sdk_receipt)
        require(a.output.parent.is_dir() and not a.output.parent.is_symlink(),'unsafe review destination')
        # Both are held runner-local; the workflow may report only bounded hashes.
        with a.output.open('xb') as stream:stream.write(M['canonical'](record))
        with a.output.with_suffix('.dependency-receipt').open('xb') as stream:stream.write(dependency)
    except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError) as e:
        p.error(str(e))
if __name__=='__main__':main()
