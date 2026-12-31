#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only held F-Droid input equivalence observer, not offline build proof."""
import argparse
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess

import verify_guided_candidate as gate
synthetic=importlib.import_module('compare-synthetic-qualification')
CANONICAL_ROOT=Path('/opt/ocf-fdroid-held')
ROOT=gate.ROOT
FLUTTER='ae9b586f34a8443573f82ef57c3bf914a908cbf7'
PROJECTM='4967dc003e5206d7df3ff447287f7609c47d2343'
EVAL='e8c311e86f4d8c082e96e02b6a33525034eee6d4'
GRADLE='9.5.0'
SCOPE='held-fdroid-offline-input-observation'
MAX_FILE=512<<20
MAX_FILES=60000
MAX_PUB=2<<30
MAX_GRADLE=8<<30
MAX_RECEIPT=4<<20
VERSION=re.compile(r'[0-9]+(?:\.[0-9]+)+(?:[-+][A-Za-z0-9.\-]+)?\Z')
COORD=re.compile(r'[A-Za-z0-9_.+~\-]+\Z')
HEX40=re.compile(r'[a-f0-9]{40}\Z')
HEX64=re.compile(r'[a-f0-9]{64}\Z')
PATHS={'FLUTTER_SDK':'flutter','ANDROID_HOME':'android-sdk','JAVA_HOME':'jdk','GRADLE_BIN':'gradle/gradle-9.5.0/bin/gradle',
       'GRADLE_USER_HOME':'gradle-home','PUB_CACHE':'pub-cache'}
SOURCE_PATHS=('pubspec.yaml','pubspec.lock','android/settings.gradle.kts','android/build.gradle.kts','android/app/build.gradle.kts','android/gradle.properties','android/gradle/wrapper/gradle-wrapper.properties')
TOOL_MEMBERS=('platforms/android-36/android.jar','build-tools/36.0.0/aapt2','build-tools/36.0.0/apksigner',
              'build-tools/36.0.0/lib/apksigner.jar','build-tools/36.0.0/zipalign',
              'ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/clang','cmake/3.22.1/bin/cmake')


def require(ok,message):
    if not ok:raise ValueError(message)


def canonical(row):
    return (json.dumps(row,sort_keys=True,separators=(',',':'))+'\n').encode()


def sha(raw):return hashlib.sha256(raw).hexdigest()


def no_links(root,path,*,directory=False):
    require(path.is_relative_to(root) and root.resolve(strict=True)==root and not root.is_symlink(),'Expected canonical dedicated input root')
    cur=root
    for part in path.relative_to(root).parts:
        require(part not in ('','.','..'),'Unsafe input path')
        cur=cur/part
        require(not cur.is_symlink(),'Redirected offline input')
    require(path.is_dir() if directory else path.is_file(),'Missing offline input')
    return path


def file_row(path):
    info=path.lstat()
    require(stat.S_ISREG(info.st_mode) and 0<=info.st_size<=MAX_FILE,'Unexpected or oversized cache artifact')
    h=hashlib.sha256();h1=hashlib.sha1();count=0
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
    with os.fdopen(fd,'rb') as f:
        start=os.fstat(f.fileno())
        for chunk in iter(lambda:f.read(1<<20),b''):
            count+=len(chunk);require(count<=MAX_FILE,'Cache artifact exceeded bound while inspected')
            h.update(chunk);h1.update(chunk)
        end=os.fstat(f.fileno())
    final=path.lstat()
    key=lambda x:(x.st_dev,x.st_ino,x.st_size,x.st_mtime_ns)
    require(key(info)==key(start)==key(end)==key(final) and count==info.st_size,'Cache artifact changed while inspected')
    return {'bytes':info.st_size,'sha256':h.hexdigest(),'sha1':h1.hexdigest(),'executable_bits':info.st_mode&0o111}


def walk_members(root):
    # Do not collect an unbounded recursive path listing before applying the
    # file/directory count limit. Never follow directory symlinks.
    count=0
    def fail(_):raise ValueError('Unreadable offline cache directory')
    for current,dirs,files in os.walk(root,topdown=True,followlinks=False,onerror=fail):
        count+=len(dirs)+len(files)
        require(count<=MAX_FILES*2,'Offline cache tree exceeds member bound')
        dirs.sort();files.sort();base=Path(current)
        for name in dirs:
            require(not (base/name).is_symlink(),'Redirected cache directory')
        for name in files:
            p=base/name
            require(not p.is_symlink() and p.is_file(),'Redirected or special cache member')
            yield p


def bounded_tree(root,*,limit):
    rows=[];total=0
    for path in walk_members(root):
        require(len(rows)<MAX_FILES,'Unexpected or excessive hosted package members')
        relative=path.relative_to(root).as_posix()
        require('.git' not in path.relative_to(root).parts and len(relative)<=1024,'Unexpected package path')
        row=file_row(path);total+=row['bytes'];require(total<=limit,'Hosted package cache exceeds bound')
        row.pop('sha1');rows.append({'path':relative,**row})
    require(rows,'Empty hosted package directory')
    return {'files':len(rows),'bytes':total,'tree_sha256':sha(canonical(rows))}


def scalar(line,prefix):
    require(line.startswith(prefix),'Unexpected pub lockfile layout')
    value=line[len(prefix):]
    if value.startswith('"'):
        require(value.endswith('"') and '"' not in value[1:-1] and '\\' not in value,'Unexpected lockfile quoted value')
        value=value[1:-1]
    require(bool(value),'Empty lockfile value')
    return value


def parse_pub_lock(raw):
    # Strict parser for the actual generated pub lockfile shape in this source.
    # New source types/URLs or layouts require review, never a partial parser.
    require(0<len(raw)<=512<<10,'Oversized pub lockfile')
    lines=raw.decode().splitlines()
    while lines and lines[0].startswith('#'):lines.pop(0)
    require(lines and lines.pop(0)=='packages:','Expected generated pub package lock')
    hosted={};sdk=[];seen=set()
    while lines and lines[0]!='sdks:':
        match=re.fullmatch(r'  ([a-z][a-z0-9_]*):',lines.pop(0))
        require(match is not None and match[1] not in seen,'Unexpected or repeated pub locked package')
        name=match[1];seen.add(name)
        require(len(lines)>=4,'Incomplete locked package')
        dependency=scalar(lines.pop(0),'    dependency: ')
        require(dependency in ('transitive','direct main','direct dev'),'Unexpected dependency class')
        if lines[0]=='    description:':
            lines.pop(0);require(len(lines)>=5,'Incomplete hosted package')
            require(scalar(lines.pop(0),'      name: ')==name,'Hosted package name differs')
            digest=scalar(lines.pop(0),'      sha256: ')
            require(HEX64.fullmatch(digest) and scalar(lines.pop(0),'      url: ')=='https://pub.dev','Expected lock-pinned public hosted SHA')
            require(lines.pop(0)=='    source: hosted','Unexpected hosted dependency source')
            version=scalar(lines.pop(0),'    version: ')
            require(VERSION.fullmatch(version),'Unexpected locked pub version')
            hosted[name]={'version':version,'archive_sha256':digest}
        else:
            require(lines.pop(0)=='    description: flutter' and lines.pop(0)=='    source: sdk'
                    and scalar(lines.pop(0),'    version: ')=='0.0.0','Unexpected SDK dependency source')
            sdk.append(name)
    require(len(lines)==3 and lines[0]=='sdks:' and lines[1].startswith('  dart: ') and lines[2].startswith('  flutter: ')
            and hosted and sdk,'Unexpected or incomplete pub SDK lock')
    return hosted,sorted(sdk)


def observe_pub(cache,lock):
    require(not any((cache/n).exists() or (cache/n).is_symlink() for n in ('credentials.json','pub-credentials.json')),'Dedicated Pub cache cannot contain credential config')
    hosted,sdk=parse_pub_lock(lock);rows={};total=0;count=0
    for name,entry in sorted(hosted.items()):
        key=name+'-'+entry['version']
        pkg=no_links(cache,cache/'hosted/pub.dev'/key,directory=True)
        sidecar=no_links(cache,cache/'hosted-hashes/pub.dev'/(key+'.sha256'))
        require(sidecar.stat().st_size<=128 and sidecar.read_text().strip()==entry['archive_sha256'],'Locked Pub archive hash sidecar differs')
        tree=bounded_tree(pkg,limit=MAX_PUB-total)
        total+=tree['bytes'];count+=tree['files'];require(count<=MAX_FILES,'Pub cache member count exceeds bound')
        rows[name]={**entry,**tree}
    return {'locked_package_count':len(rows),'sdk_packages':sdk,'package_trees':rows,'bytes':total,
            'archive_sidecars_verified':True,'archive_content_provenance_verified':False}


def observe_gradle(cache):
    # Public artifact coordinate tree only. Do not read gradle.properties,
    # init scripts, credentials, arbitrary metadata contents or global cache.
    require(not any((cache/n).exists() or (cache/n).is_symlink() for n in ('gradle.properties','init.gradle','init.gradle.kts','init.d','credentials.json')),'Dedicated Gradle cache cannot contain private or init configuration')
    modules=no_links(cache,cache/'caches/modules-2',directory=True)
    artifacts=no_links(cache,modules/'files-2.1',directory=True)
    metadata=[p for p in modules.iterdir() if re.fullmatch(r'metadata-[0-9.]+',p.name)]
    require(metadata and all(not p.is_symlink() and p.is_dir() for p in metadata),'Expected offline resolver metadata directory')
    rows=[];total=0;seen=set()
    for path in walk_members(artifacts):
        parts=path.relative_to(artifacts).parts
        require(len(parts)==5 and all(COORD.fullmatch(p) for p in (*parts[:3],parts[4]))
                and not any(p in ('.','..') for p in parts) and HEX40.fullmatch(parts[3])
                and not re.search(r'(?i)snapshot|latest',parts[2]),'Unexpected or mutable Gradle artifact coordinate')
        require(len(rows)<MAX_FILES,'Gradle artifact count exceeds bound')
        identity=(*parts[:3],parts[4]);require(identity not in seen,'Repeated Maven artifact identity in dedicated cache');seen.add(identity)
        row=file_row(path);require(row['sha1']==parts[3],'Gradle content-addressed artifact SHA1 path differs')
        total+=row['bytes'];require(total<=MAX_GRADLE,'Gradle artifact bytes exceed bound')
        rows.append({'coordinate':'/'.join(parts[:3]),'file':parts[4],**row})
    require(rows,'No actual Gradle Maven artifact cache')
    return {'artifact_count':len(rows),'bytes':total,'artifact_manifest_sha256':sha(canonical(rows)),
            'artifacts':rows,'metadata_directory_names':sorted(p.name for p in metadata),
            'metadata_complete_verified':False,'dependency_resolution_verified':False,'public_artifact_provenance_verified':False}


def pinned_git(path,revision):
    require(subprocess.check_output(['git','--no-replace-objects','-C',str(path),'rev-parse','HEAD'],text=True).strip()==revision,
            'Pinned public tool source differs')
    require(not subprocess.check_output(['git','--no-replace-objects','-C',str(path),'status','--porcelain','--untracked-files=no']),
            'Pinned public tool source is dirty')
    return revision


def props(root,path,expected):
    raw=no_links(root,path).read_bytes();require(0<len(raw)<=64<<10,'Unexpected source properties')
    for key,value in expected.items():
        require(re.findall(r'(?m)^'+re.escape(key)+r'\s*=\s*([^\r\n]+)$',raw.decode())==[value],'Pinned SDK package revision differs')
    return sha(raw)


def tool_inputs(root):
    gradle_zip=no_links(root,root/'gradle/gradle-9.5.0-all.zip')
    wrapper=gate.locale.read_regular(ROOT,'android/gradle/wrapper/gradle-wrapper.properties',64<<10)
    expected=re.findall(rb'(?m)^distributionSha256Sum=([a-f0-9]{64})$',wrapper)
    require(len(expected)==1 and b'distributionUrl=https\\://services.gradle.org/distributions/gradle-9.5.0-all.zip' in wrapper
            and file_row(gradle_zip)['sha256']==expected[0].decode(),'Exact Gradle distribution archive differs')
    flutter=no_links(root,root/'flutter',directory=True)
    pm=no_links(root,root/'projectm',directory=True)
    ev=no_links(root,pm/'vendor/projectm-eval',directory=True)
    sdk=no_links(root,root/'android-sdk',directory=True)
    selected={}
    for member in TOOL_MEMBERS:
        # NDK clang may be a legitimate symlink to its versioned compiler;
        # use its exact in-root regular target and observe the target bytes.
        p=sdk/member
        if member.endswith('/clang') and p.is_symlink():
            target=p.resolve(strict=True);require(target.is_relative_to(sdk),'Redirected NDK compiler target')
            p=target
        selected[member]=file_row(no_links(root,p))['sha256']
    jdk_release=gate.locale.read_regular(root,'jdk/release',64<<10)
    require(re.search(rb'(?m)^JAVA_VERSION="21(?:[.\-][^"\r\n]+)?"$',jdk_release),'Expected pinned JDK 21 family')
    return {'flutter_source':pinned_git(flutter,FLUTTER),'projectm_source':pinned_git(pm,PROJECTM),'projectm_eval_source':pinned_git(ev,EVAL),
            'gradle_distribution_sha256':expected[0].decode(),
            'gradle_executable_sha256':file_row(no_links(root,root/'gradle/gradle-9.5.0/bin/gradle'))['sha256'],
            'jdk_release_sha256':sha(jdk_release),
            'jdk_java_sha256':file_row(no_links(root,root/'jdk/bin/java'))['sha256'],
            'sdk_properties':{
                'platform36':props(root,sdk/'platforms/android-36/source.properties',{'AndroidVersion.ApiLevel':'36'}),
                'build_tools':props(root,sdk/'build-tools/36.0.0/source.properties',{'Pkg.Revision':'36.0.0'}),
                'ndk':props(root,sdk/'ndk/27.1.12297006/source.properties',{'Pkg.Revision':'27.1.12297006'}),
                'cmake':props(root,sdk/'cmake/3.22.1/source.properties',{'Pkg.Revision':'3.22.1'})},
            'selected_tool_sha256':selected,'full_toolchain_artifact_provenance_verified':False}


def held_flags():
    return {'admitted':False,'publication_authorized':False,'independent_builder_provenance_verified':False,
            'offline_build_verified':False,'developer_signature_verified':False,'gradle_dependency_lock_verified':False}


def observe(source,version,build,frozen_sha,builder):
    synthetic.held_host_environment(os.environ)
    root=CANONICAL_ROOT
    require(ROOT==root/'source' and root.resolve(strict=True)==root,'Expected exact canonical independent builder workspace')
    dirs=PATHS
    require(all(os.environ.get(k)==str(root/v) for k,v in dirs.items()),'Canonical tool/cache paths differ')
    require(not (root/'work').exists() and not (root/'work').is_symlink(),'Expected fresh canonical offline build destination')
    gate.clean_source(source);_,policy=gate.policy(ROOT)
    require(policy['apksigcopier_tool'] is None,'Production tool pin must remain held')
    require(re.fullmatch(r'0\.1\.0-alpha\.[1-9][0-9]{0,8}',version) and 0<build<=999999999 and HEX64.fullmatch(frozen_sha),'Expected exact held version/frozen SHA')
    frozen=gate.locale.read_regular(root,'frozen/CHANGELOG.md',gate.notes.LIMIT)
    require(sha(frozen)==frozen_sha,'Independently frozen notes differ')
    notes=gate.notes.expected_packs(ROOT,frozen,version,frozen_sha)
    locale=gate.locale.receipt(gate.locale.load_pins(),'fdroid',source,version,build)
    gate.locale.verified_bytes(ROOT,locale['english'])
    gate.locale.verified_bytes(no_links(root,root/'locale',directory=True),locale['localized'])
    lock=gate.locale.read_regular(ROOT,'pubspec.lock',512<<10)
    epoch=subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),'show','-s','--format=%ct',source],text=True).strip()
    require(epoch.isdecimal(),'Expected exact source epoch')
    paths=SOURCE_PATHS
    inputs={'canonical_root':str(root),'canonical_paths':dirs,'source_date_epoch':epoch,'source':source,
            'version_name':version,'version_code':build,'source_inputs':{p:sha(gate.locale.read_regular(ROOT,p,512<<10)) for p in paths},
            'frozen_notes_sha256':frozen_sha,'localized_note_sha256':{p:sha(raw) for p,raw in sorted(notes.items())},
            'locale_receipt_sha256':sha(gate.locale.encode(locale)),
            'pub':observe_pub(no_links(root,root/'pub-cache',directory=True),lock),
            'gradle':observe_gradle(no_links(root,root/'gradle-home',directory=True)),
            'tools':tool_inputs(root)}
    validate_inputs(inputs,source)
    return {'schema':1,'scope':SCOPE,'builder_label':builder,'inputs':inputs,'input_manifest_sha256':sha(canonical(inputs)),**held_flags()}


def validate_inputs(inputs,source):
    require(set(inputs)=={'canonical_root','canonical_paths','source_date_epoch','source','version_name','version_code',
            'source_inputs','frozen_notes_sha256','localized_note_sha256','locale_receipt_sha256','pub','gradle','tools'}
            and inputs['canonical_root']==str(CANONICAL_ROOT) and inputs['canonical_paths']==PATHS
            and inputs['source']==source and inputs['source_date_epoch'].isdecimal()
            and re.fullmatch(r'0\.1\.0-alpha\.[1-9][0-9]{0,8}',inputs['version_name'])
            and type(inputs['version_code']) is int and 0<inputs['version_code']<=999999999,
            'Unexpected canonical input observation')
    expected_sources={p:sha(gate.locale.read_regular(ROOT,p,512<<10)) for p in SOURCE_PATHS}
    epoch=subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),'show','-s','--format=%ct',source],text=True).strip()
    locale=gate.locale.receipt(gate.locale.load_pins(),'fdroid',source,inputs['version_name'],inputs['version_code'])
    require(inputs['source_inputs']==expected_sources and inputs['source_date_epoch']==epoch and HEX64.fullmatch(inputs['frozen_notes_sha256'])
            and inputs['locale_receipt_sha256']==sha(gate.locale.encode(locale))
            and set(inputs['localized_note_sha256'])==set(gate.notes.sync.PACK_PATHS.values()) and all(HEX64.fullmatch(h) for h in inputs['localized_note_sha256'].values()),
            'Source/notes input observation differs')
    lock=gate.locale.read_regular(ROOT,'pubspec.lock',512<<10)
    hosted,sdk=parse_pub_lock(lock);p=inputs['pub']
    require(set(p)=={'locked_package_count','sdk_packages','package_trees','bytes','archive_sidecars_verified','archive_content_provenance_verified'}
            and p['locked_package_count']==len(hosted) and p['sdk_packages']==sdk and set(p['package_trees'])==set(hosted)
            and p['archive_sidecars_verified'] is True and p['archive_content_provenance_verified'] is False,
            'Incomplete locked Pub input observation')
    for name,row in p['package_trees'].items():
        require(set(row)=={'version','archive_sha256','files','bytes','tree_sha256'} and
                {k:row[k] for k in ('version','archive_sha256')}==hosted[name] and
                type(row['files']) is int and 0<row['files']<=MAX_FILES and type(row['bytes']) is int and 0<=row['bytes']<=MAX_PUB
                and HEX64.fullmatch(row['tree_sha256']),'Invalid locked package tree observation')
    require(p['bytes']==sum(r['bytes'] for r in p['package_trees'].values())<=MAX_PUB
            and sum(r['files'] for r in p['package_trees'].values())<=MAX_FILES,'Pub observation totals differ')
    g=inputs['gradle'];rows=g['artifacts']
    require(set(g)=={'artifact_count','bytes','artifact_manifest_sha256','artifacts','metadata_directory_names','metadata_complete_verified',
                     'dependency_resolution_verified','public_artifact_provenance_verified'}
            and 0<g['artifact_count']==len(rows)<=MAX_FILES and g['artifact_manifest_sha256']==sha(canonical(rows))
            and g['metadata_directory_names'] and g['metadata_directory_names']==sorted(set(g['metadata_directory_names']))
            and all(re.fullmatch(r'metadata-[0-9.]+',n) for n in g['metadata_directory_names'])
            and all(g[k] is False for k in ('metadata_complete_verified','dependency_resolution_verified','public_artifact_provenance_verified')),
            'Incomplete Gradle artifact observation')
    seen=set()
    for row in rows:
        parts=row['coordinate'].split('/')
        require(set(row)=={'coordinate','file','bytes','sha256','sha1','executable_bits'} and len(parts)==3
                and all(COORD.fullmatch(x) and x not in ('.','..') for x in (*parts,row['file']))
                and not re.search(r'(?i)snapshot|latest',parts[2]) and HEX64.fullmatch(row['sha256']) and HEX40.fullmatch(row['sha1'])
                and type(row['bytes']) is int and 0<=row['bytes']<=MAX_FILE and type(row['executable_bits']) is int and row['executable_bits'] in (0,1,8,9,64,65,72,73),
                'Invalid Gradle artifact observation')
        identity=(row['coordinate'],row['file']);require(identity not in seen,'Repeated Gradle observation identity');seen.add(identity)
    require(g['bytes']==sum(r['bytes'] for r in rows)<=MAX_GRADLE,'Gradle observation totals differ')
    t=inputs['tools']
    wrapper=gate.locale.read_regular(ROOT,'android/gradle/wrapper/gradle-wrapper.properties',64<<10)
    dist=re.findall(rb'(?m)^distributionSha256Sum=([a-f0-9]{64})$',wrapper)
    require(len(dist)==1 and t['gradle_distribution_sha256']==dist[0].decode(),'Observed Gradle distribution differs from exact source pin')
    require(set(t)=={'flutter_source','projectm_source','projectm_eval_source','gradle_distribution_sha256','gradle_executable_sha256',
            'jdk_release_sha256','jdk_java_sha256','sdk_properties','selected_tool_sha256','full_toolchain_artifact_provenance_verified'}
            and t['flutter_source']==FLUTTER and t['projectm_source']==PROJECTM and t['projectm_eval_source']==EVAL
            and t['full_toolchain_artifact_provenance_verified'] is False
            and all(HEX64.fullmatch(t[k]) for k in ('gradle_distribution_sha256','gradle_executable_sha256','jdk_release_sha256','jdk_java_sha256'))
            and set(t['sdk_properties'])=={'platform36','build_tools','ndk','cmake'}
            and all(HEX64.fullmatch(x) for x in t['sdk_properties'].values())
            and set(t['selected_tool_sha256'])==set(TOOL_MEMBERS) and all(HEX64.fullmatch(x) for x in t['selected_tool_sha256'].values()),
            'Incomplete pinned tool observation')


def compare(a,b,source):
    for row,label in ((a,'a'),(b,'b')):
        require(set(row)=={'schema','scope','builder_label','inputs','input_manifest_sha256',*held_flags()}
                and row['schema']==1 and row['scope']==SCOPE and row['builder_label']==label
                and row['inputs']['source']==source and row['input_manifest_sha256']==sha(canonical(row['inputs']))
                and all(row[k] is False for k in held_flags()),'Input observation identity or held claims differ')
        validate_inputs(row['inputs'],source)
    require(a['inputs']==b['inputs'],'Observed canonical source/cache/tool/notes manifests differ')
    return {'schema':1,'scope':SCOPE,'source':source,'input_manifest_sha256':a['input_manifest_sha256'],
            'observed_input_manifests_equal':True,**held_flags()}


def read_receipt(path):
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=MAX_RECEIPT,'Expected bounded offline input observation')
    return json.loads(path.read_bytes(),object_pairs_hook=gate.unique)


def write_receipt(path,row):
    raw=canonical(row);require(len(raw)<=MAX_RECEIPT,'Offline input manifest exceeds bound')
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
    with os.fdopen(fd,'wb') as f:f.write(raw)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--held-input-preflight',required=True,action='store_true')
    p.add_argument('--source',required=True);p.add_argument('--receipt',required=True,type=Path)
    sub=p.add_subparsers(dest='mode',required=True)
    o=sub.add_parser('observe');o.add_argument('--builder',choices=('a','b'),required=True);o.add_argument('--version',required=True)
    o.add_argument('--build',type=int,required=True);o.add_argument('--frozen-sha256',required=True)
    c=sub.add_parser('compare');c.add_argument('--builder-a',required=True,type=Path);c.add_argument('--builder-b',required=True,type=Path)
    a=p.parse_args()
    try:
        synthetic.held_host_environment(os.environ)
        runner=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
        require(a.receipt.parent.resolve(strict=True).is_relative_to(runner) and a.receipt.parent.absolute()==a.receipt.parent.resolve(strict=True),
                'Expected owner-held disposable receipt destination')
        if a.mode=='observe':row=observe(a.source,a.version,a.build,a.frozen_sha256,a.builder)
        else:
            gate.clean_source(a.source);_,policy=gate.policy(ROOT)
            require(policy['apksigcopier_tool'] is None,'Production tool pin must remain held')
            left=synthetic.private_local(a.builder_a,runner);right=synthetic.private_local(a.builder_b,runner)
            require(not os.path.samefile(left,right),'Separate actual input observations required')
            row=compare(read_receipt(left),read_receipt(right),a.source)
        write_receipt(a.receipt,row)
    except (ValueError,OSError,KeyError,TypeError,AttributeError,subprocess.SubprocessError):p.error('Held offline input preflight failed; no build or admission.')
    print('Held offline input observation only; independent provenance, offline build completeness and publication unverified.')


if __name__=='__main__':main()
