#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare exact original hosted Preview ABI inputs for local signing only."""
import argparse
import contextlib
import ctypes
import fcntl
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
REPO = 'ocfproject-org/ocf-app'
REPO_ID = 1481042039
WORKFLOW = '.github/workflows/app-release-candidates.yml'
WORKFLOW_ID = 449191347
ARCHES = {'arm64': 'arm64-v8a', 'x64': 'x86_64'}
ARMV7 = {'armv7': 'armeabi-v7a'}
ABI_MAP = {**ARCHES, **ARMV7}
import android_release_abi as android_abi
FIRST_SOURCE = '13bcee90f621c73879d25f3e86388e05e267c689'
HEX = re.compile(r'[a-f0-9]{64}\Z')
SHA = re.compile(r'[a-f0-9]{40}\Z')
TAG = re.compile(r'v0\.1\.0-alpha\.([1-9][0-9]{0,8})\Z')
MAX_ZIP = 512 * 1024 ** 2


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024**2), b''):
            value.update(block)
    return value.hexdigest()


def identity(tag, source, run_id):
    m = TAG.fullmatch(tag)
    require(m and int(m[1]) >= 305 and SHA.fullmatch(source) and type(run_id) is int and run_id > 0,
            'Expected staged ordinary Preview tag, full source and original run ID')
    return tag[1:], 2000 + int(m[1])


def gh(path):
    return json.loads(subprocess.check_output(['gh','api','-H','Cache-Control: no-cache, no-store',f'repos/{REPO}/{path}'], stderr=subprocess.DEVNULL))


def git(*args):
    return subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),*args],text=True).strip()


def frozen_draft_identity(release_id, body_sha256):
    pinned = release_id is not None or body_sha256 is not None
    if pinned:
        require(type(release_id) is int and 0 < release_id < 10**18
                and isinstance(body_sha256, str) and HEX.fullmatch(body_sha256),
                'Both exact frozen draft ID and body digest are required')
    return pinned


def records(tag, source, run_id, read=gh, *, arches=ARCHES,
            frozen_release_id=None, frozen_body_sha256=None, verified_existing_assets=None):
    identity(tag, source, run_id)
    base = f'actions/runs/{run_id}'
    original = read(base + '/attempts/1')
    require(original.get('id') == run_id and original.get('run_attempt') == 1
            and original.get('path') == WORKFLOW and original.get('workflow_id') == WORKFLOW_ID
            and original.get('event') == 'push' and original.get('head_branch') == 'main'
            and original.get('head_sha') == source and original.get('status') == 'completed'
            and original.get('repository', {}).get('id') == REPO_ID
            and original.get('head_repository', {}).get('id') == REPO_ID,
            'Not the exact completed original ordinary main push')
    wanted = {'plan','tag','Freeze the release notes before building', *(
        f'Android unsigned preview-{a} signing input' for a in arches)}
    job_data = read(base + '/attempts/1/jobs?per_page=100')
    rows = job_data['jobs']
    require(job_data['total_count'] == len(rows) <= 100, 'Incomplete original job inventory')
    jobs = {}
    for name in wanted:
        matched = [j for j in rows if j.get('name') == name]
        require(len(matched) == 1, 'Missing or ambiguous original job: ' + name)
        j = matched[0]
        require(j.get('status') == 'completed' and j.get('conclusion') == 'success'
                and j.get('head_sha') == source and j.get('run_id') == run_id and j.get('run_attempt') == 1
                and type(j.get('id')) is int and j['id'] > 0, 'Original required job did not succeed: ' + name)
        jobs[name] = j['id']
    require(len(set(jobs.values())) == len(jobs), 'Repeated job IDs')
    result = read(base + '/artifacts?per_page=100')
    rows = result['artifacts']
    require(result['total_count'] == len(rows) <= 100, 'Incomplete artifact inventory')
    artifacts = {}
    for arch in arches:
        name = f'ocf-github-preview-{arch}-unsigned-{source}-{run_id}-1'
        matches = [a for a in rows if a.get('name') == name]
        require(len(matches) == 1, 'Missing or ambiguous original artifact: ' + arch)
        a = matches[0]
        wf = a.get('workflow_run', {})
        require(a.get('expired') is False and type(a.get('id')) is int and a['id'] > 0
                and type(a.get('size_in_bytes')) is int and 0 < a['size_in_bytes'] <= MAX_ZIP
                and re.fullmatch(r'sha256:[a-f0-9]{64}', a.get('digest',''))
                and (wf.get('id'),wf.get('repository_id'),wf.get('head_repository_id'),wf.get('head_branch'),wf.get('head_sha')) == (run_id,REPO_ID,REPO_ID,'main',source),
                'Wrong original retained artifact identity: ' + arch)
        artifacts[arch] = {k:a[k] for k in ('id','name','size_in_bytes','digest')}
    require(len({a['id'] for a in artifacts.values()}) == len(arches), 'Repeated artifact IDs')
    ref = read(f'git/ref/tags/{tag}')
    pinned = frozen_draft_identity(frozen_release_id, frozen_body_sha256)
    release = read(f'releases/{frozen_release_id}' if pinned else f'releases/tags/{tag}')
    if pinned:
        require(release.get('id') == frozen_release_id and release.get('tag_name') == tag
                and release.get('target_commitish') == source and release.get('draft') is True
                and release.get('prerelease') is True and release.get('published_at') is None
                and isinstance(release.get('assets'),list) and isinstance(release.get('body'), str)
                and hashlib.sha256(release['body'].encode()).hexdigest() == frozen_body_sha256,
                'Frozen draft must be exact and unchanged before preparing Android inputs')
        existing=release['assets']
        if verified_existing_assets is None:
            require(not existing,'Frozen draft must be empty before preparing Android inputs')
        else:
            require(len({row['name'] for row in existing})==len(existing) and all(
                row['name'] in verified_existing_assets and row.get('state')=='uploaded'
                and row.get('digest')==verified_existing_assets[row['name']] for row in existing),
                'Existing draft assets must match the exact independently verified delivery')
    # Replay below independently verifies tag source, canonical published body and frozen notes.
    # Only immutable admission fields: incidental download counts or reactions
    # can legitimately change during a lengthy local verification.
    release = {k:release.get(k) for k in ("id","tag_name","target_commitish","draft","prerelease","published_at","body","assets")}
    release["assets"] = sorted(({k:a.get(k) for k in ("id","name","digest","size","state")} for a in release["assets"]),key=lambda a:a["id"])
    return jobs, artifacts, ref, release


def fetch(path, record):
    with path.open('xb') as dst:
        subprocess.run(['gh','api',f"repos/{REPO}/actions/artifacts/{record['id']}/zip"],stdout=dst,
                       stderr=subprocess.DEVNULL,check=True)


def extract(path, out, record, version, arch):
    require(path.stat().st_size == record['size_in_bytes'] and 'sha256:'+digest(path) == record['digest'],
            'Exact hosted archive digest failed: ' + arch)
    name = f'ocf-preview_{version}_android_{arch}_unsigned.apk'
    expected = {name,'SHA256SUMS.txt','bundled-changelog.md','release-notes.md','eyes-open-native-SHA256SUMS.txt',
                'eyes-open-source-notices.txt','locale-package-receipt.json'}
    out.mkdir(mode=0o700)
    with zipfile.ZipFile(path) as z:
        require(len(z.infolist()) == len(expected) and set(z.namelist()) == expected, 'Unexpected archive membership')
        for item in z.infolist():
            require(not item.is_dir() and stat.S_IFMT(item.external_attr >> 16) in (0,stat.S_IFREG)
                    and 0 < item.file_size <= (MAX_ZIP if item.filename == name else 2*1024**2), 'Unsafe archive member')
            with z.open(item) as src, (out/item.filename).open('xb') as dst:
                shutil.copyfileobj(src,dst)
    apk = out/name
    require((out/'SHA256SUMS.txt').read_text() == f'{digest(apk)}  {name}\n', 'Same-run APK checksum differs')
    return apk


def command(*args, cwd=None, capture=False):
    return subprocess.run([str(a) for a in args],cwd=cwd,check=True,
                          stdout=subprocess.PIPE if capture else sys.stderr).stdout


def verify_unsigned(product, apk, arch, source, version, build, bundled, public):
    out = apk.parent
    require((out/'bundled-changelog.md').read_bytes() == bundled and (out/'release-notes.md').read_bytes() == public,
            'Artifact notes differ from published frozen chapter')
    scripts = product/'packaging'
    sdk = Path(os.environ['ANDROID_HOME'])
    tools = sdk/'build-tools/36.0.0'
    stage = out/'renderer'
    stage.mkdir()
    prefix='assets/ocf-eyes-open-notices/'
    with zipfile.ZipFile(apk) as z:
        names = z.namelist()
        require(len(names)==len(set(names)) and z.testzip() is None, 'Duplicate/corrupt APK members')
        # Reject even a malformed signing block that apksigner verify alone may reject as invalid.
        start = z.start_dir
        with apk.open('rb') as raw:
            raw.seek(max(0,start-16))
            require(raw.read(16) != b'APK Sig Block 42', 'Unexpected APK signing block')
        require(z.read('assets/flutter_assets/CHANGELOG.md')==bundled, 'APK English notes differ')
        engine=out/'engine.so'
        with z.open(f'lib/{ABI_MAP[arch]}/libocf_engine.so') as src, engine.open('xb') as dst:
            shutil.copyfileobj(src,dst)
        locale = z.read('assets/flutter_assets/assets/locale-package/receipt.json')
        require(locale == (out/'locale-package-receipt.json').read_bytes(), 'Locale receipt mismatch')
        expected = importlib.import_module('stage-localized-release-notes').expected_packs(product,bundled,version,hashlib.sha256(bundled).hexdigest())
        declared = re.findall(r'^    - ((?:assets/help/|assets/legal/|docs/screenshots/)[^\n]+)$',(product/'pubspec.yaml').read_text(),re.M)
        actual = {n.removeprefix('assets/flutter_assets/') for n in names if n.startswith(('assets/flutter_assets/assets/help/','assets/flutter_assets/assets/legal/','assets/flutter_assets/docs/screenshots/'))}
        require(len(declared)==len(set(declared)) and set(declared)==actual and set(expected)<=actual,'Exact source guide/locale inventory differs')
        for rel in declared:
            require(z.read('assets/flutter_assets/'+rel)==(expected[rel] if rel in expected else (product/rel).read_bytes()),'Stale packaged source asset: '+rel)
        checks = (out/'eyes-open-native-SHA256SUMS.txt').read_text().splitlines()
        seen=set()
        for row in checks:
            match=re.fullmatch(r'([a-f0-9]{64})  (.+)',row)
            require(match is not None,'Invalid native staging manifest')
            checksum,rel=match.groups()
            member=rel.replace('libs/','lib/',1) if rel.startswith('libs/') else rel
            require(member in names and member not in seen,'Unknown or repeated native staging member')
            seen.add(member)
            if member.startswith(prefix):
                leaf=member.removeprefix(prefix)
                require(re.fullmatch(r'[A-Za-z0-9_.+-]+',leaf) and leaf not in ('.','..'),'Unsafe notice filename')
                raw=z.read(member)
                require(hashlib.sha256(raw).hexdigest()==checksum,'Native notice checksum differs')
                (stage/prefix).mkdir(parents=True,exist_ok=True)
                (stage/member).write_bytes(raw)
            else:
                require(re.fullmatch(r'lib/'+re.escape(ABI_MAP[arch])+r'/[^/]+\.so',member),'Unexpected native staging member')
        require(len(checks)==11 and len([n for n in seen if n.startswith(prefix)])==7,'Incomplete renderer manifest')
        require((out/'eyes-open-source-notices.txt').read_bytes()==z.read(prefix+'README.txt')+f'\nExact OCF source: https://github.com/{REPO}/tree/{source}\n'.encode(),'Wrong exact source notice')
    # Reuse source's full unsigned native ABI, ELF, installer, aligned ZIP checks.
    command('bash',scripts/'check-android-eyes-open-apk.sh',apk,stage,version,build,arch,'github-preview','--experimental-visual-sources')
    nm=sdk/'ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-nm'
    symbols=command(nm,'--dynamic','--defined-only',engine,capture=True).decode()
    for symbol in ('ocf_play_timeline_effects_v5','ocf_play_timeline_effects_v6','ocf_render_timeline_flac_v6',
                   'ocf_play_timeline_effects_v7','ocf_render_timeline_flac_v7','ocf_play_timeline_effects_v8',
                   'ocf_render_timeline_flac_v8','ocf_play_mix_ambience'):
        require(re.search(r'\sT\s'+symbol+r'$',symbols,re.M),'Missing regular locale native export: '+symbol)
    command(sys.executable,scripts/'regular-locale-payload.py','--channel','github-preview','--app-revision',source,
            '--version-name',version,'--version-code',build,'verify','--archive-format','apk',apk)
    resources=out/'native-resources.txt'
    resources.write_bytes(command(tools/'aapt2','dump','resources',apk,capture=True))
    command(sys.executable,scripts/'check-android-notification-resources.py',product,'apk',resources)
    guided=importlib.import_module('guided_android_release_policy')
    guided.verify_package(ROOT,source,product,apk,'github-preview',version,build,bundled,arch)
    return {'unsigned_sha256':digest(apk),'locale_receipt_sha256':hashlib.sha256(locale).hexdigest()}


@contextlib.contextmanager
def transaction(output):
    # A persistent lock per destination under a user-owned output parent; never
    # unlink a lock inode while another process could have it open.
    require(output.parent.is_dir() and output.parent.resolve()==output.parent,'Expected canonical existing output parent')
    parent=output.parent.stat()
    require(parent.st_uid==os.getuid() and not parent.st_mode & 0o022,'Output parent must be user-owned and not group/world writable')
    lock=output.parent/('.'+output.name+'.lock')
    with os.fdopen(os.open(lock,os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600),'r+') as handle:
        require(stat.S_ISREG(os.fstat(handle.fileno()).st_mode) and os.fstat(handle.fileno()).st_uid==os.getuid(),'Unsafe lock')
        fcntl.flock(handle,fcntl.LOCK_EX|fcntl.LOCK_NB)
        require(not os.path.lexists(output),'Output already exists; never overwrite')
        with tempfile.TemporaryDirectory(prefix='.'+output.name+'.partial-',dir=output.parent) as temp:
            work=Path(temp)
            final=work/'complete';final.mkdir(mode=0o700)
            yield work,final
            require(not os.path.lexists(output),'Output appeared; never overwrite')
            # Linux renameat2 guarantees no clobber even if a non-cooperating
            # process creates the final path after our existence check.
            rename = ctypes.CDLL(None,use_errno=True).renameat2
            rename.argtypes = [ctypes.c_int,ctypes.c_char_p,ctypes.c_int,ctypes.c_char_p,ctypes.c_uint]
            if rename(-100,os.fsencode(final),-100,os.fsencode(output),1) != 0:
                err=ctypes.get_errno()
                raise OSError(err,os.strerror(err))


def sign_pair(final, apks, tag):
    require(set(apks) in (set(ARCHES), set(ARMV7)), 'Unexpected signer ABI set')
    require(not os.environ.get('GITHUB_ACTIONS') and sys.platform=='linux','Only local Linux signing is supported')
    sdk=Path(os.environ['ANDROID_HOME'])
    signer=sdk/'build-tools/36.0.0/apksigner'
    keydir=Path(os.environ.get('OCF_ANDROID_SIGNING_DIR',str(Path.home()/'.local/opt/ocf-m1/android-signing')))
    # Only pass opaque file names to the established PKCS12 signer; never read
    # password contents or print the signer command or its private diagnostics.
    for p in (keydir/'test-identity.p12',keydir/'secret'):
        st=p.lstat()
        require(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and not st.st_mode & 0o077,'Local signing file permissions are unsafe')
    signed={}
    for arch,apk in apks.items():
        target=final/f'ocf-preview_{tag[1:]}_android_{arch}.apk'
        result=subprocess.run([str(signer),'sign','--ks',str(keydir/'test-identity.p12'),'--ks-type','PKCS12',
                               '--ks-key-alias','ocf-preview','--ks-pass','file:'+str(keydir/'secret'),
                               '--v1-signing-enabled','false','--v2-signing-enabled','true','--v3-signing-enabled','true',
                               '--v4-signing-enabled','true','--out',str(target),str(apk)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        require(result.returncode==0,'Local Preview signer failed; no pair produced')
        schemes=command(signer,'verify','--verbose',target,capture=True).decode()
        for scheme in ('v2','v3'):
            require(re.search(r'(?m)^Verified using '+scheme+r' scheme .*: true$',schemes), 'Missing required APK signature scheme '+scheme)
        require(target.with_suffix('.apk.idsig').is_file(),'Missing v4 signing sidecar')
        signed[arch]=target
    if set(apks) == set(ARMV7):
        receipt=command('bash',ROOT/'packaging/verify-signed-github-preview-update.sh',tag,apks['armv7'],signed['armv7'],capture=True)
        receipt_name='OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json'
    else:
        require(set(apks)==set(ARCHES),'Unexpected signer ABI set')
        receipt=command('bash',ROOT/'packaging/verify-paired-github-preview-update.sh',tag,apks['arm64'],signed['arm64'],apks['x64'],signed['x64'],capture=True)
        receipt_name='OCF-ANDROID-PREVIEW-UPDATE.json'
    parsed=json.loads(receipt)
    require(parsed.get('tag')==tag and len(parsed.get('assets',[]))==len(apks),'Invalid paired updater receipt')
    (final/receipt_name).write_bytes(receipt)
    if set(apks)==set(ARMV7):
        apk=signed['armv7']
        (final/(apk.name+'.sha256')).write_text(f'{digest(apk)}  {apk.name}\n')
    return parsed


def prepare(args):
    version,build=identity(args.tag,args.source,args.run_id)
    require(git('remote','get-url','origin') in ('https://github.com/'+REPO,'https://github.com/'+REPO+'.git'),'Wrong source repository')
    head=gh('git/ref/heads/main')['object']['sha']
    chain=git('rev-list','--first-parent',head).splitlines()
    require(args.source in chain and FIRST_SOURCE in chain[chain.index(args.source):],'Source not on admitted ordinary protected-main ancestry')
    guided=importlib.import_module('guided_android_release_policy')
    guided_mode,_,_=guided.selected(ROOT,args.source)
    if args.sign:
        # The reviewed existing Preview/Alpha policy may use the established
        # Preview signing path. It still must pass every normal exact original
        # artifact, package/ABI/locale/notes, updater and signer verification
        # below. Actual Google-signed Alpha review is a separate Play concern.
        # The signing receipt remains runtime_verified/publication_authorized
        # false; this neither admits held QA APKs nor authorizes publication.
        require(guided_mode in (guided.ORDINARY, guided.PENDING),
                'Only ordinary or reviewed existing Preview/Alpha source may use the normal Preview signing path')
    armv7_only=getattr(args,'armv7_only',False)
    arches=ARMV7 if armv7_only else ARCHES
    selected=android_abi.from_git(ROOT,args.source,'github-preview')
    require(not armv7_only or selected==android_abi.TRIPLE_PROFILE,
            'ARMv7 direct signing input is not qualified by the reviewed product source')
    pinned_id=getattr(args,'frozen_release_id',None)
    pinned_body=getattr(args,'frozen_body_sha256',None)
    pinned=frozen_draft_identity(pinned_id,pinned_body)
    record_args={'arches':arches,'frozen_release_id':pinned_id,'frozen_body_sha256':pinned_body}
    jobs,artifacts,ref,release=records(args.tag,args.source,args.run_id,**record_args)
    replay=importlib.import_module('replay-preview-release')
    notes=importlib.import_module('render-github-prerelease-notes')
    previous,bundled,public=replay.replay(args.tag,args.source,ref,[release],chain[chain.index(args.source):],
        lambda old:notes.render(ROOT,old,args.source,version).encode('utf-8'),
        release_id=pinned_id,body_sha256=pinned_body)
    if pinned:
        # Validate the canonical full reservation body, not just the plan marker.
        # The independently rendered public notes and frozen bundled history
        # must also match the selected unsigned ABI artifacts below.
        from reserve_release_plan import reserved_body
        from release_plan_receipt import PREFIX
        from bundled_history_snapshot import PREFIX as SNAPSHOT_PREFIX
        plans=[line for line in release['body'].splitlines() if line.startswith(PREFIX)]
        snapshots=[line for line in release['body'].splitlines() if line.startswith(SNAPSHOT_PREFIX)]
        require(len(plans)==len(snapshots)==1 and release['body']==reserved_body(
                args.source,previous,plans[0],lambda old:(public,bundled),snapshots[0]),
                'Exact canonical reserved draft body required')
    else:
        require(release.get('draft') is False,'Published exact Preview required')
    if args.sign:
        require(not os.environ.get('GITHUB_ACTIONS') and sys.platform=='linux','Only local Linux signing is supported')
        require(git('rev-parse','HEAD') in chain and not git('status','--porcelain','--untracked-files=no'),
                'Signing requires a clean reviewed main-line control checkout')
        protected_assets={f'ocf-preview_{version}_android_{arch}.apk' for arch in arches}|{'OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json' if armv7_only else 'OCF-ANDROID-PREVIEW-UPDATE.json'}
        if armv7_only:
            protected_assets.add(f'ocf-preview_{version}_android_armv7.apk.sha256')
        require(not any(a.get('name') in protected_assets for a in release.get('assets',[])),
                'Published Preview APK already exists; do not overwrite')
    with transaction(args.output) as (work,final):
        product=work/'product';product.mkdir()
        producer=subprocess.Popen(['git','--no-replace-objects','-C',str(ROOT),'archive',args.source],stdout=subprocess.PIPE)
        try:
            subprocess.run(['tar','-xf','-','-C',str(product)],stdin=producer.stdout,check=True)
        finally:
            producer.stdout.close()
            require(producer.wait()==0,'Exact source archive failed')
        if armv7_only:
            require(android_abi.from_tree(product,'github-preview')==selected and
                    (product/'packaging/android_release_abi.py').read_bytes()==(ROOT/'packaging/android_release_abi.py').read_bytes(),
                    'Exact ARMv7 source/control ABI verifier differs')
        # Control and product note reconciliation must be the same reviewed algorithm.
        for name in ('stage-localized-release-notes.py','sync-repository-changelog.py','check-localized-release-notes.py','bundled_changelog.py'):
            require((ROOT/'packaging'/name).read_bytes()==(product/'packaging'/name).read_bytes(),'Source/control localized note verifier differs')
        apks={};checks={}
        for arch in arches:
            zipped=work/(arch+'.zip');fetch(zipped,artifacts[arch])
            apks[arch]=extract(zipped,work/arch,artifacts[arch],version,arch)
            checks[arch]=verify_unsigned(product,apks[arch],arch,args.source,version,build,bundled,public)
            require(checks[arch]['unsigned_sha256'] != checks.get('arm64',{}).get('unsigned_sha256') or arch=='arm64','Repeated unsigned ABI payload')
        require(len({entry['locale_receipt_sha256'] for entry in checks.values()})==1,'ABI locale receipt differs')
        # Re-read authoritative metadata immediately before local signing.
        require(records(args.tag,args.source,args.run_id,**record_args)==(jobs,artifacts,ref,release),'Remote artifact or frozen release changed during verification')
        for arch,apk in apks.items():
            require(digest(apk)==checks[arch]['unsigned_sha256'],'Unsigned APK changed after verification')
        signed=sign_pair(final,apks,args.tag) if args.sign else None
        for arch,apk in apks.items():
            shutil.copyfile(apk,final/apk.name)
        (final/'bundled-changelog.md').write_bytes(bundled)
        (final/'release-notes.md').write_bytes(public)
        receipt_file='preview-armv7-preparation.json' if armv7_only else 'preview-preparation.json'
        (final/receipt_file).write_text(json.dumps({'schema':1,'tag':args.tag,'source':args.source,
            'run_id':args.run_id,'run_attempt':1,'release_id':release['id'],'previous':previous,'jobs':jobs,'artifacts':artifacts,
            'bundled_notes_sha256':hashlib.sha256(bundled).hexdigest(),'public_notes_sha256':hashlib.sha256(public).hexdigest(),
            **({'frozen_draft_body_sha256':pinned_body} if pinned else {}),
            'unsigned':checks,'signed':signed,'runtime_verified':False,'publication_authorized':False},sort_keys=True,indent=2)+'\n')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--tag',required=True);parser.add_argument('--source',required=True)
    parser.add_argument('--run-id',required=True,type=int);parser.add_argument('--output',required=True,type=Path)
    parser.add_argument('--armv7-only',action='store_true',help='Select only separately qualified ARMv7 input and receipt')
    parser.add_argument('--frozen-release-id',type=int,help='Exact existing frozen draft ID for independently verified Android-only release preparation')
    parser.add_argument('--frozen-body-sha256',help='Exact full pinned frozen draft body digest; both values required')
    parser.add_argument('--sign',action='store_true',help='Invoke local established signer only after selected inputs pass')
    args=parser.parse_args();args.output=args.output.absolute()
    try:
        prepare(args)
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError, zipfile.BadZipFile) as exc:
        parser.error(str(exc))
    print('Prepared static ARMv7 input; runtime/rollback verification and publication remain separate:' if args.armv7_only else 'Prepared static pair; runtime/rollback verification and publication remain separate:',args.output)


if __name__=='__main__':
    main()
