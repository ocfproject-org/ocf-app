#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Dormant protected ordinary desktop Guided production admission.

Never grants admission from a caller-provided digest, proof marker, receipt
fields alone, or local fixture. Trust configuration deliberately absent.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CHANNELS = {'github-linux-deb': ('linux', {'deb'}),
            'github-windows-preview': ('windows', {'zip', 'setup'})}
# Set only in a separately reviewed source change after protected release
# controller key custody and trusted verifier provisioning are adopted. Receipt
# is EXTERNAL and signed over its exact source SHA: no self-referential Git SHA.
PROTECTED_RELEASE_PUBLIC_KEY_PEM = None
PROTECTED_OPENSSL_SHA256 = {}
# Catalog-byte evidence is NOT signature trust. Keep held until a trusted
# independently reviewed windows-sdk diagnostic supplies the exact receipt.
REVIEWED_WINDOWS_SDK_SIGNATURE_RECEIPT_SHA256 = None
WEBVIEW2_SHA256 = 'ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74'
WEBVIEW2_VERSION = '1.0.2903.40'
EVIDENCE = {'native_source_proof', 'actual_package_proof', 'physical_runtime',
            'security_review', 'wake_lifecycle', 'update_rollback', 'recipient_source_rebuild',
            'license_notice_review', 'owner_release_review', 'native_dependencies'}
SCENES = {'stillwater':'stillwater.html','stillwater-light-box':'light-box.html',
          'stillwater-paths':'paths.html'}
PROOF_DECL = b'  let offlineProof="not-started";\n'
PROOF_START = b'        // One immutable synthetic, reserved invalid origin; no caller-supplied URI.\n'
PROOF_END = b"        if(method==='proofOfflineResult')return p===null?offlineProof:null;\n"
HEX64 = re.compile(r'[0-9a-f]{64}')
REV = re.compile(r'[0-9a-f]{40}')
VERSION = re.compile(r'\d+\.\d+\.\d+(?:-[a-z]+\.\d+)?')
MAX_RECEIPT = 128 << 10
SOURCE_MANIFEST = ".ocf-guided-production-source.json"
MAX_SOURCE_MANIFEST = 8 << 20

def require(ok, msg):
    if not ok:
        raise ValueError(msg)

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def canonical(obj):
    return (json.dumps(obj,sort_keys=True,separators=(',',':'),ensure_ascii=True,allow_nan=False)+'\n').encode()

def links(p):
    return p.is_symlink() or getattr(os.path,'isjunction',lambda _:False)(p)

def bounded(p, limit):
    require(not links(p) and p.is_file() and 0<p.stat().st_size<=limit,'expected bounded regular admission member')
    return p.read_bytes()

def hash_file(p):
    require(not links(p) and p.is_file(),'expected regular package artifact')
    h=hashlib.sha256()
    with p.open('rb') as stream:
        for b in iter(lambda:stream.read(1<<20),b''): h.update(b)
    return h.hexdigest()

def production_bridge(raw):
    # Preserve original reviewed proof bridge unchanged. Strip exactly the two
    # fixed proof-only fragments in the separately staged production bridge.
    require(raw.count(PROOF_DECL)==1 and raw.count(PROOF_START)==1 and raw.count(PROOF_END)==1,
            'review proof-only bridge boundaries before production')
    a=raw.index(PROOF_START);b=raw.index(PROOF_END,a)+len(PROOF_END)
    fragment=raw[a:b]
    require(fragment.count(b'proofOfflineStart')==1 and fragment.count(b'proofOfflineResult')==1
            and b'https://guided.ocf.invalid/proof-denied' in fragment,'proof-only bridge fragment changed')
    result=(raw[:a]+raw[b:]).replace(PROOF_DECL,b'',1)
    require(not any(x in result for x in (b'proofOffline',b'offlineProof',b'proof-denied')),
            'production bridge contains proof-only diagnostic')
    return result

def base_files(root):
    result={}
    for scene,target in SCENES.items():
        result[target]=digest(bounded(root/'android/app/src/stillwater/assets'/scene/'index.html',12<<20))
        for name in ('INTEGRATION.md','runtime-receipt.json'):
            rel=f'notices/{scene}/{name}'
            result[rel]=digest(bounded(root/'docs/third-party'/scene/name,1<<20))
    for scene in ('stillwater-light-box','stillwater-paths'):
        for name in ('OFL-Cormorant.txt','OFL-DM-Sans.txt'):
            rel=f'notices/{scene}/{name}'
            result[rel]=digest(bounded(root/'docs/third-party'/scene/name,1<<20))
    result['protocol.js']=digest(production_bridge(bounded(root/'native/guided_desktop/protocol.js',128<<10)))
    return result

def validate_schema(record, channel, source, version, build):
    require(channel in CHANNELS and REV.fullmatch(source) and VERSION.fullmatch(version)
            and re.fullmatch(r'[1-9][0-9]{0,4}',build),'invalid exact release target')
    platform,roles=CHANNELS[channel]
    require(set(record)=={'schema','kind','distribution_authorized','source','channel','platform','version','build',
            'locale_receipt_sha256','frozen_changelog_sha256','staged_source_manifest_sha256','evidence','runtime_files','artifacts','sdk'},
            'unexpected admission schema fields')
    require(record['schema']==1 and record['kind']=='ocf-desktop-guided-protected-production'
            and record['distribution_authorized'] is True and
            (record['source'],record['channel'],record['platform'],record['version'],record['build'])
            ==(source,channel,platform,version,build),'admission not bound to exact normal distribution target')
    for k in ('locale_receipt_sha256','frozen_changelog_sha256','staged_source_manifest_sha256'):
        require(isinstance(record[k],str) and HEX64.fullmatch(record[k]),'missing exact locale/history evidence')
    for field,keys in [('evidence',EVIDENCE),('artifacts',roles)]:
        require(isinstance(record[field],dict) and set(record[field])==keys
                and all(isinstance(x,str) and HEX64.fullmatch(x) for x in record[field].values()),
                'missing independently reviewed exact evidence/artifact identity')
    require(isinstance(record['runtime_files'],dict) and 0<len(record['runtime_files'])<32 and
            all(isinstance(x,str) and HEX64.fullmatch(x) for x in record['runtime_files'].values()),
            'invalid runtime file identity')
    if platform=='windows':
        sdk=record['sdk'];require(isinstance(sdk,dict) and set(sdk)=={'package','version','archive_sha256','signature_receipt_sha256'}
              and sdk['package']=='Microsoft.Web.WebView2' and sdk['version']==WEBVIEW2_VERSION
              and sdk['archive_sha256']==WEBVIEW2_SHA256 and isinstance(sdk['signature_receipt_sha256'],str)
              and HEX64.fullmatch(sdk['signature_receipt_sha256']),'Windows SDK signature evidence missing')
    else:
        require(record['sdk'] is None,'Linux must not consume Windows SDK material')
    return platform

# Candidate preparation is not distribution admission. This separate contract
# removes the impossible requirement to know package digests before compilation.
# Existing production authorize()/main() remain unchanged and fail closed until
# the reviewed protected workflow supplies and verifies both stages.
BUILD_EVIDENCE=frozenset({'native_source_proof','security_review','wake_lifecycle',
    'license_notice_review','native_dependencies'})
FINAL_EVIDENCE=EVIDENCE-BUILD_EVIDENCE


def validate_build_review(record,channel,source,version,build):
    """Pure schema validation of source-only inputs; no authorization to build or publish."""
    require(isinstance(record,dict) and set(record)=={'schema','kind','distribution_authorized','source','channel','platform','version','build','locale_receipt_sha256','frozen_changelog_sha256','staged_source_manifest_sha256','evidence','runtime_files','sdk'},'unexpected prebuild review fields')
    require(type(record['schema']) is int and record['schema']==1 and record['kind']=='ocf-desktop-guided-build-review' and record['distribution_authorized'] is False,'prebuild must never authorize distribution')
    # Exact source checks are repeated without claiming future proofs.
    require(channel in CHANNELS,'invalid prebuild channel')
    platform,roles=CHANNELS[channel]
    require((record['source'],record['channel'],record['platform'],record['version'],record['build'])==(source,channel,platform,version,build) and REV.fullmatch(source) and VERSION.fullmatch(version) and re.fullmatch(r'[1-9][0-9]{0,4}',build),'prebuild exact target differs')
    for key in ('locale_receipt_sha256','frozen_changelog_sha256','staged_source_manifest_sha256'):
        require(isinstance(record[key],str) and HEX64.fullmatch(record[key]),'prebuild source receipt absent')
    for field,keys in [('evidence',BUILD_EVIDENCE)]:
        require(isinstance(record[field],dict) and set(record[field])==keys and all(isinstance(x,str) and HEX64.fullmatch(x) for x in record[field].values()),'prebuild evidence absent')
    require(isinstance(record['runtime_files'],dict) and 0<len(record['runtime_files'])<32 and all(isinstance(x,str) and HEX64.fullmatch(x) for x in record['runtime_files'].values()),'invalid prebuild runtime files')
    if platform=='windows':
        sdk=record['sdk'];require(isinstance(sdk,dict) and set(sdk)=={'package','version','archive_sha256','signature_receipt_sha256'} and sdk['package']=='Microsoft.Web.WebView2' and sdk['version']==WEBVIEW2_VERSION and sdk['archive_sha256']==WEBVIEW2_SHA256 and isinstance(sdk['signature_receipt_sha256'],str) and HEX64.fullmatch(sdk['signature_receipt_sha256']),'Windows SDK evidence absent')
    else:require(record['sdk'] is None,'Linux must not consume Windows SDK material')
    return platform


def validate_delivery_review(record,build_review,artifacts):
    """Pure exact post-build binding. Authentic protected provenance remains required externally."""
    require(isinstance(record,dict) and set(record)=={'schema','kind','distribution_authorized','build_review_sha256','evidence','artifacts'},'unexpected delivery review fields')
    require(type(record['schema']) is int and record['schema']==1 and record['kind']=='ocf-desktop-guided-delivery-review' and record['distribution_authorized'] is True,'delivery not explicitly authorized')
    channel=build_review['channel'];validate_build_review(build_review,channel,build_review['source'],build_review['version'],build_review['build'])
    require(record['build_review_sha256']==digest(canonical(build_review)),'delivery is not bound to the exact build review')
    require(isinstance(record['evidence'],dict) and set(record['evidence'])==FINAL_EVIDENCE and all(isinstance(x,str) and HEX64.fullmatch(x) for x in record['evidence'].values()),'post-build evidence incomplete')
    _,roles=CHANNELS[channel]
    require(isinstance(artifacts,dict) and set(artifacts)==roles and isinstance(record['artifacts'],dict) and set(record['artifacts'])==roles,'exact final artifact roles missing')
    for role,path in artifacts.items():
        require(isinstance(record['artifacts'][role],str) and HEX64.fullmatch(record['artifacts'][role]) and hash_file(path)==record['artifacts'][role],'final artifact bytes differ from reviewed candidate')
    return digest(canonical(record))


def candidate_summary(record):
    """Mark build-only evidence explicitly; never an installer acceptance."""
    validate_build_review(record,record['channel'],record['source'],record['version'],record['build'])
    return canonical({'schema':1,'kind':'ocf-guided-candidate-bundle',
                      'distribution_authorized':False,'source':record['source'],
                      'platform':record['platform'],'channel':record['channel'],
                      'version':record['version'],'build':record['build'],
                      'build_review_sha256':digest(canonical(record)),
                      'runtime_files':record['runtime_files']})


def stage_reviewed_candidate(root,record,destination):
    """Prepare production-equivalent bytes for an isolated candidate build.

    Caller still has to authenticate the reviewed source and external evidence.
    This primitive never authorizes a release and does not alter production
    admission, signing, or the public package route.
    """
    wanted=base_files(root)
    if record['platform']=='windows':
        for key in ('notices/webview2/LICENSE.webview2.txt','notices/webview2/source-receipt.json'):
            require(key in record['runtime_files'],'missing SDK attribution')
            wanted[key]=record['runtime_files'][key]
    require(record['runtime_files']==wanted,'reviewed candidate asset bytes differ')
    staged={'protocol.js':production_bridge(bounded(root/'native/guided_desktop/protocol.js',128<<10)),
            'admission-summary.json':candidate_summary(record)}
    require(destination.parent.is_dir() and not links(destination.parent),'invalid candidate stage parent')
    if destination.exists() or links(destination):
        require(destination.is_dir() and not links(destination) and
                {p.name for p in destination.iterdir()}==set(staged),'stale candidate stage')
        for name,data in staged.items():require(bounded(destination/name,MAX_RECEIPT)==data,'candidate stage bytes differ')
    else:
        with tempfile.TemporaryDirectory(prefix='.ocf-guided-candidate-',dir=destination.parent) as tmp:
            stage=Path(tmp)/'stage';stage.mkdir()
            for name,data in staged.items():
                with (stage/name).open('xb') as stream:stream.write(data)
            stage.rename(destination)
    return digest(staged['admission-summary.json'])


def read_candidate_review(root,channel,source,version,build,record_path,*,prebuild):
    """Bind the staged ordinary source to a candidate review, never delivery."""
    raw=bounded(record_path,MAX_RECEIPT);record=json.loads(raw,object_pairs_hook=unique)
    require(raw==canonical(record),'candidate build review must be canonical')
    platform=validate_build_review(record,channel,source,version,build)
    require(os.environ.get('OCF_DESKTOP_LOCALE_PAYLOAD')=='1' and
            os.environ.get('OCF_FROZEN_CHANGELOG_SHA256')==record['frozen_changelog_sha256'] and
            hash_file(root/'CHANGELOG.md')==record['frozen_changelog_sha256'] and
            hash_file(root/'assets/locale-package/receipt.json')==record['locale_receipt_sha256'],
            'candidate staged locale/frozen notes differ')
    if platform=='windows':
        sdk=os.environ.get('OCF_GUIDED_WEBVIEW2_NUPKG')
        require(sdk and os.environ.get('OCF_GUIDED_WEBVIEW2_NUPKG_SHA256')==WEBVIEW2_SHA256 and
                hash_file(Path(sdk))==WEBVIEW2_SHA256,'candidate SDK archive differs')
    verify_source_manifest(root,record['staged_source_manifest_sha256'],prebuild)
    return record


def unique(pairs):
    result={}
    for k,v in pairs:
        require(k not in result,'duplicate signed receipt key')
        result[k]=v
    return result

def verify_signature(raw, sig, platform):
    require(PROTECTED_RELEASE_PUBLIC_KEY_PEM is not None and platform in PROTECTED_OPENSSL_SHA256,
            'HELD: no protected release controller trust configured for guided production')
    verifier=shutil.which('openssl')
    require(verifier and hash_file(Path(verifier).resolve(strict=True))==PROTECTED_OPENSSL_SHA256[platform],
            'independently pinned trusted release signature verifier unavailable')
    with tempfile.TemporaryDirectory(prefix='ocf-guided-admission-') as t:
        t=Path(t)
        (t/'controller.pem').write_bytes(PROTECTED_RELEASE_PUBLIC_KEY_PEM)
        (t/'record.json').write_bytes(raw);(t/'record.sig').write_bytes(sig)
        subprocess.run([verifier,'pkeyutl','-verify','-pubin','-rawin','-inkey',str(t/'controller.pem'),
                        '-in',str(t/'record.json'),'-sigfile',str(t/'record.sig')],
                       check=True,timeout=30,capture_output=True)

def safe_relative(name):
    require(isinstance(name,str) and name and '\\' not in name and ':' not in name
            and '\x00' not in name, 'invalid staged source member')
    p=PurePosixPath(name)
    require(not p.is_absolute() and str(p)==name and '..' not in p.parts
            and name!=SOURCE_MANIFEST,'unsafe staged source member')
    return p

def source_manifest(root):
    # Exact staged Git archive + locale/history overlays, BEFORE Flutter
    # produces tool/build files. The controller independently signs this
    # canonical inventory digest, not a caller's assertion of a commit.
    require(root.is_dir() and not links(root) and not (root/'.git').exists()
            and not (root/SOURCE_MANIFEST).exists(),'expected fresh staged source archive')
    for forbidden in ('build','.dart_tool','.flutter-plugins-dependencies'):
        require(not (root/forbidden).exists() and not links(root/forbidden),
                'production needs clean prebuild source archive')
    files={};folded=set();total=0
    for path in root.rglob('*'):
        require(not links(path),'unexpected staged source link')
        if path.is_dir(): continue
        require(path.is_file(),'unexpected staged source file type')
        name=path.relative_to(root).as_posix();safe_relative(name)
        require(name.casefold() not in folded,'duplicate staged source file identity')
        folded.add(name.casefold())
        size=path.stat().st_size;total+=size
        require(len(files)<50000 and size<=256<<20 and total<=2<<30,'staged source inventory exceeds bounds')
        files[name]=hash_file(path)
    raw=canonical({'schema':1,'files':files})
    require(0<len(raw)<=MAX_SOURCE_MANIFEST,'staged source inventory exceeds bounds')
    return raw

def verify_source_manifest(root,expected,prebuild):
    path=root/SOURCE_MANIFEST
    if prebuild:
        raw=source_manifest(root)
        require(digest(raw)==expected,'exact staged source inventory differs from protected admission')
        with path.open('xb') as stream: stream.write(raw)
        return
    raw=bounded(path,MAX_SOURCE_MANIFEST)
    require(digest(raw)==expected,'protected prebuild source inventory missing or differs')
    manifest=json.loads(raw,object_pairs_hook=unique)
    require(raw==canonical(manifest) and set(manifest)=={'schema','files'} and manifest['schema']==1
            and isinstance(manifest['files'],dict) and 0<len(manifest['files'])<=50000,'invalid staged source inventory')
    for name,wanted in manifest['files'].items():
        rel=safe_relative(name)
        p=root
        for part in rel.parts:
            p=p/part
            require(not links(p),'linked staged source changed after prebuild')
        require(isinstance(wanted,str) and HEX64.fullmatch(wanted) and hash_file(p)==wanted,
                'protected staged source member changed after prebuild')

def authorize(root,channel,source,version,build,record_path,sig_path,staged):
    raw=bounded(record_path,MAX_RECEIPT);sig=bounded(sig_path,4096)
    record=json.loads(raw,object_pairs_hook=unique)
    require(raw==canonical(record),'signed admission must use exact canonical JSON')
    platform=validate_schema(record,channel,source,version,build)
    verify_signature(raw,sig,platform)
    if platform=='windows':
        require(REVIEWED_WINDOWS_SDK_SIGNATURE_RECEIPT_SHA256 is not None and
                record['sdk']['signature_receipt_sha256']==REVIEWED_WINDOWS_SDK_SIGNATURE_RECEIPT_SHA256,
                'HELD: trusted Windows SDK signature evidence not admitted')
    expected=base_files(root)
    if platform=='windows':
        for k in ('notices/webview2/LICENSE.webview2.txt','notices/webview2/source-receipt.json'):
            require(k in record['runtime_files'],'missing exact SDK staged attribution')
            expected[k]=record['runtime_files'][k]
    require(record['runtime_files']==expected,'production assets/bridge/notice bytes differ')
    if staged:
        require(os.environ.get('OCF_DESKTOP_LOCALE_PAYLOAD')=='1'
                and os.environ.get('OCF_FROZEN_CHANGELOG_SHA256')==record['frozen_changelog_sha256']
                and hash_file(root/'CHANGELOG.md')==record['frozen_changelog_sha256']
                and hash_file(root/'assets/locale-package/receipt.json')==record['locale_receipt_sha256'],
                'staged locale/frozen notes differ from protected admission')
        verify_source_manifest(root,record['staged_source_manifest_sha256'],staged=='prebuild')
        if platform=='windows':
            sdk=os.environ.get('OCF_GUIDED_WEBVIEW2_NUPKG')
            require(sdk and os.environ.get('OCF_GUIDED_WEBVIEW2_NUPKG_SHA256')==WEBVIEW2_SHA256
                    and hash_file(Path(sdk))==WEBVIEW2_SHA256,'supplied WebView2 archive differs')
    return record, digest(raw)

def summary(record,sha):
    return canonical({'schema':1,'kind':'ocf-guided-production-bundle','source':record['source'],
                      'platform':record['platform'],'channel':record['channel'],'version':record['version'],
                      'build':record['build'],'admission_sha256':sha,'runtime_files':record['runtime_files']})

def verify_candidate_bundle(bundle,record):
    validate_build_review(record,record['channel'],record['source'],record['version'],record['build'])
    verify_bundle_bytes(bundle,record,digest(candidate_summary(record)))


def verify_bundle(bundle,record,sha):
    verify_bundle_bytes(bundle,record,digest(summary(record,sha)))


def verify_bundle_bytes(bundle,record,summary_sha):
    folder=bundle/'data/ocf_guided'
    require(folder.is_dir() and not links(folder),'missing actual production guided bundle')
    actual={}
    for p in folder.rglob('*'):
        require(not links(p),'unexpected linked guided bundle member')
        if p.is_file(): actual[p.relative_to(folder).as_posix()]=hash_file(p)
        else: require(p.is_dir(),'unexpected guided payload type')
    expected=dict(record['runtime_files'])
    expected['admission-summary.json']=summary_sha
    require(actual==expected,'exact production bundle guided assets/notices/admission differ')
    exe=bundle/('ocf_preview.exe' if record['platform']=='windows' else 'ocf_preview')
    binary=bounded(exe,128<<20)
    require(b'org.ocfproject.ocf/desktop-guided-native' in binary and b'proofEvidence' not in binary
            and b'proofOfflineStart' not in binary,'production binary host absent or proof diagnostics present')

def ordinary_bundle(bundle,platform):
    # Refuse stale proof/production payloads from normal unmarked packaging.
    require(not (bundle/'data/ocf_guided').exists() and not links(bundle/'data/ocf_guided'),
            'ordinary installer rejects guided marked/stale assets')
    exe=bundle/('ocf_preview.exe' if platform=='windows' else 'ocf_preview')
    require(b'org.ocfproject.ocf/desktop-guided-native' not in bounded(exe,128<<20),
            'ordinary installer rejects marked native desktop host')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('action',choices=['prebuild','stage','bundle','artifact','ordinary','candidate-prebuild','candidate-stage','candidate-bundle'])
    p.add_argument('--root',type=Path,default=ROOT)
    p.add_argument('--channel',required=True,choices=CHANNELS)
    p.add_argument('--bundle',type=Path)
    p.add_argument('--emit-dir',type=Path)
    p.add_argument('--artifact',type=Path)
    p.add_argument('--role',choices=['zip','setup','deb'])
    args=p.parse_args()
    try:
        if args.action=='ordinary':
            ordinary_bundle(args.bundle,CHANNELS[args.channel][0]);return
        source=os.environ['OCF_DESKTOP_LOCALE_REVISION']
        version=os.environ['OCF_DESKTOP_LOCALE_VERSION']
        build=os.environ['OCF_DESKTOP_LOCALE_BUILD']
        if args.action.startswith('candidate-'):
            require(not os.environ.get('OCF_DESKTOP_GUIDED_ADMISSION_RECORD') and
                    not os.environ.get('OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE'),
                    'candidate and production distribution authorization must be separate')
            record=read_candidate_review(args.root,args.channel,source,version,build,
                     Path(os.environ['OCF_DESKTOP_GUIDED_BUILD_REVIEW']),prebuild=args.action=='candidate-prebuild')
            if args.action=='candidate-stage':stage_reviewed_candidate(args.root,record,args.emit_dir)
            elif args.action=='candidate-bundle':verify_candidate_bundle(args.bundle,record)
            print('Exact held candidate inputs; no distribution admission');return
        record,sha=authorize(args.root,args.channel,source,version,build,
                  Path(os.environ['OCF_DESKTOP_GUIDED_ADMISSION_RECORD']),
                  Path(os.environ['OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE']),
                  args.action if args.action in ('prebuild','stage') else None)
        if args.action=='stage':
            args.emit_dir.mkdir(parents=True,exist_ok=True)
            require(not links(args.emit_dir),'linked production stage')
            for name,data in {'protocol.js':production_bridge(bounded(args.root/'native/guided_desktop/protocol.js',128<<10)),
                              'admission-summary.json':summary(record,sha)}.items():
                path=args.emit_dir/name
                if path.exists() or links(path):
                    require(not links(path) and path.is_file() and path.read_bytes()==data,
                            'stale/different production stage; use fresh build tree')
                else:
                    with path.open('xb') as out: out.write(data)
        elif args.action=='bundle':
            verify_bundle(args.bundle,record,sha)
        elif args.action=='artifact':
            require(args.role in record['artifacts'] and hash_file(args.artifact)==record['artifacts'][args.role],
                    'actual final package bytes differ from independently qualified signed artifact')
        print('Exact protected guided production admission checked; no independent release publication authority')
    except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError) as exc:
        raise SystemExit(f'Guided desktop packaging held: {exc}') from exc

if __name__=='__main__':main()
