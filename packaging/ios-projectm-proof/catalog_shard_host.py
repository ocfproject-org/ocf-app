#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held supplemental Intel catalog shard host. No release or continuous admission."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import struct
import subprocess
import tarfile
import unicodedata
import urllib.request
import zipfile

from catalog_shard_contract import PRESET_SHA, TEXTURE_SHA, SHARDS, PRESETS, TEXTURES, order, validate_shape, integer

REPO='ocfproject-org/ocf-app'
PR=573
BRANCH='supervisor/ios-projectm-product-bridge'
WORKFLOW='.github/workflows/ios-projectm-catalog-shards-held.yml'
BUNDLE='org.ocfproject.ocfPreview'
FLUTTER='ae9b586f34a8443573f82ef57c3bf914a908cbf7'
PROJECTM='4967dc003e5206d7df3ff447287f7609c47d2343'
EVAL='e8c311e86f4d8c082e96e02b6a33525034eee6d4'
MARKER_PREFIX='<!-- ocf-ios-projectm-intel-shards: '
OTHER_MARKERS=('<!-- ocf-ios-projectm-intel-diagnostic:', '<!-- ocf-ios-projectm-intel-continuous:',
               '<!-- ocf-ios-projectm-product-proof:', '<!-- ocf-ios-projectm-rotation:')
PACKS=(
 ('Milkdrop-Original.zip',1422296,PRESET_SHA,
  'presets-milkdrop-original-e03b83e3338d8f1ed6cbcf908c719f249ef24288/Milkdrop-Original/',PRESETS,{'milk'}),
 ('textures.zip',3490286,TEXTURE_SHA,
  'presets-milkdrop-texture-pack-6368812f27bc747b517218fbf89d21d59afce4d9/textures/',TEXTURES,
  {'bmp','dds','jpg','jpeg','png','tga','webp'}))
MAX_APP=2<<30
MAX_ENTRIES=20000
MAX_RECEIPT=128<<10
CONFIG_FIELDS={'schema','source','runId','runAttempt','shard','sessionId','candidateSha','environmentSha'}
NATIVE_FIELDS=CONFIG_FIELDS|{'manifestSha','presetPackSha','texturePackSha','presets','textures','ordinals',
                            'nativeShardTerminal','ordinaryRouteProved','continuousRendererProved','runtimeQualified'}
CANDIDATE_FIELDS={'schema','source','runId','runAttempt','bundle','environment','environmentSha',
                  'appTreeSha','runnerSha','frameworkSha','archiveSha','candidateSha'}
ENV_FIELDS={'arch','xcode','xcodeBuild','sdk','osBuild','runtime','runtimeBuild','flutter','projectm','eval'}


def require(ok, code):
    if not ok: raise ValueError(code)


def exact(obj, fields):
    require(type(obj) is dict and set(obj)==set(fields),'closed-fields')
    return obj


def sha(data):return hashlib.sha256(data).hexdigest()


def canonical(obj):
    return (json.dumps(obj,sort_keys=True,separators=(',',':'),ensure_ascii=False)+'\n').encode()


def digest(value,n=64):
    require(type(value) is str and re.fullmatch(r'[0-9a-f]{%d}'%n,value) and value!='0'*n,'digest')
    return value


def positive(n):require(type(n) is int and 0<n<=10**20,'positive-id');return n


def read_json(path, cap=MAX_RECEIPT):
    path=Path(path)
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=cap,'bounded-regular-json')
    return decode(path.read_bytes())


def decode(data):
    def pairs(rows):
        result={}
        for k,v in rows:
            require(k not in result,'duplicate-json-field');result[k]=v
        return result
    return json.loads(data,object_pairs_hook=pairs,parse_constant=lambda _ : (_ for _ in ()).throw(ValueError('nonfinite-json')))


def write_json(path,value):
    with Path(path).open('xb') as f:f.write(canonical(value))


def file_sha(path,cap=MAX_APP):
    path=Path(path)
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=cap,'bounded-regular-file')
    h=hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda:f.read(1<<20),b''):h.update(block)
    return h.hexdigest()


class RejectMetadataRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise ValueError('metadata-redirect-rejected')


def public_json(path):
    require(re.fullmatch(r'pulls/573|actions/runs/[1-9][0-9]{0,19}(?:/attempts/1/jobs\?per_page=100|/artifacts\?per_page=100)?',path),'fixed-public-api')
    url=f'https://api.github.com/repos/{REPO}/{path}'
    token=os.environ.get('OCF_CATALOG_METADATA_TOKEN','')
    # GitHub began rolling out ghs_APPID_JWT installation tokens in April 2026.
    # Reject whitespace/control characters and unexpected formats; the fixed HTTPS
    # API, not a local token-shape check, authenticates the scoped bearer.
    legacy=re.fullmatch(r'[A-Za-z0-9_]{20,256}',token)
    stateless=(len(token)<=8192 and re.fullmatch(
        r'ghs_[A-Za-z0-9]{1,32}_[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',token))
    require(legacy or stateless,'missing-or-invalid-readonly-metadata-token')
    req=urllib.request.Request(url,headers={'Accept':'application/vnd.github+json','User-Agent':'OCF-held-catalog-proof',
        'Authorization':'Bearer '+token,'X-GitHub-Api-Version':'2022-11-28'})
    opener=urllib.request.build_opener(RejectMetadataRedirect())
    with opener.open(req,timeout=20) as response:
        require(response.geturl()==url and response.status==200,'public-api-response')
        raw=response.read((2<<20)+1)
    require(len(raw)<=2<<20,'public-api-bound')
    return decode(raw)


def verify_route(event,live,source,run,attempt,checkout):
    digest(source,40);positive(run)
    require(type(attempt) is int and attempt==1 and checkout==source,'exact-first-attempt-source')
    pr=event.get('pull_request',{})
    expected=MARKER_PREFIX+source+' -->'
    for row in (pr,live):
        require(row.get('number')==PR and row.get('draft') is True and row.get('state')=='open'
            and row.get('head',{}).get('sha')==source and row.get('head',{}).get('ref')==BRANCH
            and row.get('head',{}).get('repo',{}).get('full_name')==REPO
            and row.get('base',{}).get('repo',{}).get('full_name')==REPO,'same-repo-live-draft')
        body=row.get('body')
        require(isinstance(body,str) and body.count(expected)==1 and body.count(MARKER_PREFIX)==1 and body.count('<!-- ocf-ios-projectm-')==1
            and not any(m in body for m in OTHER_MARKERS),'exclusive-exact-shard-marker')
    require(event.get('action')=='edited' and event.get('repository',{}).get('full_name')==REPO
            and pr['body']==live['body'],'live-edited-body')
    prior=event.get('changes',{}).get('body',{}).get('from')
    require(type(prior) is str and expected not in prior,'fresh-marker-edit-only')


def command(*args):
    return subprocess.check_output(args,text=True,stderr=subprocess.DEVNULL).strip()


def environment(flutter):
    require(command('uname','-m')=='x86_64','intel-only')
    x=command('xcodebuild','-version').splitlines()
    require(x==['Xcode 26.5','Build version 17F42'],'pinned-xcode')
    require(command('git','-C',str(flutter),'rev-parse','HEAD')==FLUTTER,'pinned-flutter')
    sdk=command('xcrun','--sdk','iphonesimulator','--show-sdk-version')
    require(sdk=='26.5','pinned-ios-sdk')
    raw=decode(command('xcrun','simctl','list','runtimes','-j'))
    # Other installed simulator platforms may also report version 26.5.
    runtimes=[r for r in raw['runtimes'] if r.get('identifier')=='com.apple.CoreSimulator.SimRuntime.iOS-26-5' and r.get('isAvailable') is True and r.get('version')=='26.5']
    require(len(runtimes)==1,'exact-ios-simulator-runtime')
    r=runtimes[0]
    result={'arch':'x86_64','xcode':'26.5','xcodeBuild':'17F42','sdk':sdk,
            'osBuild':command('sw_vers','-buildVersion'),'runtime':r['identifier'],
            'runtimeBuild':r['buildversion'],'flutter':FLUTTER,'projectm':PROJECTM,'eval':EVAL}
    return validate_environment(result)


def validate_environment(env):
    exact(env,ENV_FIELDS)
    require(env['arch']=='x86_64' and env['xcode']=='26.5' and env['xcodeBuild']=='17F42' and env['sdk']=='26.5'
        and env['flutter']==FLUTTER and env['projectm']==PROJECTM and env['eval']==EVAL
        and env['runtime']=='com.apple.CoreSimulator.SimRuntime.iOS-26-5'
        and all(type(env[k]) is str and re.fullmatch(r'[A-Za-z0-9]{1,24}',env[k]) for k in ('runtimeBuild','osBuild')),
        'pinned-native-environment')
    return env


def safe_name(name):
    require(type(name) is str and name and not any(ord(c)<32 or ord(c)==127 for c in name) and '\\' not in name
        and not name.startswith('/') and len(name.encode())<=4096,'safe-relative-name')
    parts=name.split('/')
    require(all(p not in ('','.','..') for p in parts) and ':' not in name,'canonical-relative-name')
    return parts


def safe_link(name,target):
    require(type(target) is str and target and not target.startswith('/') and '\\' not in target
        and ':' not in target and not any(ord(c)<32 for c in target),'safe-relative-link')
    parts=safe_name(name)[:-1]
    for part in target.split('/'):
        if part in ('','.'):continue
        if part=='..':
            require(len(parts)>1,'link-escape');parts.pop()
        else:parts.append(part)
    require(parts and parts[0]=='Runner.app','link-outside-app')
    return '/'.join(parts)


def app_records(app):
    app=Path(app)
    require(app.name=='Runner.app' and app.is_dir() and not app.is_symlink(),'expected-app-directory')
    rows=[];folded=set();total=0
    for f in [app,*sorted(app.rglob('*'))]:
        name=f.relative_to(app.parent).as_posix()
        safe_name(name);key=unicodedata.normalize('NFC',name).casefold()
        require(key not in folded and len(rows)<MAX_ENTRIES,'duplicate-or-too-many-app-members');folded.add(key)
        mode=stat.S_IMODE(f.lstat().st_mode)
        require(mode&~0o777==0,'unsafe-app-mode')
        if f.is_symlink():
            target=os.readlink(f);safe_link(name,target);require(f.resolve(strict=True).is_relative_to(app.resolve()),'resolved-link-escape');row={'name':name,'kind':'link','mode':mode,'target':target}
        elif f.is_dir():row={'name':name,'kind':'directory','mode':mode}
        elif f.is_file():
            size=f.stat().st_size;total+=size;require(total<=MAX_APP,'app-size')
            # Empty regular bundle files are legitimate; file_sha is strict only for evidence.
            h=hashlib.sha256()
            with f.open('rb') as stream:
                for part in iter(lambda:stream.read(1<<20),b''):h.update(part)
            row={'name':name,'kind':'file','mode':mode,'bytes':size,'sha':h.hexdigest()}
        else:raise ValueError('nonregular-app-member')
        rows.append(row)
    require((app/'Runner').is_file() and not (app/'Runner').is_symlink()
        and (app/'Frameworks/projectM.framework/projectM').is_file(),'marked-native-binaries')
    return rows


def app_identity(app):
    return {'appTreeSha':sha(canonical(app_records(app))),
            'runnerSha':file_sha(Path(app)/'Runner'),
            'frameworkSha':file_sha((Path(app)/'Frameworks/projectM.framework/projectM').resolve(strict=True))}


def normalize_simulator_bundle_modes(app):
    """Prepare the detached simulator candidate with observed install modes.

    Exact failed preflight 52660108546 reported 31 mode-only differences:
    simctl made directories 0755 and non-Runner regular bundle files 0644.
    Normalize before hashing the archive, not by exempting installed drift.
    Every file byte, path, kind and link target must remain identical.
    """
    app=Path(app);before=app_records(app)
    for row in before:
        path=app.parent/row['name']
        if row['kind']=='link':continue
        mode=0o755 if row['kind']=='directory' or row['name']=='Runner.app/Runner' else 0o644
        path.chmod(mode)
    after=app_records(app)
    require([{k:v for k,v in row.items() if k!='mode'} for row in before]==
            [{k:v for k,v in row.items() if k!='mode'} for row in after],'normalization-changed-app-content')
    for row in after:
        if row['kind']!='link':
            require(row['mode']==(0o755 if row['kind']=='directory' or row['name']=='Runner.app/Runner' else 0o644),'simulator-candidate-mode')
    return after


def candidate(app,output,source,run,env):
    digest(source,40);positive(run);validate_environment(env)
    output=Path(output);require(output.is_dir() and not output.is_symlink() and not any(output.iterdir()),'fresh-candidate-output')
    rows=normalize_simulator_bundle_modes(app)
    archive=output/'Runner.app.tar.gz'
    with tarfile.open(archive,'x:gz',dereference=False) as tar:
        for row in rows:
            tar.add(Path(app).parent/row['name'],arcname=row['name'],recursive=False)
    body={'schema':1,'source':source,'runId':run,'runAttempt':1,'bundle':BUNDLE,
          'environment':env,'environmentSha':sha(canonical(env)),**app_identity(app),'archiveSha':file_sha(archive)}
    body['candidateSha']=sha(canonical(body))
    write_json(output/'candidate.json',body)
    return body


def verify_candidate_receipt(row,source,run,env):
    exact(row,CANDIDATE_FIELDS)
    require(type(row['schema']) is int and row['schema']==1 and row['source']==digest(source,40)
        and row['runId']==positive(run) and type(row['runAttempt']) is int and row['runAttempt']==1
        and row['bundle']==BUNDLE and row['environment']==validate_environment(env)
        and row['environmentSha']==sha(canonical(env)),'candidate-identity')
    for k in ('appTreeSha','runnerSha','frameworkSha','archiveSha','candidateSha'):digest(row[k])
    require(row['candidateSha']==sha(canonical({k:v for k,v in row.items() if k!='candidateSha'})),'candidate-digest')
    return row


def extract_candidate(directory,output,source,run,env):
    directory=Path(directory);output=Path(output)
    require(directory.is_dir() and not directory.is_symlink() and {p.name for p in directory.iterdir()}=={'Runner.app.tar.gz','candidate.json'},'exact-candidate-members')
    require(output.is_dir() and not output.is_symlink() and not any(output.iterdir()),'fresh-extract-directory')
    row=verify_candidate_receipt(read_json(directory/'candidate.json'),source,run,env)
    archive=directory/'Runner.app.tar.gz'
    require(file_sha(archive)==row['archiveSha'],'candidate-archive-digest')
    with tarfile.open(archive,'r:gz') as tar:
        members={};folded=set();total=0
        for info in tar:
            name=info.name.rstrip('/') if info.isdir() else info.name
            parts=safe_name(name);key=unicodedata.normalize('NFC',name).casefold()
            require(parts[0]=='Runner.app' and key not in folded and len(members)<MAX_ENTRIES
                    and info.mode&~0o777==0,'unsafe-candidate-member');folded.add(key)
            require(info.isdir() or info.isfile() or info.issym(),'unsupported-tar-type')
            if info.issym():safe_link(name,info.linkname)
            if info.isfile():total+=info.size;require(0<=info.size and total<=MAX_APP,'candidate-total-size')
            members[name]=info
        require('Runner.app' in members and members['Runner.app'].isdir(),'missing-app-root')
        for name,info in members.items():
            for parent in PurePosixPath(name).parents:
                if str(parent)=='.':continue
                require(str(parent) in members and members[str(parent)].isdir(),'tar-link-or-missing-parent')
        for name,info in sorted(members.items(),key=lambda x:x[0].count('/')):
            if info.isdir():(output/name).mkdir()
        for name,info in members.items():
            dest=output/name
            if info.isfile():
                with tar.extractfile(info) as src,dest.open('xb') as dst:
                    remaining=info.size
                    while remaining:
                        buf=src.read(min(remaining,1<<20));require(buf,'short-tar-member')
                        dst.write(buf);remaining-=len(buf)
                dest.chmod(info.mode)
            elif info.issym():dest.symlink_to(info.linkname)
        for name,info in sorted(members.items(),key=lambda x:-x[0].count('/')):
            if info.isdir():(output/name).chmod(info.mode)
    verify_installed(output/'Runner.app',row)
    return row


def verify_installed(app,row,reference=None,diagnostic=None):
    actual=app_identity(app)
    if reference is not None or diagnostic is not None:
        require(reference is not None and diagnostic is not None,'paired-install-diagnostic-arguments')
        expected=app_identity(reference)
        require(all(row[k]==v for k,v in expected.items()),'diagnostic-reference-identity-drift')
        before={x['name']:x for x in app_records(reference)};after={x['name']:x for x in app_records(app)}
        changes=[];counts={}
        for name in sorted(set(before)|set(after)):
            a,b=before.get(name),after.get(name)
            if a==b:continue
            fields=['added'] if a is None else ['removed'] if b is None else sorted(k for k in set(a)|set(b) if a.get(k)!=b.get(k))
            for field in fields:counts[field]=counts.get(field,0)+1
            if len(changes)<32:
                changes.append({'name':name,'fields':fields,
                                'before':{k:a.get(k) for k in fields if k in ('kind','mode','bytes','sha')} if a else None,
                                'after':{k:b.get(k) for k in fields if k in ('kind','mode','bytes','sha')} if b else None})
        write_json(diagnostic,{'schema':1,'scope':'strict-installed-app-identity-diagnostic-only',
            'expected':expected,'actual':actual,'equalFields':{k:row[k]==v for k,v in actual.items()},
            'changedMemberCount':sum(1 for k in set(before)|set(after) if before.get(k)!=after.get(k)),
            'changedFieldCounts':counts,'sample':changes,'nativeShardQualified':False})
    require(all(row[k]==v for k,v in actual.items()),'installed-app-identity-drift')


def shard_config(container,udid,shard,candidate_row):
    order(shard)
    require(re.fullmatch(r'[A-Fa-f0-9]{8}-(?:[A-Fa-f0-9]{4}-){3}[A-Fa-f0-9]{12}',udid),'actual-owned-simulator-id')
    container=Path(container)
    require(container.is_dir() and not container.is_symlink(),'actual-owned-container')
    directory=container/'Library/Application Support'/BUNDLE
    directory.mkdir(parents=True,exist_ok=True)
    require(directory.resolve().is_relative_to(container.resolve()) and not directory.is_symlink(),'owned-container-path')
    cfg={'schema':1,'source':candidate_row['source'],'runId':candidate_row['runId'],'runAttempt':1,
         'shard':shard,'candidateSha':candidate_row['candidateSha'],'environmentSha':candidate_row['environmentSha'],
         'sessionId':sha(canonical({'udid':udid,'run':candidate_row['runId'],'source':candidate_row['source'],
                                    'shard':shard,'candidateSha':candidate_row['candidateSha']}))}
    path=directory/'.ocf-ios-projectm-catalog-shard.json'
    write_json(path,cfg)
    return path,cfg


def archive_names(path,size,expected_sha,prefix,count,extensions):
    require(Path(path).stat().st_size==size and file_sha(path,size)==expected_sha,'pinned-pack-sha')
    names=[];folded=set()
    with zipfile.ZipFile(path) as z:
        entries=z.infolist();require(count<=len(entries)<=count+32,'pinned-pack-entry-count')
        for entry in entries:
            full=entry.filename
            if full.endswith('/') or not full.startswith(prefix):continue
            name=full[len(prefix):]
            if name.rsplit('.',1)[-1].lower() not in extensions:continue
            require(len(safe_name(name))==1 and len(name.encode())<=255 and entry.file_size>0
                    and entry.compress_type in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED)
                    and not entry.flag_bits&1,'pinned-pack-member')
            mode=(entry.external_attr>>16)&0o170000
            require(entry.create_system!=3 or mode in (0,0o100000),'pinned-pack-unix-member')
            key=unicodedata.normalize('NFC',name).lower()
            require(key not in folded,'duplicate-pack-name');folded.add(key);names.append(name)
    require(len(names)==count,'exact-pack-members')
    return names


def manifest_digest(names):
    return sha(b''.join(struct.pack('>I',len(raw))+raw for raw in (n.encode() for n in names)))


def swift_sort(names, binary=None):
    command=['xcrun','swift',str(Path(__file__).with_name('catalog-shard-sort.swift'))] if binary is None else [str(binary)]
    result=subprocess.check_output(command,input=canonical(names),timeout=45,stderr=subprocess.DEVNULL)
    return decode(result)


def sealed_sorter(raw, expected_sha):
    # The shell compiles the pinned source into the same private stage as
    # the native response; no caller chooses an arbitrary executable path.
    binary=Path(raw).parent/'catalog-shard-sort'
    require(binary.is_file() and not binary.is_symlink() and file_sha(binary)==digest(expected_sha),'exact-compiled-host-sorter')
    return binary


def manifest_from_cache(container,sort=swift_sort):
    active=Path(container)/'Library/Application Support/ocf-visualizer-pack/.milkdrop-active-v1'
    require(active.is_dir() and not active.is_symlink() and active.resolve().is_relative_to(Path(container).resolve()),'actual-owned-cache')
    names=archive_names(active/PACKS[0][0],*PACKS[0][1:])
    archive_names(active/PACKS[1][0],*PACKS[1][1:])
    ordered=sort(names)
    require(type(ordered) is list and len(ordered)==PRESETS and set(ordered)==set(names),'independent-native-order')
    return manifest_digest(ordered)


def artifact_name(source,run,shard=None):
    return f'ocf-ios-projectm-catalog-{source}-{run}-1-'+('candidate' if shard is None else f'shard-{shard}')


def seal(native,config,candidate_row,manifest_sha,driver_exit,raw_sha):
    exact(native,NATIVE_FIELDS);exact(config,CONFIG_FIELDS)
    require(type(driver_exit) is int and driver_exit==0,'actual-driver-failed')
    require({k:native[k] for k in CONFIG_FIELDS}==config and config['candidateSha']==candidate_row['candidateSha']
        and config['environmentSha']==candidate_row['environmentSha'] and config['source']==candidate_row['source']
        and config['runId']==candidate_row['runId'] and config['runAttempt']==1,'actual-native-config')
    require(native['manifestSha']==digest(manifest_sha) and native['presetPackSha']==PRESET_SHA
        and native['texturePackSha']==TEXTURE_SHA and native['presets']==PRESETS and native['textures']==TEXTURES
        and native['nativeShardTerminal'] is True and native['ordinaryRouteProved'] is False
        and native['continuousRendererProved'] is False and native['runtimeQualified'] is False,'actual-native-terminal')
    require(type(native['ordinals']) is list and [r.get('ordinal') for r in native['ordinals']]==order(config['shard']),'exact-native-ordinal-visits')
    digest(config['sessionId']);previous=None
    for ordinal,row in zip(order(config['shard']),native['ordinals']):
        exact(row,{'ordinal','selected','selectionState','nativeOrdinal','textureId','width','height','pixelHash','failed',
                   'beforeSequence','selectedSequence','frameSequence','beforePCM','framePCM','pcmCallsCompleted'})
        require(type(row['ordinal']) is int and row['ordinal']==ordinal and type(row['nativeOrdinal']) is int
            and row['nativeOrdinal']==ordinal and row['selected'] is True and row['selectionState']=='accepted'
            and row['failed'] is False and (row['width'],row['height'])==(160,128)
            and type(row['pcmCallsCompleted']) is int and row['pcmCallsCompleted']==8
            and type(row['pixelHash']) is str and re.fullmatch(r'[0-9a-f]{16}',row['pixelHash']),'native-shard-row')
        require(all(integer(row[k]) for k in ('textureId','beforeSequence','selectedSequence','frameSequence','beforePCM','framePCM'))
            and row['frameSequence']>max(row['beforeSequence'],row['selectedSequence'])
            and row['framePCM']>row['beforePCM'],'native-frame-pcm-progress')
        if previous is not None:
            require(row['textureId']==previous['textureId'] and row['beforeSequence']>=previous['frameSequence']
                and row['beforePCM']>=previous['framePCM'],'native-shard-continuity')
        previous=row
    shape={k:native[k] for k in ('schema','source','manifestSha','candidateSha','environmentSha','presetPackSha',
                                'texturePackSha','presets','textures','shard','sessionId','ordinals')}
    shape.update(driverExit=0,terminalResponse=True)
    return {'schema':1,'runId':config['runId'],'runAttempt':1,'artifactName':artifact_name(config['source'],config['runId'],config['shard']),
            'nativeReportSha':digest(raw_sha),'installedIdentityVerified':True,'independentManifestVerified':True,
            'shape':shape,'runtimeQualified':False,'continuousRendererProved':False}


def ordinal487_disposition(checkpoint=None, complete=False):
    # A fresh sixth visit tests the transition but can never close the late-instance failure.
    require(order(7)[:6]==list(range(482,488)), 'ordinal487-range')
    state='fresh-shard-accepted' if complete else 'diagnostic-unavailable'
    if not complete and checkpoint is not None:
        state=('checkpoint-reached-later-visit' if checkpoint['accepted']>=6 else
               'checkpoint-at-487-not-terminal' if checkpoint['ordinal']==487 else 'checkpoint-before-487')
    return {'shard':7,'ordinal':487,'visit':6,'precedingOrdinal':486,'state':state,
            'lateSameInstanceFailureClosed':False}


def aggregate(rows,native_reports,candidate_row,run_meta,jobs_meta,artifact_meta):
    source=candidate_row['source'];run=candidate_row['runId']
    verify_candidate_receipt(candidate_row,source,run,candidate_row['environment'])
    require(run_meta.get('id')==run and run_meta.get('run_attempt')==1 and run_meta.get('head_sha')==source
        and run_meta.get('event')=='pull_request' and run_meta.get('path')==WORKFLOW
        and run_meta.get('head_repository',{}).get('full_name')==REPO
        and run_meta.get('repository',{}).get('full_name')==REPO
        and run_meta.get('status')=='in_progress' and run_meta.get('conclusion') is None,'exact-live-original-run')
    require(any(p.get('number')==PR for p in run_meta.get('pull_requests',[])),'exact-held-pr-run')
    jobs=jobs_meta.get('jobs',[]);expected={'Admit exact held shard route','Build exact marked Intel catalog target',*(f'Catalog shard {i}' for i in range(SHARDS))}
    require(type(jobs) is list and jobs_meta.get('total_count')==len(jobs)==len(expected)+1,'complete-original-jobs')
    byname={j.get('name'):j for j in jobs}
    require(len(byname)==len(jobs) and set(byname)==expected|{'Aggregate held catalog shards'},'foreign-or-missing-job')
    require(len({positive(j.get('id')) for j in jobs})==len(jobs),'duplicate-job-id')
    for j in jobs:
        require(j.get('run_id')==run and j.get('run_attempt')==1 and j.get('head_sha')==source,'foreign-job-source')
    for name in expected:require(byname[name].get('status')=='completed' and byname[name].get('conclusion')=='success','failed-native-or-build-job')
    require(byname['Aggregate held catalog shards'].get('status')=='in_progress','aggregate-not-live')
    artifacts=artifact_meta.get('artifacts',[])
    names={artifact_name(source,run),*(artifact_name(source,run,i) for i in range(SHARDS))}
    require(type(artifacts) is list and artifact_meta.get('total_count')==len(artifacts)==len(names),'complete-original-artifacts')
    byartifact={a.get('name'):a for a in artifacts}
    require(len(byartifact)==len(artifacts) and set(byartifact)==names,'foreign-or-duplicate-artifact')
    require(len({positive(a.get('id')) for a in artifacts})==len(artifacts),'duplicate-artifact-id')
    for artifact in artifacts:
        wr=artifact.get('workflow_run',{})
        require(wr.get('id')==run and wr.get('head_sha')==source and artifact.get('expired') is False
            and type(artifact.get('size_in_bytes')) is int and 0<artifact['size_in_bytes']<=MAX_APP
            and type(artifact.get('digest')) is str and artifact['digest'].startswith('sha256:'),'foreign-artifact-metadata')
        digest(artifact['digest'][7:])
    require(type(rows) is list and type(native_reports) is list and len(rows)==len(native_reports)==SHARDS,'exact-eight-actual-receipts')
    shapes=[]
    for i,row in enumerate(rows):
        exact(row,{'schema','runId','runAttempt','artifactName','nativeReportSha','installedIdentityVerified',
                   'independentManifestVerified','shape','runtimeQualified','continuousRendererProved'})
        require(row['schema']==1 and row['runId']==run and row['runAttempt']==1
                and row['artifactName']==artifact_name(source,run,i) and row['installedIdentityVerified'] is True
                and row['independentManifestVerified'] is True and row['runtimeQualified'] is False
                and row['continuousRendererProved'] is False,'foreign-or-unverified-shard-receipt')
        raw=native_reports[i]
        require(type(raw) is bytes and 0<len(raw)<=MAX_RECEIPT and sha(raw)==digest(row['nativeReportSha']),'native-report-bytes')
        native=decode(raw);exact(native,NATIVE_FIELDS)
        config={k:native[k] for k in CONFIG_FIELDS}
        require(seal(native,config,candidate_row,row['shape']['manifestSha'],0,sha(raw))==row,'native-report-host-binding')
        shapes.append(row['shape'])
    result=validate_shape(shapes,source=source,manifest_sha=shapes[0]['manifestSha'],
                          candidate_sha=candidate_row['candidateSha'],environment=candidate_row['environmentSha'])
    return {'schema':1,'scope':'supplemental-same-run-native-shard-observation-only','source':source,'runId':run,'runAttempt':1,
            'candidateSha':candidate_row['candidateSha'],'manifestSha':shapes[0]['manifestSha'],**result,
            'providerArtifacts':[{'id':byartifact[n]['id'],'name':n,'digest':byartifact[n]['digest']} for n in sorted(names)],
            'ordinal487Disposition':ordinal487_disposition(complete=True),
            'supplementalNativeShardCoverageObserved':True,'providerArchiveBytesIndependentlyVerified':False,'originalRunSuccessVerified':False,
            'ordinaryRouteProved':False,'runtimeQualified':False,'continuousRendererProved':False,
            'releaseAdmitted':False}


def failure_checkpoint(log,source,run,shard,stage,config=None):
    digest(source,40);positive(run);visits=order(shard)
    require(stage in ('candidate','simulator','install','driver','seal','complete','cleanup'),'closed-stage')
    checkpoint=None
    setup=('setup-welcome','setup-app','setup-library','setup-pack','setup-renderer','setup-renderer-id','setup-state','setup-invalid-preset')
    visit_phases=('before','select','select-ack','select-status','select-checks','select-frame','pcm','frame')
    terminal=('complete','presets-visited','native-close','post-close-frame','post-close-catalog','response-ready')
    phases=setup+visit_phases+terminal
    def valid(ordinal,accepted,phase):
        return type(ordinal) is int and type(accepted) is int and phase in phases and ((phase in setup and ordinal==visits[0] and accepted==0) or (phase in terminal and ordinal==visits[-1] and accepted==len(visits)) or (phase in visit_phases and 0<=accepted<len(visits) and ordinal==visits[accepted]))
    log=Path(log)
    if log.is_file() and not log.is_symlink():
        with log.open('rb') as f:
            f.seek(max(0,log.stat().st_size-(256<<10)))
            tail=f.read(256<<10).decode('utf-8','replace')
        for line in tail.splitlines():
            text=re.sub(r'^\s*\[\s*(?:[+-]?\d+\s*ms)?\s*\]\s*','',line.strip(),count=1)
            match=re.fullmatch(r'OCF shard checkpoint shard=(\d) ordinal=(\d{1,3}) accepted=(\d{1,2}) phase=([a-z-]{1,32})',text)
            if not match:continue
            index,ordinal,accepted,phase=int(match[1]),int(match[2]),int(match[3]),match[4]
            if index!=shard or not valid(ordinal,accepted,phase):continue
            checkpoint={'ordinal':ordinal,'accepted':accepted,'phase':phase}
    # Exact bounded app-data heartbeat, not qualification. It survives a
    # missing/truncated Flutter stdout stream and is rejected on foreign IDs.
    if config is not None:
        try:
            cfgpath=Path(config); path=cfgpath.with_name('.ocf-ios-projectm-shard-progress.json')
            require(cfgpath.is_file() and not cfgpath.is_symlink() and path.is_file() and not path.is_symlink(),'diagnostic-owned-config')
            cfg=read_json(cfgpath,4096); row=read_json(path,4096)
            require(set(cfg)=={'schema','source','runId','runAttempt','shard','sessionId','candidateSha','environmentSha'},'diagnostic-config-fields')
            require(cfg['schema']==1 and cfg['source']==source and cfg['runId']==run and cfg['runAttempt']==1 and cfg['shard']==shard,'diagnostic-config-identity')
            for k in ('sessionId','candidateSha','environmentSha'):digest(cfg[k],64)
            require(set(row)==set(cfg)|{'ordinal','accepted','phase'} and all(row[k]==v for k,v in cfg.items()),'diagnostic-progress-identity')
            ordinal,accepted,phase=row['ordinal'],row['accepted'],row['phase']
            require(valid(ordinal,accepted,phase),'diagnostic-progress-range')
            checkpoint={'ordinal':ordinal,'accepted':accepted,'phase':phase}
        except (ValueError,TypeError,KeyError,OSError):
            pass
    result={'schema':1,'scope':'bounded-shard-failure-only','source':source,'runId':run,'runAttempt':1,
            'shard':shard,'stage':stage,'checkpoint':checkpoint,'nativeShardQualified':False}
    if shard==7:result['ordinal487Disposition']=ordinal487_disposition(checkpoint)
    return result


def main():
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest='mode',required=True)
    r=sub.add_parser('route');r.add_argument('source');r.add_argument('run',type=int);r.add_argument('attempt',type=int);r.add_argument('event',type=Path)
    r=sub.add_parser('environment');r.add_argument('flutter',type=Path);r.add_argument('output',type=Path)
    r=sub.add_parser('candidate');r.add_argument('app',type=Path);r.add_argument('output',type=Path);r.add_argument('source');r.add_argument('run',type=int);r.add_argument('environment',type=Path)
    r=sub.add_parser('extract');r.add_argument('directory',type=Path);r.add_argument('output',type=Path);r.add_argument('source');r.add_argument('run',type=int);r.add_argument('environment',type=Path)
    r=sub.add_parser('installed');r.add_argument('app',type=Path);r.add_argument('candidate',type=Path);r.add_argument('--reference',type=Path);r.add_argument('--diagnostic',type=Path)
    r=sub.add_parser('configure');r.add_argument('container',type=Path);r.add_argument('udid');r.add_argument('shard',type=int);r.add_argument('candidate',type=Path)
    r=sub.add_parser('seal');r.add_argument('raw',type=Path);r.add_argument('config',type=Path);r.add_argument('candidate',type=Path);r.add_argument('container',type=Path);r.add_argument('installed',type=Path);r.add_argument('driver_exit',type=int);r.add_argument('output',type=Path);r.add_argument('--sort-sha',required=True)
    r=sub.add_parser('failure');r.add_argument('log',type=Path);r.add_argument('source');r.add_argument('run',type=int);r.add_argument('shard',type=int);r.add_argument('stage');r.add_argument('output',type=Path);r.add_argument('--config',type=Path)
    r=sub.add_parser('aggregate');r.add_argument('candidate',type=Path);r.add_argument('receipts',type=Path);r.add_argument('output',type=Path)
    a=p.parse_args()
    if a.mode=='route':verify_route(read_json(a.event,2<<20),public_json('pulls/573'),a.source,a.run,a.attempt,command('git','rev-parse','HEAD'))
    elif a.mode=='environment':write_json(a.output,environment(a.flutter))
    elif a.mode=='candidate':candidate(a.app,a.output,a.source,a.run,read_json(a.environment))
    elif a.mode=='extract':extract_candidate(a.directory,a.output,a.source,a.run,read_json(a.environment))
    elif a.mode=='installed':verify_installed(a.app,read_json(a.candidate),a.reference,a.diagnostic)
    elif a.mode=='configure':print(shard_config(a.container,a.udid,a.shard,read_json(a.candidate))[0])
    elif a.mode=='seal':
        c=read_json(a.candidate);verify_installed(a.installed,c)
        native=read_json(a.raw);raw=a.raw.read_bytes();require(native==decode(raw),'native-report-changed')
        binary=sealed_sorter(a.raw,a.sort_sha)
        sealed=seal(native,read_json(a.config),c,manifest_from_cache(a.container,lambda names:swift_sort(names,binary)),a.driver_exit,sha(raw))
        with a.output.with_name('native-response.json').open('xb') as f:f.write(raw)
        write_json(a.output,sealed)
    elif a.mode=='failure':
        write_json(a.output,failure_checkpoint(a.log,a.source,a.run,a.shard,a.stage,a.config))
    elif a.mode=='aggregate':
        c=read_json(a.candidate);run=c['runId'];source=c['source']
        require(file_sha(a.candidate.parent/'Runner.app.tar.gz')==c['archiveSha'],'aggregate-candidate-archive-digest')
        names=[artifact_name(source,run,i) for i in range(SHARDS)]
        require(a.receipts.is_dir() and not a.receipts.is_symlink() and {x.name for x in a.receipts.iterdir()}==set(names),'exact-receipt-directories')
        rows=[];reports=[]
        for name in names:
            folder=a.receipts/name
            require(folder.is_dir() and not folder.is_symlink() and {x.name for x in folder.iterdir()}=={'receipt.json','native-response.json'},'exact-receipt-and-native-report')
            rows.append(read_json(folder/'receipt.json'))
            raw=folder/'native-response.json'
            read_json(raw);reports.append(raw.read_bytes())
        result=aggregate(rows,reports,c,public_json(f'actions/runs/{run}'),public_json(f'actions/runs/{run}/attempts/1/jobs?per_page=100'),public_json(f'actions/runs/{run}/artifacts?per_page=100'))
        write_json(a.output,result)


if __name__=='__main__':main()
