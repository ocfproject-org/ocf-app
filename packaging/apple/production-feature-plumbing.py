#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact published product feature plumbing; never creates approval, signs or uploads."""
import argparse
from hashlib import sha256
from importlib import import_module
import io
import json
import os
import plistlib
from pathlib import Path
import re
import stat
import subprocess
import tempfile
import zipfile
import sys

ROOT=Path(__file__).resolve().parents[2]
CAP='packaging/apple/production-feature-capabilities.json'
SELF='packaging/apple/production-feature-plumbing.py'
ROUTES={'ios-testflight':('ios','apple-ios-production','.github/workflows/apple-testflight.yml'),
        'macos-store':('macos','apple-macos-production','.github/workflows/apple-mac-app-store.yml')}
SDK='c9b4bb1648595a27a566f0854694332bca58dd78'
VCPKG='9e593bb18ea69cc5095e012465dcd675a822ed0d'
STAGE='native/audio_sources/staged-mega-sdk'
NOTICES='native/audio_sources/apple/GeneratedSDKNotices'
UNMARKED=['--dart-define=OCF_APPLE_AUDIO_SOURCES=false','--dart-define=OCF_MAIN_GUIDED_VISUALS=false']


def require(ok,msg):
    if not ok:raise ValueError(msg)

def unique(pairs):
    out={}
    for k,v in pairs:
        require(k not in out,'Duplicate feature member');out[k]=v
    return out

def canonical(value):return (json.dumps(value,sort_keys=True,separators=(',',':'),allow_nan=False)+'\n').encode()

def read_regular(root,path,limit=16*1024*1024):
    p=root/path
    require(p.is_file() and not p.is_symlink() and p.resolve().is_relative_to(root.resolve()) and 0<p.stat().st_size<=limit,'Unsafe feature input: '+str(path))
    return p.read_bytes()

def source_manifest(raw,route):
    if raw is None:return {'sources':False,'guided':False}
    value=json.loads(raw,object_pairs_hook=unique)
    require(type(value) is dict and set(value)=={'schema','routes'} and type(value['schema']) is int and value['schema']==1 and type(value['routes']) is dict and set(value['routes'])==set(ROUTES),'Malformed product capability manifest')
    for fields in value['routes'].values():
        require(type(fields) is dict and set(fields)=={'sources','guided'} and all(type(v) is bool for v in fields.values()),'Malformed product capability flags')
    return value['routes'][route]

def scoped_flags(archive,route,read_source):
    raw=read_source(CAP,optional=True)
    if raw is None:
        require(not (archive/CAP).exists() and not (archive/CAP).is_symlink(),'Untracked capability injected into historical archive')
    else:
        require(read_regular(archive,CAP,16384)==raw,'Archive capability flags differ from exact published product')
        require(read_source(SELF)==Path(__file__).read_bytes() and read_regular(archive,SELF)==read_source(SELF),'Feature helper differs from exact published product')
    return source_manifest(raw,route)

def file_digest(p):
    h=sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda:f.read(1024*1024),b''):h.update(chunk)
    return h.hexdigest()

def exact_tree(root,hashes):
    require(root.is_dir() and not root.is_symlink() and type(hashes) is dict and bool(hashes),'Missing SDK artifact tree')
    paths=list(root.rglob('*'))
    require(not any(p.is_symlink() for p in paths),'Unexpected SDK symlink')
    actual={str(p.relative_to(root)):p for p in paths if p.is_file()}
    require(set(actual)==set(hashes),'SDK trees differ from exact staged receipt')
    require(all(type(hashes[n]) is str and re.fullmatch('[a-f0-9]{64}',hashes[n]) and file_digest(p)==hashes[n] for n,p in actual.items()),'SDK published artifact digest mismatch')

def sdk_stage(archive,platform):
    receipt=json.loads(read_regular(archive,STAGE+'/receipt.json'),object_pairs_hook=unique)
    needed={'iphoneos:arm64'} if platform=='ios' else {'macosx:arm64','macosx:x86_64'}
    require(receipt['sdk_revision']==SDK and receipt['vcpkg_revision']==VCPKG and receipt['websocket_upload'] is False and receipt['public_static_icu'] is True and set(receipt['slices'])==needed,'Unqualified exact device/universal SDK stage')
    exact_tree(archive/STAGE/'OCFAppleSourceTransport.xcframework',receipt['xcframework_files'])
    exact_tree(archive/NOTICES,receipt['notice_files'])
    return sha256(read_regular(archive,STAGE+'/receipt.json')).hexdigest()

def verify_sources_package(archive,app,platform,build):
    require(app.is_dir() and not app.is_symlink(),'Missing actual signed app tree')
    if platform=='ios':info=app/'Info.plist';resources=app;executable_dir=app
    else:info=app/'Contents/Info.plist';resources=app/'Contents/Resources';executable_dir=app/'Contents/MacOS'
    metadata=plistlib.loads(info.read_bytes())
    require(metadata['CFBundleIdentifier']=='org.ocfproject.ocf' and metadata['CFBundleShortVersionString']=='1.0' and metadata['CFBundleVersion']==str(build),'Actual Store Sources app identity differs')
    name=metadata['CFBundleExecutable'];require(re.fullmatch(r'[A-Za-z0-9_.-]+',name) and name not in ('.','..'),'Unsafe actual app executable name')
    binary=executable_dir/name;require(binary.is_file() and not binary.is_symlink(),'No actual app executable')
    notice_root=archive/'native/audio_sources/apple/Notices'
    notice_receipt=json.loads(read_regular(notice_root,'receipt.json'),object_pairs_hook=unique)
    installed=resources/'Notices'
    require(installed.is_dir() and not installed.is_symlink(),'Missing actual signed SDK notices')
    for n,entry in notice_receipt['files'].items():
        require(re.fullmatch(r'[A-Za-z0-9_.-]+',n) and n not in ('.','..') and sha256(read_regular(installed,n)).hexdigest()==entry['sha256'],'Exact signed Sources notice bytes differ')
    staged=json.loads(read_regular(archive,STAGE+'/receipt.json'),object_pairs_hook=unique)
    exact_tree(resources/'GeneratedSDKNotices',staged['notice_files'])
    audit=import_module('verify-sources-package-privacy')
    require(audit.native_binding(binary),'Actual signed Sources executable does not link transport and SDK')
    manifest=plistlib.loads((resources/'PrivacyInfo.xcprivacy').read_bytes());covered=audit.covered(manifest)
    observed=audit.hints(subprocess.check_output(['nm','-u',str(binary)],text=True).splitlines())
    require(not (set(observed)-set(covered)),'Actual signed Sources reason review is incomplete')
    # This is a content/ABI check; a signed runtime/save or remote transfer is not inferred.


def context(route,env):
    admission=import_module('public-store-source-admission')
    control,source,build=admission.admission(env)
    require(env.get('OCF_APPLE_PUBLIC_STORE_VERSION')=='1.0' and env.get('OCF_APPLE_VERSION')=='1.0' and env.get('GITHUB_WORKFLOW_REF')=='ocfproject-org/ocf-app/'+ROUTES[route][2]+'@refs/heads/main','Only actual ordinary public Store route may stage these capabilities')
    def read_source(path,optional=False):
        entry=subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),'ls-tree',source,'--',path]).decode()
        if optional and not entry:return None
        require(re.fullmatch(r'100644 blob [a-f0-9]{40}\t'+re.escape(path)+r'\n',entry),'Exact product feature input absent or unsafe: '+path)
        return subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),'show',source+':'+path])
    return control, source, int(build), read_source

MAX_ARCHIVE=1024*1024
REPO_ID=1481042039

def gh_get(suffix):
    return subprocess.check_output(['gh','api','repos/ocfproject-org/ocf-app/'+suffix],timeout=30)

def extract_guided_evidence(raw,expected,folder):
    require(0<len(raw)<=MAX_ARCHIVE,'Guided evidence archive bounds')
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        rows=z.infolist()
        require(len(rows)==len(expected) and {row.filename for row in rows}==set(expected),'Guided evidence archive member mismatch')
        for row in rows:
            require(not row.is_dir() and not row.flag_bits&1 and stat.S_IFMT(row.external_attr>>16) in (0,stat.S_IFREG) and 0<row.file_size<=128*1024,'Unsafe guided evidence archive member')
            (folder/row.filename).write_bytes(z.read(row))

def verify_guided_evidence_archive(gate,d,route,runner_temp,*,get=gh_get):
    a=d['evidence_archive'];aid=a['artifact_id'];identity=json.loads(get('actions/artifacts/'+str(aid)),object_pairs_hook=unique)
    name='ocf-apple-guided-delivery-evidence-'+route+'-'+d['source']+'-'+str(d['build'])
    run=identity.get('workflow_run',{})
    require(identity.get('id')==aid and identity.get('name')==name and identity.get('expired') is False and type(identity.get('size_in_bytes')) is int and 0<identity['size_in_bytes']<=MAX_ARCHIVE and identity.get('digest')=='sha256:'+a['sha256'] and run.get('id')==a['run_id'] and run.get('head_sha')==a['head_sha'] and run.get('repository_id')==REPO_ID and run.get('head_repository_id')==REPO_ID,'Exact reviewed guided evidence artifact metadata differs')
    require(runner_temp.is_dir() and not runner_temp.is_symlink(),'Missing isolated runner feature evidence directory')
    cache=runner_temp/('ocf-apple-guided-evidence-'+a['sha256']+'.zip')
    if cache.exists() or cache.is_symlink():
        require(cache.is_file() and not cache.is_symlink(),'Unsafe exact evidence cache')
        raw=read_regular(runner_temp,cache.name,MAX_ARCHIVE)
    else:
        raw=get('actions/artifacts/'+str(aid)+'/zip')
        require(len(raw)==identity['size_in_bytes'] and sha256(raw).hexdigest()==a['sha256'],'Exact guided evidence artifact bytes differ')
        fd=os.open(cache,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600)
        with os.fdopen(fd,'wb') as f:f.write(raw)
    require(len(raw)==identity['size_in_bytes'] and sha256(raw).hexdigest()==a['sha256'],'Cached guided evidence artifact bytes differ')
    with tempfile.TemporaryDirectory(prefix='ocf-guided-evidence-',dir=runner_temp) as folder:
        extract_guided_evidence(raw,gate.FILES,Path(folder))
        return gate.validate_evidence(d,route,Path(folder))


def guided_inputs(route,control,source,build,env):
    gate=import_module('guided-delivery-admission')
    raw=gate.assets.regular(ROOT,gate.POLICY,128*1024)
    d=gate.read_policy(raw,route)  # default held; cannot stage anything if this fails
    require(d['source']==source and d['build']==build and d.get('native_marketing_version')=='1.0','Guided review is not for this exact Store product')
    e={**env,'OCF_APPROVED_WORKFLOW_SHA':control}
    require(gate.check_context(d,route,e)==control,'Guided exact control differs')
    gate.check_control(control,d,raw)
    temp=env.get('RUNNER_TEMP','');require(bool(temp),'Missing isolated runner evidence context')
    channel=verify_guided_evidence_archive(gate,d,route,Path(temp))
    require(channel==ROUTES[route][1],'Wrong exact guided production channel')
    return gate,d,channel

def selected_guided_inputs(archive,route,control,source,build,read_source,env):
    ordinary=import_module('ordinary-guided-store-candidate')
    prepared=ordinary.inputs(archive,route,control,source,build,read_source,env)
    if prepared is not None:return prepared
    return guided_inputs(route,control,source,build,env)


def plan(archive,route,control,source,build,read_source,env,*,stage):
    require(archive.is_dir() and not archive.is_symlink() and not (archive/'.git').exists(),'Feature activation requires disposable exact source archive')
    flags=scoped_flags(archive,route,read_source)
    defines=UNMARKED.copy();sdk=None;binding=None;ordinary_candidate=False
    if flags['sources']:
        sdk=sdk_stage(archive,ROUTES[route][0]);defines[0]='--dart-define=OCF_APPLE_AUDIO_SOURCES=true'
    if flags['guided']:
        gate,d,channel=selected_guided_inputs(archive,route,control,source,build,read_source,env)
        ordinary_candidate=d.get("qualification")=="ordinary-store-candidate-only"
        if ordinary_candidate:
            require(flags["sources"],"Ordinary Apple parity candidate must include Sources")
        bind=gate.binding(d,route);binding=bind['digest']
        if stage:
            prepared=gate.prepare_stage(archive,d,route,channel,read_source=read_source)
            require(prepared['binding']==bind and prepared['publication_authorized'] is False,'Guided stage result mismatch')
            guided_defines=prepared['dart_defines']
        else:
            gate.assets.verify(archive,archive,True,delivery_marker=gate.marker(bind))
            guided_defines=['--dart-define=OCF_MAIN_GUIDED_VISUALS=true','--dart-define=OCF_APPLE_GUIDED_DELIVERY='+binding,'--dart-define=OCF_APPLE_GUIDED_DELIVERY_PURPOSE=delivery']
        require(guided_defines==['--dart-define=OCF_MAIN_GUIDED_VISUALS=true','--dart-define=OCF_APPLE_GUIDED_DELIVERY='+binding,'--dart-define=OCF_APPLE_GUIDED_DELIVERY_PURPOSE=delivery'],'Unexpected guided defines')
        defines=defines[:1]+guided_defines
    else:require(not (archive/'assets/guided-apple').exists(),'Held product cannot contain marked guided assets')
    return {'schema':1,'route':route,'source':source,'build':build,'sources':flags['sources'],'guided':flags['guided'],'sdk_receipt_sha256':sdk,'guided_binding':binding,'dart_defines':defines,'distribution_authorized':False,
            **({'ordinary_candidate_only':True,'physical_verified':False,'upgrade_verified':False,
                'picker_verified':False,'app_review_authorized':False} if ordinary_candidate else {})}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('action',choices=('stage','args','verify'));p.add_argument('route',choices=ROUTES);p.add_argument('archive',type=Path);p.add_argument('receipt',type=Path);p.add_argument('--flutter-assets',type=Path);p.add_argument('--app',type=Path);a=p.parse_args()
    control,source,build,read_source=context(a.route,os.environ)
    val=plan(a.archive,a.route,control,source,build,read_source,os.environ,stage=a.action=='stage')
    if a.action=='stage':
        require(a.flutter_assets is None and a.app is None,'Unexpected final app tree during stage')
        with a.receipt.open('xb') as f:f.write(canonical(val))
        print('\n'.join(val['dart_defines']))
    else:
        require(a.receipt.is_file() and not a.receipt.is_symlink() and a.receipt.read_bytes()==canonical(val),'Exact staged feature receipt differs')
        if a.action=='args':
            require(a.flutter_assets is None and a.app is None,'Unexpected packaged tree before app build')
            print('\n'.join(val['dart_defines']));return
        require(a.flutter_assets is not None and a.flutter_assets.is_dir(),'Missing actual packaged Flutter assets')
        if val['guided']:
            gate,d,channel=selected_guided_inputs(a.archive,a.route,control,source,build,read_source,os.environ)
            gate.verify_content_stage(a.archive,a.flutter_assets,d,a.route,channel)
        else:require(not (a.flutter_assets/'assets/guided-apple').exists(),'Unmarked signed app contains detailed guided assets')
        if val['sources']:
            require(a.app is not None,'Actual signed Sources app tree required')
            verify_sources_package(a.archive,a.app,ROUTES[a.route][0],build)
        print('APPLE_PRODUCTION_FEATURE_STAGE_PASS; runtime and Store delivery proofs remain independent')

if __name__=='__main__':
    try:main()
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError,zipfile.BadZipFile) as exc:sys.exit('Apple production feature stage refused: '+str(exc))
