#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact product-source gate for guided ordinary Android unsigned candidates.

Held/unmarked history keeps ordinary outputs. A qualified source is not final
signing or provider authorization. Review references bind sanitized receipts;
this tool cannot attest physical observations merely because hashes exist.
"""
import argparse
import hashlib
import gzip
import io
import importlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import tempfile
import time
from zipfile import ZipFile

ROOT=Path(__file__).resolve().parents[1]
MARKER='packaging/guided-android-release-policy.json'
EVIDENCE='packaging/guided-android-release-evidence/'
PLAY_LOG_SNAPSHOT=EVIDENCE+'reviewed-public-play-job.log.gz'
ARCHIVE_ROOT='android/app/src/guidedRelease/assets'
PACKAGE_MARK='ocf-guided-release-policy.json'
SUCCESSOR='packaging/guided-android-successor-review.json'
PACKAGE_SUCCESSOR='ocf-guided-release-successor.json'
ROLLING='packaging/guided-android-rolling-review.json'
PACKAGE_ROLLING='ocf-guided-release-rolling-review.json'
SOURCES_BOOTSTRAP='packaging/guided-android-sources-qualification.json'
SOURCES_PENDING='packaging/guided-android-sources-parity-pending.json'
PACKAGE_SOURCES='ocf-guided-android-sources-qualification.json'
SOURCES_ARM64=['github-preview:arm64']
SOURCES_ALL=['github-preview:arm64','github-preview:armv7','github-preview:x64','play:arm64','play:armv7','play:x64']
SOURCES_ABIS={'arm64':'arm64-v8a','armv7':'armeabi-v7a','x64':'x86_64'}
# One independently reviewed same-ABI SDK build repair. Unlike the normal
# Sources successor regex, this route can accept only the fixed already
# reviewed source graph. No receipt is installed by this implementation.
SOURCES_REPAIR='packaging/guided-android-reviewed-sdk-build-repair.json'
REPAIR_SCOPE='guided-android-reviewed-same-abi-sdk-build-repair'
REPAIR_PRIOR='96ad3c52daab0d46a57e0e66709d0f7b0248b51b'
REPAIR_PRIOR_TREE='baff15c6ca9796e287d315a3a4740a1497794467'
REPAIR_APPLE='a42079fbc6c92a9db13de564ff4b4b5f0543082f'
REPAIR_APPLE_HEAD='179630a8cfb41086a788f0e9efea2cb325a34f5e'
REPAIR_APPLE_TREE='3b40d55da69784893b3615b31ec4333e45a57b9c'
REPAIR_FEATURE='446c154dbaab53d272c366e7d008d4677e3fd238'
REPAIR_FEATURE_TREE='2e5003e9a5830dea807a2a2a44dadc613e6c2ab2'
REPAIR_APPLE_DELTA='9f0d46f8f44e2bced4dee7e4fd40d9fc145a73fd5bd903b7eaa91e4a76801710'
REPAIR_FEATURE_DELTA='c26e230ad1b804083d3a0cf90d1b0e4161b005b60b0e3d84235bdd8089f3f207'
REPAIR_PR=635
REPAIR_SCRIPT_PATHS=frozenset({'packaging/audio-sources/build-mega-android-arm64.sh',
                               'packaging/audio-sources/build-mega-android-sdk.sh'})
REPAIR_FEATURE_PATHS=REPAIR_SCRIPT_PATHS|{'packaging/tests/test_android_sources_host_prerequisites.py',
    'release-notes/fragments/fix-android-sources-sdk-utf8.txt','release-notes/localized-fragments.json'}
REPAIR_CONTROL_PATHS=frozenset({'packaging/guided_android_release_policy.py',
                                'packaging/tests/test_guided_android_successor_review.py'})
# The all-ABI integration moves the existing four private source channels
# into a shared Android source set. These exact byte-identical relocations
# are the only deletions permitted by the reviewed Sources successor.
SOURCES_RELOCATIONS={
    'android/app/src/githubPreview/'+p:'android/app/src/audioSources/'+p
    for p in ('java/org/ocfproject/ocf/preview/PortableSourceBackupCipher.java',
              'kotlin/org/ocfproject/ocf/preview/SourceBookmarksChannel.kt',
              'kotlin/org/ocfproject/ocf/preview/SourcePrivateStore.kt',
              'kotlin/org/ocfproject/ocf/preview/sources/SourceChannel.java')
}
ROLLING_TEST='packaging/tests/test_guided_android_successor_review.py'
ROLLING_POLICY='packaging/guided_android_release_policy.py'
# A new exact reviewed-product receipt is evidence, not a new release-policy
# implementation. Subsequent routine notes/docs-only protected pushes need no
# receipt update; the exact normal main CI is checked every time.
ROLLING_CONTROL_PATHS=frozenset({ROLLING_POLICY,ROLLING_TEST,'.github/workflows/guided-android-runtime-qualification.yml'})
ROLLING_RUNTIME_PREFIX=EVIDENCE+'successor-tv-'
ROLLING_WAIT_SECONDS=60*60
ROLLING_POLL_SECONDS=15
SUCCESSOR_PRODUCT_PATHS=frozenset({'lib/direct_update_settings.dart','lib/tv_route_focus.dart','test/tv_direct_update_modal_test.dart','release-notes/fragments/fix-tv-update-dialog-focus.txt','release-notes/localized-fragments.json'})
SUCCESSOR_CONTROL_PATHS=frozenset({'packaging/guided_android_release_policy.py','packaging/tests/test_guided_android_successor_review.py','release-notes/fragments/install-guided-android-successor-review.txt','release-notes/localized-fragments.json'})
NOTICE_ROOT='ocf-guided-source-notices/'
REPO='ocfproject-org/ocf-app'
HOST_WORKFLOW='.github/workflows/guided-android-runtime-qualification.yml'
HOST_ARTIFACT='held-guided-android-runtime-observations'
PROFILE='armv7-arm64-x64'
ORDINARY='ordinary'
GUIDED='guided-candidate'
PENDING='guided-existing-preview-alpha-candidate'
PENDING_ACTIVATION='preview-alpha-pending-store'
import guided_android_alpha_sequence as sequence
GUIDED_MODES=(GUIDED,PENDING)
# Reviewed release-control changes may accompany the ordinary guided activation
# without rerendering identical application code. The activation receipt must
# bind every old/new blob exactly; normal protected-main CI still applies.
PENDING_CONTROL_PATHS=frozenset({
    PLAY_LOG_SNAPSHOT,
    'release-notes/fragments/install-play-compact-release-notes.txt',
    'release-notes/play-cumulative-compact/55c365cb216476c65ff1c060b0a2cac92ccdc0670bf32ff82a809e30d2d577d6.json',
    'release-notes/play-cumulative-compact/75ce7fdc246a41683a59375c0e69dc07c9a901b50f6296c6df10595e2d1c3b7a.json',
    'release-notes/play-cumulative-compact/ecf2fab32c35d61705c2b7d7d35037cca4ee510023cedecafb9d545f814083ba.json',
    'release-notes/play-cumulative-compact/1ffd0f211e73423a1b3d35fb37cf895eb992f2fdbffa6aa2db6d4450fed67c28.json',
    'release-notes/play-cumulative-compact/fc2e54a592a14d15aaac0693054e748d593df2bbf8af64304b5b288d2829a516.json',
    'release-notes/play-cumulative-compact/07bcf7ba3402b2f90b406123ad556a45959515570399c5dbc7c3624f35a122e0.json',
    'release-notes/play-cumulative-compact/60ec03b3fc5f6b945df499434ddd401b83b50508249d10f69e3add502e04f63e.json',
    'release-notes/play-cumulative-compact/52831e8222504192247c8096d29191019af3ec2e0cbedaea2b05571ecbc6ab0c.json',
    'release-notes/play-cumulative-compact/b1b405df1205bcf6220bc3c42590fb21860d27aff2d2c15b2596ec865da9b96b.json',
    'release-notes/play-cumulative-compact/0afdfc717bdc108a9287db98d2cf2130c9e5d49711ca4982e3d98582af15cc26.json',
    'release-notes/play-cumulative-compact/8a1973753bc1b2db2cd9ab2f86792b56e6ada358516da1d8d44e91f459b58e7f.json',
    'release-notes/play-cumulative-compact/5b0cc9f1a535a00298169bfc390831c436c5956514f15f21f7bcfb03a29cd750.json',
    'release-notes/play-cumulative-compact/f2ec70bb121195212a96d0f3682a42894e0ce8dfbcd375a21b9d7b26bb0365b3.json',
    'release-notes/play-cumulative-compact/556cb22e393deb8fd64b6cc88be92b0bf7428fa02d3be5b53fa392fa1052e8b4.json',
    'release-notes/play-cumulative-compact/1d45f491d5071367113dd3f3bb3dff997dfff84e3d115e6b22d900b740257665.json',
    'packaging/tests/test_android_preview_only_routing.py',
    'docs/milestones/STORE_READINESS.md',
    'packaging/provision-pinned-android-sdk.sh','packaging/tests/test_android_sdk_provision_retry.py','release-notes/fragments/install-pinned-android-sdk-download-retry.txt',
    'release-notes/localized-fragments.json','release-notes/fragments/install-guided-release-evidence-transport.txt',
    '.github/workflows/app-release-candidates.yml','android/app/build.gradle.kts',
    'packaging/android_release_abi.py','packaging/guided_android_alpha_sequence.py',
    'packaging/guided_android_postcandidate.py','packaging/guided_android_release_policy.py',
    'packaging/play/admission.py','packaging/play/test_admission.py','packaging/play/verify_signed.sh',
    'packaging/prepare-local-preview-pair.py','packaging/validate-repository-changelog-candidate.py',
    'packaging/verify-armv7-public-readback.py','packaging/tests/test_android_local_preview_pair.py',
    'packaging/tests/test_guided_android_alpha_pending_policy.py','packaging/tests/test_guided_android_alpha_sequence.py',
    'packaging/tests/test_guided_android_release_policy.py','packaging/tests/test_android_release_abi_policy.py',
})
SHA=re.compile(r'[a-f0-9]{40}\Z')
HEX=re.compile(r'[a-f0-9]{64}\Z')
MAX_RECEIPT=32768
MAX_HOSTED_ARCHIVE=32<<20
REQUIRED={
    'hosted_android': {'exact_source','actual_native_webview','synthetic_three_lane_audio','phase_seek_pause_saved_options'},
    'device_armv7': {'actual_abi_runtime','full_guided_scenes','real_audio','playback_seek_pause_resume','reduced_motion_saved_preferences'},
    'device_arm64': {'actual_abi_runtime','full_guided_scenes','real_audio','playback_seek_pause_resume','reduced_motion_saved_preferences'},
    'device_x64': {'actual_abi_runtime','full_guided_scenes','real_audio','playback_seek_pause_resume','reduced_motion_saved_preferences'},
    'tv_remote': {'physical_32bit_tv','physical_64bit_tv','remote_search_focus_back','detailed_scene_remote_controls','hdmi_audio_saved_state'},
    'preview_upgrade': {'all_three_abis','private_same_certificate_install','update_and_rollback_data_preserved','separate_armv7_receipt_transport','legacy_pair_unchanged'},
    'play_runtime': {'all_three_abis','api24_and_api36_generated_splits','actual_store_identity_split_runtime','upgrade_rollback_data_preserved','no_direct_installer'},
    'locale_assets': {'full_detailed_runtime','approved_source_and_license_notices','exact_cues_both_encodings','all_advertised_inner_locales_or_approved_explicit_fallback','unchanged_english','frozen_reviewed_notes','native_mixer'},
    'required_ci': {'exact_proven_source','all_required_checks_success','reviewed_native_capability'},
    'activation_review': {'independent_receipts_reviewed','product_scope_unchanged','explicit_preview_and_play_candidate_authorization','final_artifact_delivery_separately_held'},
}
SCOPE={k:'android-all' for k in REQUIRED}
SCOPE.update(hosted_android='hosted-x64',device_armv7='armeabi-v7a',device_arm64='arm64-v8a',device_x64='x86_64',preview_upgrade='github-preview',play_runtime='play',play_pre_delivery='existing-closed-alpha')

def requirement_set(q):return sequence.CHECKS if q.get('scope')==sequence.SCOPE else REQUIRED
def is_pending(q):return q.get('scope')==sequence.SCOPE


def require(ok,msg):
    if not ok: raise ValueError(msg)


def sha(data): return hashlib.sha256(data).hexdigest()


def digest(value): return isinstance(value,str) and HEX.fullmatch(value) and value!='0'*64


def unique(pairs):
    out={}
    for key,value in pairs:
        require(key not in out,'Duplicate guided Android policy field');out[key]=value
    return out


def decode(raw):
    require(0<len(raw)<=MAX_RECEIPT,'Invalid guided Android receipt bounds')
    return json.loads(raw,object_pairs_hook=unique)


def command(repo,*args):
    return subprocess.check_output(['git','--no-replace-objects','-C',str(repo),*args],stderr=subprocess.DEVNULL)


def blob(repo,source,path):
    require(isinstance(source,str) and SHA.fullmatch(source),'Exact Android product source SHA required')
    row=command(repo,'ls-tree','-z',source,'--',path)
    if not row:return None
    match=re.fullmatch(rb'100(?:644|755) blob ([a-f0-9]{40})\t'+re.escape(path.encode())+b'\0',row)
    require(match is not None,'Unsafe guided Android policy or receipt Git entry')
    return command(repo,'cat-file','blob',match[1].decode())


def parse_marker(raw):
    if raw is None:return None
    data=decode(raw)
    require(isinstance(data,dict) and set(data)=={'schema','activation','qualification'} and type(data['schema']) is int and data['schema']==1,'Unexpected guided Android policy schema')
    if data['activation']=='held':
        require(data['qualification'] is None,'Held guided Android policy cannot contain qualification claims');return None
    q=data['qualification']
    pending=data['activation']==PENDING_ACTIVATION
    fields={'source','abi_profile','receipts'}|({'scope','store_proof'} if pending else set())
    require(data['activation'] in ('qualified',PENDING_ACTIVATION) and isinstance(q,dict) and set(q)==fields and isinstance(q['source'],str) and SHA.fullmatch(q['source']) and q['abi_profile']==PROFILE,'Full Android source and independent triple ABI qualification required')
    if pending:require(q['scope']==sequence.SCOPE and q['store_proof']=='pending-after-existing-alpha','Pending delivery must remain existing Preview/closed Alpha only')
    required=requirement_set(q)
    refs=q['receipts'];require(isinstance(refs,dict) and set(refs)==set(required) and all(digest(x) for x in refs.values()) and len(set(refs.values()))==len(refs),'Missing or repeated independent guided Android qualification receipt')
    return q


def receipt(raw,kind,q):
    r=decode(raw); keys={'schema','kind','source','scope','abi_profile','checks','evidence_sha256'}
    if kind=='hosted_android':keys.add('hosted')
    if kind=='play_pre_delivery':keys.add('hosted_play')
    if kind=='activation_review':
        keys.add('reviewed_receipts')
        if is_pending(q):keys.add('control_changes')
    require(isinstance(r,dict) and set(r)==keys and type(r['schema']) is int and r['schema']==1 and r['kind']==kind and r['source']==q['source'] and r['scope']==SCOPE[kind] and r['abi_profile']==PROFILE,'Qualification receipt identity mismatch: '+kind)
    require(isinstance(r['checks'],dict) and set(r['checks'])==requirement_set(q)[kind] and all(v is True for v in r['checks'].values()),'Incomplete independently reviewed qualification: '+kind)
    ev=r['evidence_sha256'];require(isinstance(ev,list) and 1<=len(ev)<=16 and all(digest(x) for x in ev) and len(set(ev))==len(ev),'Missing exact external reviewed evidence digests: '+kind)
    if kind=='hosted_android':
        h=r['hosted'];require(isinstance(h,dict) and set(h)=={'run_id','job_id','artifact_id','artifact_sha256','package_receipt_sha256','runtime_receipt_sha256'} and all(type(h[k]) is int and h[k]>0 for k in ('run_id','job_id','artifact_id')) and all(digest(h[k]) for k in ('artifact_sha256','package_receipt_sha256','runtime_receipt_sha256')),'Missing actual hosted Android proof binding')
        require({h['artifact_sha256'],h['package_receipt_sha256'],h['runtime_receipt_sha256']}<=set(ev),'Hosted witness digest omitted from reviewed receipt')
    if kind=='play_pre_delivery':
        h=r['hosted_play'];fields={'run_id','job_id','artifact_id','artifact_sha256'}
        require(is_pending(q) and isinstance(h,dict) and set(h) in (fields,fields|{'supplemental_ui_capture_failure_sha256'}) and all(type(h[k]) is int and h[k]>0 for k in ('run_id','job_id','artifact_id')) and digest(h['artifact_sha256']) and h['artifact_sha256'] in ev,'Missing exact original Play-shaped hosted proof binding')
        if 'supplemental_ui_capture_failure_sha256' in h:
            require(digest(h['supplemental_ui_capture_failure_sha256']) and h['supplemental_ui_capture_failure_sha256'] in ev,'Reviewed supplemental UI failure log digest absent')
    if kind=='activation_review':
        require(r['reviewed_receipts']=={k:v for k,v in q['receipts'].items() if k!=kind},'Activation review does not bind every other receipt')
        if is_pending(q):
            changes=r['control_changes']
            require(isinstance(changes,dict) and set(changes)<=PENDING_CONTROL_PATHS and all(
                isinstance(row,dict) and set(row)=={'before','after'} and (row['before'] is None or digest(row['before']))
                and digest(row['after']) and row['before']!=row['after'] for row in changes.values()),
                'Reviewed ordinary release-control blob scope differs')
    return r


def selected_activation(repo,source):
    raw=blob(repo,source,MARKER);q=parse_marker(raw)
    if q is None:return ORDINARY,None,{}
    # No product/renderer/locale/ABI code may change between the exact proved
    # source and activation, avoiding stale claims or circular source hashes.
    required=requirement_set(q)
    allowed={MARKER,*[EVIDENCE+k+'.json' for k in required]}
    # The same evidence-only activation also selects the three existing ABI
    # installers. No application, renderer or unrelated source may change.
    if is_pending(q):allowed.add('packaging/android-release-abi-policy.json')
    prior=q['source'];require(prior!=source and subprocess.run(['git','--no-replace-objects','-C',str(repo),'merge-base','--is-ancestor',prior,source],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode==0,'Qualification source must be an exact ancestor')
    changed=set(command(repo,'diff','--no-renames','--name-only','-z',prior,source).decode().strip('\0').split('\0'))
    if is_pending(q):
        require(allowed<=changed<=allowed|PENDING_CONTROL_PATHS,'Activation must change only exact policy, receipt and reviewed release-control files')
    else:require(changed==allowed,'Activation must change only the exact policy and independent receipt files')
    prior_marker=blob(repo,prior,MARKER)
    require(prior_marker is not None and parse_marker(prior_marker) is None,'Prove from explicitly held source before activation')
    try: abi=importlib.import_module('android_release_abi')
    except ImportError as exc: raise ValueError('Merge and independently qualify ARMv7 source policy first') from exc
    require(blob(repo,source,'packaging/android_release_abi.py')==Path(abi.__file__).read_bytes(),'ABI policy verifier differs from exact source')
    require((abi.from_git(repo,source,'preview-alpha-candidates') if is_pending(q) else abi.from_git(repo,source))==PROFILE,'All Android ABIs must be independently qualified before guided candidate preparation')
    records={}
    for kind,expected in q['receipts'].items():
        raw_receipt=blob(repo,source,EVIDENCE+kind+'.json')
        require(raw_receipt is not None and sha(raw_receipt)==expected,'Exact receipt bytes unavailable: '+kind)
        records[kind]=receipt(raw_receipt,kind,q)
    if is_pending(q):
        changes=records['activation_review']['control_changes']
        require(set(changes)==changed-allowed,'Ordinary control changes not exactly reviewed')
        for path,row in changes.items():
            old=blob(repo,prior,path);new=blob(repo,source,path)
            require(new is not None and row=={'before':None if old is None else sha(old),'after':sha(new)},
                    'Exact old/new reviewed release-control bytes differ: '+path)
        abi_marker=decode(blob(repo,source,'packaging/android-release-abi-policy.json'))
        refs=q['receipts']
        required_abi={'tv_package_and_regression_review':refs['tv_remote'],'play_shaped_split_pre_delivery':refs['play_pre_delivery'],
                      'existing_backup_and_cert_compatibility':refs['preview_upgrade'],'required_ci':refs['required_ci'],
                      'reviewed_preview_alpha_activation':refs['activation_review']}
        require(abi_marker=={'schema':1,'activation':PENDING_ACTIVATION,'qualification':required_abi},
                'Exact ordinary guided and triple ABI review must share the same checked receipt bytes')
    # Evidence identities belong to independent reviewed lanes; repeating one
    # synthetic or physical proof in multiple fields must fail.
    proof=[h for r in records.values() for h in r['evidence_sha256']]
    require(len(proof)==len(set(proof)),'Repeated external evidence across independent qualification lanes')
    return (PENDING if is_pending(q) else GUIDED),raw,records


def ancestor(repo,base,source):
    return base!=source and subprocess.run(['git','--no-replace-objects','-C',str(repo),'merge-base','--is-ancestor',base,source],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode==0


def changed_bytes(repo,base,source,allow_sources_relocations=False):
    paths=set(command(repo,'diff','--no-renames','--name-only','-z',base,source).decode().strip('\0').split('\0'))-set([''])
    out={}
    for path in sorted(paths):
        old,new=blob(repo,base,path),blob(repo,source,path)
        if new is None:
            dest=SOURCES_RELOCATIONS.get(path) if allow_sources_relocations else None
            require(dest is not None and old is not None and dest in paths and
                    blob(repo,base,dest) is None and blob(repo,source,dest)==old,
                    'Deletion is outside the reviewed successor scope')
        out[path]={'before':None if old is None else sha(old),'after':None if new is None else sha(new)}
    return out


def selected_legacy(repo,source):
    # Keep the original activation gate intact. A subsequent release needs a
    # separate, exact reviewed patch, never an unbounded descendant exception.
    r=blob(repo,source,SUCCESSOR)
    if r is None:return selected_activation(repo,source)
    data=decode(r)
    require(isinstance(data,dict) and set(data)=={'schema','scope','base','reviewed_product','product_changes','control_changes','ci'} and type(data['schema']) is int and data['schema']==1 and data['scope']==sequence.SCOPE,'Invalid successor review scope')
    base,product=data['base'],data['reviewed_product']
    require(all(isinstance(x,str) and SHA.fullmatch(x) for x in (base,product)) and ancestor(repo,base,product) and ancestor(repo,product,source),'Successor must contain exact reviewed product and admitted predecessor')
    # A first successor never chains or alters prior policy/receipt bytes.
    require(blob(repo,base,SUCCESSOR) is None and blob(repo,product,SUCCESSOR) is None,'Unreviewed successor chain')
    mode,marker,records=selected_activation(repo,base)
    require(mode==PENDING and marker is not None,'Successor is only existing Preview/closed Alpha')
    product_delta=changed_bytes(repo,base,product)
    require(set(product_delta)==SUCCESSOR_PRODUCT_PATHS and product_delta==data['product_changes'],'Unreviewed product successor bytes')
    control_delta=changed_bytes(repo,product,source)
    control_delta.pop(SUCCESSOR,None)
    require(set(control_delta)==SUCCESSOR_CONTROL_PATHS and control_delta==data['control_changes'],'Unreviewed successor control bytes')
    require(blob(repo,source,MARKER)==marker,'Prior guided marker changed')
    ci=data['ci'];require(isinstance(ci,dict) and set(ci)=={'ui','docs'} and all(type(i) is int and i>0 for i in ci.values()) and len(set(ci.values()))==2,'Exact successor CI run IDs required')
    records['successor']=data
    return mode,marker,records


def routine_delta(paths):
    """Only non-product, non-control editorial paths may inherit reviewed native QA."""
    return all(
        path == 'CHANGELOG.md'
        or re.fullmatch(r'assets/help/release-notes-(?:es|fr|pt-BR|zh-Hans)\.json',path)
        or path == 'release-notes/localized-fragments.json'
        or re.fullmatch(r'release-notes/fragments/[a-z0-9-]+\.txt',path)
        or (path.startswith('docs/') and not path.startswith('docs/third-party/')
            and not path.startswith('docs/milestones/') and path.endswith('.md'))
        for path in paths
    )


def auto_native_delta(paths):
    """Scoped ordinary Dart changes with actual new-source native QA.

    TV remote/immersive controls, held journey/recording content, native
    renderer/ABI, assets, locale payload, signing and release controls are
    outside this lane. They need independently reviewed scoped evidence.
    """
    denied=('tv_','guided_tv','practice_fullscreen','focus_journey','journey_',
            'reclaim','recording_','function_guide','experimental_visual_source',
            'direct_update','android_update','installed_android','installed_desktop',
            'energy_bar_labs','level_slider','adaptive_shell','guided_native_viewport',
            'guided_native_practice','practice_immersive')
    for path in paths:
        if routine_delta([path]):continue
        if re.fullmatch(r'test/[a-z0-9_]+_test\.dart',path):continue
        if re.fullmatch(r'lib/[a-z0-9_]+\.dart',path) and not Path(path).stem.startswith(denied):continue
        return False
    return True


def reviewed_apple_metadata_only(repo,before,after):
    # These exact byte-pinned, reviewed controls do not introduce app source
    # or require native qualification of a non-product commit.
    guard=importlib.import_module('sync-repository-changelog')
    git=lambda *args:command(repo,*args)
    return guard.is_exact_apple389_parity_floor(git,before,after) or guard.is_exact_apple389_queue_recovery(git,before,after)


def latest_native_source(repo,anchor,source,validator=auto_native_delta):
    delta=changed_bytes(repo,anchor,source)
    if routine_delta(delta):return None
    aggregate_ok=validator(delta)
    commits=command(repo,'rev-list','--first-parent','--max-count=257',anchor+'..'+source).decode().splitlines()
    require(0<len(commits)<=256,'Normal native successor chain exceeds reviewed bound')
    if aggregate_ok:
        for c in commits:
            before=command(repo,'rev-parse',c+'^1').decode().strip()
            paths=changed_bytes(repo,before,c)
            require(validator(paths),'Intermediate product or release control needs independent qualification')
            if not routine_delta(paths):return c
        raise ValueError('No exact native successor source')
    # Only the exact reviewed post-product Apple metadata controls may be
    # ignored, with every other first-parent step still independently checked.
    latest=None;reviewed_control=False
    for c in commits:
        before=command(repo,'rev-parse',c+'^1').decode().strip()
        try:paths=changed_bytes(repo,before,c)
        except ValueError as exc:raise ValueError('New product or release control needs independently reviewed exact qualification') from exc
        if reviewed_apple_metadata_only(repo,before,c):
            reviewed_control=True;continue
        require(validator(paths),'New product or release control needs independently reviewed exact qualification')
        if not routine_delta(paths) and latest is None:latest=c
    require(reviewed_control,'New product or release control needs independently reviewed exact qualification')
    return latest


def rolling_anchor(repo,source):
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',ROLLING).decode().strip()
    require(SHA.fullmatch(anchor) is not None and (anchor==source or ancestor(repo,anchor,source)),
            'Exact rolling receipt introduction commit missing')
    return anchor


def selected_rolling(repo,source,_depth=0):
    raw=blob(repo,source,ROLLING)
    if raw is None:return selected_legacy(repo,source)
    require(_depth<32,'Rolling review chain exceeds reviewed bound')
    r=decode(raw)
    require(isinstance(r,dict) and set(r)=={'schema','scope','base','reviewed_product','product_changes','control_changes','ci','runtime'} and type(r['schema']) is int and r['schema']==2 and r['scope']==sequence.SCOPE,'Invalid rolling review scope')
    base,product=r['base'],r['reviewed_product'];anchor=rolling_anchor(repo,source)
    require(all(isinstance(v,str) and SHA.fullmatch(v) for v in (base,product)) and ancestor(repo,base,product) and ancestor(repo,product,anchor),'Rolling successor must contain exact reviewed product and admitted predecessor')
    require(blob(repo,anchor,ROLLING)==raw,'Exact rolling review changed')
    mode,marker,records=selected(repo,base,_depth+1)
    require(mode==PENDING and marker is not None,'Rolling successor is only existing Preview/closed Alpha')
    product_delta=changed_bytes(repo,base,product)
    require(bool(product_delta) and product_delta==r['product_changes'],'Unreviewed rolling product bytes')
    # Original activation, old successor receipt and independent ABI/hosted
    # qualification stay byte-identical, not merely present.
    for name in (MARKER,SUCCESSOR,'packaging/android-release-abi-policy.json',
                 'packaging/android_release_abi.py',*[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,base,name),'Prior qualification changed: '+name)
    proof=r['runtime']
    require(isinstance(proof,dict) and set(proof)=={'kind','pr','source','path','sha256'} and proof['kind']=='android-tv-emulator' and type(proof['pr']) is int and proof['pr']>0 and isinstance(proof['source'],str) and SHA.fullmatch(proof['source']) and proof['path']==ROLLING_RUNTIME_PREFIX+str(proof['pr'])+'.json' and digest(proof['sha256']),'Missing exact reviewed runtime witness binding')
    w=blob(repo,source,proof['path'])
    require(w is not None and sha(w)==proof['sha256'],'Exact reviewed runtime witness bytes absent')
    witness=decode(w)
    require(isinstance(witness,dict) and set(witness)=={'source','apk_sha256','target','observed','screenshot_sha256','at'} and witness['source']==proof['source'] and digest(witness['apk_sha256']) and witness['target']=='disposable isolated x86_64 Android TV emulator, not physical hardware' and isinstance(witness['observed'],list) and len(witness['observed'])>=6 and all(isinstance(x,str) and x for x in witness['observed']) and isinstance(witness['screenshot_sha256'],dict) and len(witness['screenshot_sha256'])>=6 and all(digest(x) for x in witness['screenshot_sha256'].values()),'Incomplete reviewed emulator witness')
    control_delta=changed_bytes(repo,product,anchor);control_delta.pop(ROLLING,None)
    require(proof['path'] in control_delta and all(path in (ROLLING_CONTROL_PATHS|{proof['path']}) or routine_delta([path]) for path in control_delta) and control_delta==r['control_changes'],'Unreviewed rolling successor control bytes')
    native=latest_native_source(repo,anchor,source) if anchor!=source else None
    if native is not None:records['rolling_native']=native
    else:records.pop('rolling_native',None)
    ci=r['ci'];require(isinstance(ci,dict) and set(ci)=={'ui','docs'} and all(type(i) is int and i>0 for i in ci.values()) and len(set(ci.values()))==2,'Exact rolling product CI run IDs required')
    records['rolling_reviews']=[*records.get('rolling_reviews',[]),r]
    records['rolling_current']=source
    return mode,marker,records



# Sources updates must still pass exact normal UI/docs/native qualification.
# Automatic successor scope is deliberately narrower than the first reviewed
# feature integration: SDK pins, native engine, workflows, signing, locale and
# held journey/recording changes are not ordinary Sources changes.
def sources_delta(paths):
    return all(auto_native_delta([p]) or
               re.fullmatch(r'(?:lib|test)/audio_sources/[a-z0-9_]+\.dart',p) or
               re.fullmatch(r'android/audio-sources/(?:bridge|test)/[A-Za-z0-9_/]+\.(?:java|kt)',p) or
               re.fullmatch(r'android/app/src/(?:androidTest/java|githubPreview/(?:java|kotlin)|audioSources/(?:java|kotlin))/org/ocfproject/ocf/preview/(?:sources/)?(?:Source[A-Za-z]+|PortableSourceBackupCipher)\.(?:java|kt)',p)
               for p in paths)

def sources_change_digest(changes):
    return sha(json.dumps(changes,sort_keys=True,separators=(',',':')).encode())

def repair_receipt(raw):
    r=decode(raw)
    require(isinstance(r,dict) and set(r)=={'schema','scope','prior_anchor','apple_control_merge',
        'repair_pr','reviewed_feature','expected_platforms','apple_delta_sha256','repair_delta_sha256',
        'reviewed_control','control_delta_sha256'} and type(r['schema']) is int and r['schema']==1 and
        r['scope']==REPAIR_SCOPE and r['prior_anchor']==REPAIR_PRIOR and r['apple_control_merge']==REPAIR_APPLE and
        type(r['repair_pr']) is int and r['repair_pr']==REPAIR_PR and r['reviewed_feature']==REPAIR_FEATURE and
        r['expected_platforms']==SOURCES_ALL and r['apple_delta_sha256']==REPAIR_APPLE_DELTA and
        r['repair_delta_sha256']==REPAIR_FEATURE_DELTA,
        'Exact reviewed same-ABI repair receipt identity differs')
    require(isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and
            digest(r['control_delta_sha256']),'Missing separately reviewed repair control commit/digest')
    return r

def repair_parents(repo,source):
    row=command(repo,'rev-list','--parents','-n','1',source).decode().split()
    require(bool(row) and row[0]==source and all(SHA.fullmatch(v) for v in row),
            'Invalid exact repair commit ancestry')
    return row[1:]

def repair_tree(repo,source):
    tree=command(repo,'rev-parse',source+'^{tree}').decode().strip()
    require(SHA.fullmatch(tree) is not None,'Missing exact repair tree')
    return tree

def verify_repair_known_graph(repo):
    # Include the historical control classifier byte itself, not just its
    # allowed paths. No new blanket release-control exception is introduced.
    require(repair_tree(repo,REPAIR_PRIOR)==REPAIR_PRIOR_TREE and
            repair_tree(repo,REPAIR_APPLE)==repair_tree(repo,REPAIR_APPLE_HEAD)==REPAIR_APPLE_TREE and
            repair_parents(repo,REPAIR_APPLE)==[REPAIR_PRIOR,REPAIR_APPLE_HEAD] and
            repair_tree(repo,REPAIR_FEATURE)==REPAIR_FEATURE_TREE and
            repair_parents(repo,REPAIR_FEATURE)==[REPAIR_APPLE],
            'Exact prior Sources, historical Apple control or reviewed repair graph differs')
    historical=changed_bytes(repo,REPAIR_PRIOR,REPAIR_APPLE)
    repair=changed_bytes(repo,REPAIR_APPLE,REPAIR_FEATURE)
    require(len(historical)==14 and sources_change_digest(historical)==REPAIR_APPLE_DELTA,
            'Exact prior Apple control delta differs')
    require(set(repair)==REPAIR_FEATURE_PATHS and sources_change_digest(repair)==REPAIR_FEATURE_DELTA,
            'Exact reviewed SDK build-repair delta differs')

def selected_sources_repair(repo,source,raw,_depth):
    require(_depth<32,'Sources review chain exceeds reviewed bound')
    r=repair_receipt(raw)
    verify_repair_known_graph(repo)
    control=r['reviewed_control']
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',SOURCES_REPAIR).decode().strip()
    require(SHA.fullmatch(anchor) is not None and (anchor==source or ancestor(repo,anchor,source)),
            'Exact reviewed repair introduction missing')
    parents=repair_parents(repo,anchor)
    require(len(parents)==2 and parents[0]==REPAIR_APPLE,
            'Repair must use the actual normal two-parent reviewed main merge')
    head=parents[1]
    require(repair_parents(repo,control)==[REPAIR_FEATURE] and repair_parents(repo,head)==[control] and
            repair_tree(repo,anchor)==repair_tree(repo,head),'Exact reviewed repair control/head/merge topology differs')
    control_delta=changed_bytes(repo,REPAIR_FEATURE,control)
    require(set(control_delta)==REPAIR_CONTROL_PATHS and all(v['before'] is not None and v['after'] is not None and
            v['before']!=v['after'] for v in control_delta.values()) and
            sources_change_digest(control_delta)==r['control_delta_sha256'],
            'Unreviewed or altered repair control changes')
    receipt_delta=changed_bytes(repo,control,head)
    require(set(receipt_delta)=={SOURCES_REPAIR} and receipt_delta[SOURCES_REPAIR]=={'before':None,'after':sha(raw)} and
            blob(repo,anchor,SOURCES_REPAIR)==blob(repo,head,SOURCES_REPAIR)==raw,
            'Exact repair receipt must be the only change after independent control review')
    mode,marker,records=selected(repo,REPAIR_PRIOR,_depth+1)
    require(mode==PENDING and marker is not None and records.get('sources_review',{}).get('anchor')==REPAIR_PRIOR and
            records['sources_review']['expected_platforms']==SOURCES_ALL,
            'Exact prior all-six Sources qualification is required')
    # Keep every original activation, ABI and independent historical proof.
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,'packaging/android-release-abi-policy.json',
                 'packaging/android_release_abi.py',*[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,REPAIR_PRIOR,name),'Prior reviewed repair activation differs: '+name)
    # Preserve the original allowed successor scope after a genuine repair
    # anchor. No SDK, release-control or signing path is added to that scope.
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['sources_repair_review']={**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}
    return mode,marker,records

# One exact non-product control anchor; no generic successor exemption.
HISTORY_BASE='ff7156bad23fd247c2536ab3e828e9367910f77b'
HISTORY_BASE_TREE='50ac47d55daa9dc302b49f4ca7a01937afb346f9'
HISTORY_UNION='17340c43e64c03af61fa03f841fab94b895f42fc'
HISTORY_UNION_TREE='b7af9360db8b42bd5377ad29777844e94255c854'
HISTORY_UNION_DELTA='ced13172f5f06b4d22b725e17452a2ee4e35c4bda42db76c8f3ac86e83b115cc'
HISTORY_PRIOR_RECEIPT='c4b418c3f47375a8bb94dd19d9e9e24d825fc5ad9b634e2528dbd40ebc51a4d3'
HISTORY_ORIGINAL_HEADS=('736bc77b997e36c7717e15aaf97bd5f5c1df5245','ff6e901bad3f7c5c545f951a6d562e9e7d054435')
HISTORY_PR=633
# GitHub preserves this exact PR's opening base SHA after a normal merge.
# Its immutable normal merge has HISTORY_BASE as first parent, verified below.
HISTORY_MERGED='27e10cdf812108fca4da4a0b78b5004f0153b13f'
HISTORY_MERGED_HEAD='7f12b24730d333383b8a268c49f882061006b274'
HISTORY_MERGED_TREE='8a04009cd007d45c1e618641a58c157a7abc5d1b'
HISTORY_OPEN_BASE='a42079fbc6c92a9db13de564ff4b4b5f0543082f'
HISTORY_BASE_SECOND_PARENT='5962d8a9ae8e865169d2e60212f3f023f280dffc'
HISTORY_RECEIPT='packaging/guided-android-reviewed-play-history-control.json'
HISTORY_SCOPE='exact-reviewed-inactive-play-history-control'
HISTORY_RECOVERY_SCOPE='exact-reviewed-384-public-history-freeze-recovery'
HISTORY_RECOVERY_TAG='v0.1.0-alpha.384'
HISTORY_RECOVERY_RUN=53219469010
HISTORY_RECOVERY_JOBS={
    164806411616:('plan','success'),
    164813502778:('tag','success'),
    164813502873:('Wait for exact protected-main Play readiness','success'),
    164813505445:('Freeze a no-publish changelog fixture','skipped'),
    164813540387:('Freeze the release notes before building','failure'),
    164813719560:('Android unsigned ${{ matrix.format }} signing input','skipped'),
    164813719767:('Linux amd64 Debian package','skipped'),
    164813720180:('Windows x64 portable ZIP','skipped'),
    164813720223:('Verify hosted desktop packages for promotion','skipped'),
    164813720578:('Publish only verified desktop installers from main','skipped'),
    164813721049:('Windows per-user Setup from verified same-run ZIP','skipped'),
    164813721167:('Confirm complete immutable published history','skipped'),
    164813721923:('Append only verified Windows Setup to the existing public release','skipped'),
}
HISTORY_CONTROL_PATHS=frozenset({ROLLING_POLICY,ROLLING_TEST,'packaging/sync-repository-changelog.py'})

HISTORY_METADATA_RECEIPT='packaging/guided-android-reviewed-history-pr-metadata.json'
HISTORY_METADATA_SCOPE='exact-reviewed-history-pr-opening-base-correction'
HISTORY_METADATA_NOTE='release-notes/fragments/fix-reviewed-merge-metadata.txt'
HISTORY_METADATA_PATHS=frozenset({ROLLING_POLICY,ROLLING_TEST,HISTORY_METADATA_NOTE,'release-notes/localized-fragments.json'})
HISTORY_METADATA_FAILED_RUN=53225198397
HISTORY_METADATA_FAILED_JOBS={
    164825047745:('plan','failure'),
    164825194955:('Wait for exact protected-main Play readiness','skipped'),
    164825196059:('Linux amd64 Debian package','skipped'),
    164825196089:('Freeze a no-publish changelog fixture','skipped'),
    164825196123:('Windows x64 portable ZIP','skipped'),
    164825196614:('tag','skipped'),
    164825196648:('Verify hosted desktop packages for promotion','skipped'),
    164825196798:('Freeze the release notes before building','skipped'),
    164825197697:('Publish only verified desktop installers from main','skipped'),
    164825197762:('Windows per-user Setup from verified same-run ZIP','skipped'),
    164825197886:('Android unsigned ${{ matrix.format }} signing input','skipped'),
    164825198173:('Append only verified Windows Setup to the existing public release','skipped'),
    164825198554:('Confirm complete immutable published history','skipped'),
}


def history_receipt(raw):
    r=decode(raw)
    require(isinstance(r,dict) and set(r)=={'schema','scope','base','union','union_tree','union_delta_sha256',
            'prior_repair_sha256','pr','platforms','reviewed_control','control_delta_sha256'} and
            type(r['schema']) is int and r['schema']==1 and r['scope'] in (HISTORY_SCOPE,HISTORY_RECOVERY_SCOPE) and
            r['base']==HISTORY_BASE and r['union']==HISTORY_UNION and r['union_tree']==HISTORY_UNION_TREE and
            r['union_delta_sha256']==HISTORY_UNION_DELTA and r['prior_repair_sha256']==HISTORY_PRIOR_RECEIPT and
            type(r['pr']) is int and r['pr']==HISTORY_PR and r['platforms']==SOURCES_ALL and
            isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and
            digest(r['control_delta_sha256']),'Invalid exact Play/history control receipt')
    return r


def history_control_graph(git,anchor,raw):
    """Exact local object binding, not a release admission or a remote review."""
    r=history_receipt(raw)
    def parents(rev):
        row=git('rev-list','--parents','-n','1',rev).decode().split()
        require(bool(row) and row[0]==rev and all(SHA.fullmatch(x) for x in row),'Invalid exact history ancestry')
        return row[1:]
    def tree(rev):
        value=git('rev-parse',rev+'^{tree}').decode().strip()
        require(SHA.fullmatch(value),'Invalid exact history tree')
        return value
    def data(rev,path):
        row=git('ls-tree','-z',rev,'--',path)
        if not row:return None
        item=re.fullmatch(rb'100644 blob ([a-f0-9]{40})\t'+re.escape(path.encode())+rb'\0',row)
        require(item is not None,'Unexpected mode in exact history control: '+path)
        return git('cat-file','blob',item[1].decode())
    def delta(base,head):
        paths=set(git('diff','--no-renames','--name-only','-z',base,head).decode().strip('\0').split('\0'))-{''}
        return {p:{'before':None if (a:=data(base,p)) is None else sha(a),
                   'after':None if (b:=data(head,p)) is None else sha(b)} for p in sorted(paths)}
    require(tree(HISTORY_BASE)==HISTORY_BASE_TREE and tree(HISTORY_UNION)==HISTORY_UNION_TREE,
            'Known exact history union tree differs')
    for prior in (HISTORY_BASE,*HISTORY_ORIGINAL_HEADS):
        require(git('merge-base',prior,HISTORY_UNION).decode().strip()==prior,'Known history union ancestry differs')
    known=delta(HISTORY_BASE,HISTORY_UNION)
    require(len(known)==29 and sources_change_digest(known)==HISTORY_UNION_DELTA,'Known exact history union delta differs')
    control=r['reviewed_control']; ps=parents(anchor)
    require(len(ps)==2 and ps[0]==HISTORY_BASE,'Exact history normal merge base differs')
    head=ps[1]
    require(parents(control)==[HISTORY_UNION] and parents(head)==[control] and tree(anchor)==tree(head),
            'Exact reviewed history control/head/merge topology differs')
    changes=delta(HISTORY_UNION,control)
    require(set(changes)==HISTORY_CONTROL_PATHS and all(v['before'] and v['after'] and v['before']!=v['after'] for v in changes.values())
            and sources_change_digest(changes)==r['control_delta_sha256'],'Unreviewed or altered history control changes')
    require(delta(control,head)=={HISTORY_RECEIPT:{'before':None,'after':sha(raw)}} and
            data(anchor,HISTORY_RECEIPT)==data(head,HISTORY_RECEIPT)==raw,
            'Exact history receipt-only head required')
    require(data(anchor,SOURCES_REPAIR)==data(HISTORY_BASE,SOURCES_REPAIR) and
            sha(data(anchor,SOURCES_REPAIR))==HISTORY_PRIOR_RECEIPT,'Prior exact repair receipt differs')
    return {**r,'anchor':anchor,'head':head,'tree':tree(anchor)}


def selected_history_control(repo,source,raw,_depth):
    require(_depth<32,'History review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',HISTORY_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Exact history anchor missing')
    r=history_control_graph(lambda *args:command(repo,*args),anchor,raw)
    mode,marker,records=selected(repo,HISTORY_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('rolling_native')==HISTORY_BASE and
            records.get('rolling_current')==HISTORY_BASE and
            records.get('sources_review',{}).get('expected_platforms')==SOURCES_ALL,
            'Prior exact all-six repair admission required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,'packaging/android-release-abi-policy.json',
                 'packaging/android_release_abi.py',*[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,HISTORY_BASE,name),'Prior reviewed history activation differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    # Only the separately reviewed failed-freeze recovery scope may build a
    # fresh version on this exact normal merge. It must observe actual native
    # QA on the new source, not reuse the base's installed witness as its own.
    fallback=anchor if r['scope']==HISTORY_RECOVERY_SCOPE else HISTORY_BASE
    records['rolling_native']=native if native is not None else fallback
    records['rolling_current']=source
    records['history_control_review']=r
    return mode,marker,records


def history_metadata_graph(repo,anchor,raw):
    r=decode(raw)
    require(isinstance(r,dict) and set(r)=={'schema','scope','base','pr','reviewed_control','control_delta_sha256'} and
            type(r['schema']) is int and r['schema']==1 and r['scope']==HISTORY_METADATA_SCOPE and
            r['base']==HISTORY_MERGED and type(r['pr']) is int and r['pr']>635 and
            isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
            'Invalid independently reviewed history metadata correction receipt')
    require(repair_tree(repo,HISTORY_MERGED)==HISTORY_MERGED_TREE and
            repair_parents(repo,HISTORY_MERGED)==[HISTORY_BASE,HISTORY_MERGED_HEAD],
            'Known exact prior history merge differs')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==HISTORY_MERGED,'Exact metadata correction normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[HISTORY_MERGED] and repair_parents(repo,head)==[control] and
            repair_tree(repo,anchor)==repair_tree(repo,head),'Exact metadata correction merge topology differs')
    changes=changed_bytes(repo,HISTORY_MERGED,control)
    require(set(changes)==HISTORY_METADATA_PATHS and changes[HISTORY_METADATA_NOTE]['before'] is None and
            all(v['after'] and v['after']!=v['before'] for v in changes.values()) and
            all(changes[p]['before'] for p in HISTORY_METADATA_PATHS-{HISTORY_METADATA_NOTE}) and
            sources_change_digest(changes)==r['control_delta_sha256'],'Unreviewed exact history metadata correction bytes')
    for path in HISTORY_METADATA_PATHS|{HISTORY_METADATA_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),
                'Unsafe metadata correction source mode: '+path)
    require(changed_bytes(repo,control,head)=={HISTORY_METADATA_RECEIPT:{'before':None,'after':sha(raw)}} and
            blob(repo,head,HISTORY_METADATA_RECEIPT)==blob(repo,anchor,HISTORY_METADATA_RECEIPT)==raw,
            'Exact metadata correction receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_history_metadata(repo,source,raw,_depth):
    require(_depth<32,'History metadata review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',HISTORY_METADATA_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),
            'Exact metadata correction anchor missing')
    r=history_metadata_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,HISTORY_MERGED,_depth+1)
    require(mode==PENDING and marker is not None and records.get('rolling_native')==HISTORY_MERGED and
            records.get('rolling_current')==HISTORY_MERGED and
            records.get('history_control_review',{}).get('scope')==HISTORY_RECOVERY_SCOPE and
            records['history_control_review']['anchor']==HISTORY_MERGED,
            'Prior exact history recovery admission required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,
                 'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
                 *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,HISTORY_MERGED,name),'Prior reviewed history activation differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['history_metadata_review']=r
    return mode,marker,records


# Exact independently reviewed combined desktop product. This route selects a
# protected candidate only; current package, native Sources/guided and
# standard-account Windows Setup gates remain in the normal release workflow.
# No active review receipt is created by this control implementation.
DESKTOP_RECEIPT='packaging/guided-android-reviewed-current-desktop-parity.json'
DESKTOP_SCOPE='exact-reviewed-current-desktop-parity-candidate'
DESKTOP_BASE='b6eaf9cfc450e9956918d0f54474f368533e62d5'
DESKTOP_BASE_TREE='051f55dede58b0c84ec78c8051133d798a5c1f68'
DESKTOP_HELD='82f4ce654cf655eeeb67db1153507a66f4ea7529'
DESKTOP_HELD_TREE='635f1bc0c21c1c07ba5080732e7171c0825ec720'
DESKTOP_HELD_DELTA='db8025e2b27c64a95e1b571c4c76f82d42b75983b1ee76ca9c18abc74e54fe4a'
# Historical held activation remains separately verified; it is not the
# final candidate, and its digest cannot authorize the subsequent product.
DESKTOP_ACTIVATED='6789ae6ec45ceae665409d1bd3ee3a250aae297b'
DESKTOP_ACTIVATED_TREE='4082bbb68830829f8db77417b67fdde8f5c18899'
DESKTOP_ACTIVATED_DELTA='d623fe36ff4e51e9cd8a477de558493b4efdbc27d1fa5cc94250b7b5c7fd34b1'
DESKTOP_ACTIVATION_DELTA='48ca0c7f32d88f5cadd691f7f46ed28e179616fecc0fbf7bc1b9d06410cc20ff'
DESKTOP_COMBINED='a0b464287e6cd9bbb6c7cf1a732d8eded86dbe4a'
DESKTOP_COMBINED_TREE='db645f684e17fb4d4d1026c6e244b9ab0015d4c4'
DESKTOP_COMBINED_DELTA='4eb87dfbca59eb4e422982a006922630d67519f4741b50c238d4a161c5103558'
DESKTOP_CORRECTED='ed72fb4829d818a161d3ec3ecd7953b046719439'
DESKTOP_CORRECTED_TREE='adf23ed1851acd8a77da2dc1d0af5498d1bae2a7'
DESKTOP_CORRECTED_DELTA='0e81bc8adc1af0d588c3fddbc60a3ea622a59f8a6faea38a0bc19e8142a7d232'
# Explicitly unbound local draft: replace all five values only after the exact
# final product (including Play note inputs) is independently reviewed. Never
# derive policy constants from a supplied receipt, arbitrary descendant or old
# activation evidence. Until bound, desktop_graph refuses ALL receipts.
DESKTOP_PRODUCT='52789b2d4b2b05a58c00dd558a6c0a09f0c6b12d'
DESKTOP_PRODUCT_TREE='d811ad3510e89331b3f0fb07de3b1b95191a8e1f'
DESKTOP_PRODUCT_DELTA='0e307e9754a8a6b04af8753008d3bc42f64925942b43930510c6a6f47fe979fd'
DESKTOP_PRODUCT_PARENT='7f390d387c89c42503dde8c8729323af0b9bf7e5'
DESKTOP_PRODUCT_COUNT=143
DESKTOP_SOURCE_FEATURE='24597ff56a4cb3cb17e3d3ea90300f9e1fffff2a'
DESKTOP_GATES=('packaging/ordinary-release-capabilities.json','packaging/desktop-sources-ordinary-review.json')
DESKTOP_CONTROL_PATHS=frozenset({ROLLING_POLICY,ROLLING_TEST})
DESKTOP_PLATFORMS=['linux-x64','windows-x64']


def desktop_graph(repo,anchor,raw):
    require(all(isinstance(v,str) and SHA.fullmatch(v) for v in
                (DESKTOP_PRODUCT,DESKTOP_PRODUCT_TREE,DESKTOP_PRODUCT_PARENT)) and
            digest(DESKTOP_PRODUCT_DELTA) and type(DESKTOP_PRODUCT_COUNT) is int and
            1<=DESKTOP_PRODUCT_COUNT<=600,
            'Final independently reviewed desktop product is not bound')
    r=decode(raw)
    require(isinstance(r,dict) and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256',
            'reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
            type(r['schema']) is int and r['schema']==1 and r['scope']==DESKTOP_SCOPE and
            r['base']==DESKTOP_BASE and r['reviewed_product']==DESKTOP_PRODUCT and
            r['product_delta_sha256']==DESKTOP_PRODUCT_DELTA and type(r['pr']) is int and r['pr']>636 and
            r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
            isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
            'Invalid independently reviewed combined desktop candidate receipt')
    require(repair_tree(repo,DESKTOP_BASE)==DESKTOP_BASE_TREE and repair_tree(repo,DESKTOP_HELD)==DESKTOP_HELD_TREE and
            repair_parents(repo,DESKTOP_HELD)==[DESKTOP_BASE,'7f6f81d4fe38433485ca94145066557d8b846741'] and
            repair_tree(repo,DESKTOP_ACTIVATED)==DESKTOP_ACTIVATED_TREE and repair_parents(repo,DESKTOP_ACTIVATED)==[DESKTOP_HELD] and
            repair_tree(repo,DESKTOP_COMBINED)==DESKTOP_COMBINED_TREE and repair_parents(repo,DESKTOP_COMBINED)==[DESKTOP_ACTIVATED] and
            repair_tree(repo,DESKTOP_CORRECTED)==DESKTOP_CORRECTED_TREE and repair_parents(repo,DESKTOP_CORRECTED)==[DESKTOP_COMBINED] and
            ancestor(repo,DESKTOP_SOURCE_FEATURE,DESKTOP_ACTIVATED) and
            repair_tree(repo,DESKTOP_PRODUCT)==DESKTOP_PRODUCT_TREE and repair_parents(repo,DESKTOP_PRODUCT)==[DESKTOP_PRODUCT_PARENT] and
            (DESKTOP_PRODUCT==DESKTOP_CORRECTED or ancestor(repo,DESKTOP_CORRECTED,DESKTOP_PRODUCT)),
            'Known exact desktop candidate ancestry/tree differs')
    held=changed_bytes(repo,DESKTOP_BASE,DESKTOP_HELD)
    activated=changed_bytes(repo,DESKTOP_BASE,DESKTOP_ACTIVATED)
    activation=changed_bytes(repo,DESKTOP_HELD,DESKTOP_ACTIVATED)
    # Final comparisons always start at the actual main base. The 42 discarded
    # unpublished branch-only notes had never existed on that base; their removal
    # cannot justify a deletion exception in changed_bytes or weaker admission.
    combined=changed_bytes(repo,DESKTOP_BASE,DESKTOP_COMBINED)
    corrected=changed_bytes(repo,DESKTOP_BASE,DESKTOP_CORRECTED)
    product=changed_bytes(repo,DESKTOP_BASE,DESKTOP_PRODUCT)
    require(len(held)==152 and sources_change_digest(held)==DESKTOP_HELD_DELTA and
            len(activated)==154 and sources_change_digest(activated)==DESKTOP_ACTIVATED_DELTA and
            set(activation)==set(DESKTOP_GATES)|{'release-notes/fragments/install-prepare-current-desktop-parity-candidate.txt',
                'release-notes/localized-fragments.json','packaging/tests/test_desktop_sources_ordinary_release.py',
                'packaging/tests/test_ordinary_release_wiring.py'} and sources_change_digest(activation)==DESKTOP_ACTIVATION_DELTA and
            len(combined)==165 and sources_change_digest(combined)==DESKTOP_COMBINED_DELTA and
            len(corrected)==121 and sources_change_digest(corrected)==DESKTOP_CORRECTED_DELTA and
            len(product)==DESKTOP_PRODUCT_COUNT and sources_change_digest(product)==DESKTOP_PRODUCT_DELTA,
            'Exact independently reviewed desktop product bytes differ')
    require(decode(blob(repo,DESKTOP_PRODUCT,DESKTOP_GATES[0])).get('desktop_guided')=='qualified-current-package-v1' and
            decode(blob(repo,DESKTOP_PRODUCT,DESKTOP_GATES[1]))=={'schema':1,'activation':'reviewed-ordinary','reviewed_feature':DESKTOP_SOURCE_FEATURE},
            'Exact ordinary desktop candidate capabilities differ')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==DESKTOP_BASE,'Exact desktop candidate normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[DESKTOP_PRODUCT] and repair_parents(repo,head)==[control] and
            repair_tree(repo,anchor)==repair_tree(repo,head),'Exact desktop candidate normal merge topology differs')
    changes=changed_bytes(repo,DESKTOP_PRODUCT,control)
    require(set(changes)==DESKTOP_CONTROL_PATHS and all(v['before'] and v['after'] and v['before']!=v['after'] for v in changes.values()) and
            sources_change_digest(changes)==r['control_delta_sha256'],'Unreviewed exact desktop control bytes')
    for path in DESKTOP_CONTROL_PATHS|{DESKTOP_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe desktop review source mode: '+path)
    require(changed_bytes(repo,control,head)=={DESKTOP_RECEIPT:{'before':None,'after':sha(raw)}} and
            blob(repo,head,DESKTOP_RECEIPT)==blob(repo,anchor,DESKTOP_RECEIPT)==raw,'Exact desktop receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_desktop(repo,source,raw,_depth):
    require(_depth<32,'Desktop review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',DESKTOP_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Exact desktop candidate anchor missing')
    r=desktop_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,DESKTOP_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('rolling_native')==DESKTOP_BASE and
            records.get('rolling_current')==DESKTOP_BASE and records.get('history_metadata_review',{}).get('anchor')==DESKTOP_BASE and
            records.get('sources_review',{}).get('expected_platforms')==SOURCES_ALL,
            'Prior exact history/current all-six Sources candidate admission required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
                 'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
                 *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,DESKTOP_BASE,name),'Prior reviewed candidate qualification differs: '+name)
    for name in DESKTOP_GATES:
        require(blob(repo,source,name)==blob(repo,DESKTOP_PRODUCT,name),'Exact reviewed desktop capabilities differ: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['desktop_review']=r
    return mode,marker,records


# Exact Apple successor control: reviewed current desktop main, Apple proof
# ancestry, the two desktop release fixes and full compact note inputs.
# Never infer pins from a receipt or draft.
APPLE_SUCCESSOR_RECEIPT='packaging/guided-android-reviewed-current-apple-successor.json'
APPLE_SUCCESSOR_SCOPE='exact-reviewed-current-apple-successor-candidate'
APPLE_SUCCESSOR_BASE='c196a0cd824bceceed1872aa8ab0c38f73a20029'
APPLE_SUCCESSOR_BASE_TREE='c006556af9c40990d5ebe90f07c009acefe52076'
APPLE_SUCCESSOR_PRODUCT='3308e314d3e9d14162db384b3942e98bd36197c9'
APPLE_SUCCESSOR_PRODUCT_TREE='f5d43a0df31b6f1520375655557f6847e98e3dd0'
APPLE_SUCCESSOR_PRODUCT_DELTA='fe46ead8f18a2054387d1111d6e9c54525f835ce71655fa98c68fdb88538d5b3'
APPLE_SUCCESSOR_PRODUCT_COUNT=118
# Preserve only the actual original Apple proof source ancestry, not the
# superseded desktop #637 draft or its proposed control receipt.
APPLE_SUCCESSOR_PROOF_PARENT='59b11f06d05cac251ec03c8e9adf45f4476dd1b3'
APPLE_SUCCESSOR_PROOF_TREE='6db79c7d556c6e6c5383596dfa96b97fce096cce'
APPLE_SUCCESSOR_DESKTOP_PR=638
APPLE_SUCCESSOR_CONTROL_PATHS=frozenset({ROLLING_POLICY,ROLLING_TEST})
APPLE_SUCCESSOR_CAP='packaging/apple/production-feature-capabilities.json'
APPLE_SUCCESSOR_POLICY='packaging/apple/ordinary-guided-store-candidate-policy.json'
APPLE_SUCCESSOR_ROUTES=('ios-testflight','macos-store')
APPLE_SUCCESSOR_EVIDENCE='packaging/evidence/ordinary-apple-guided/'
APPLE_SUCCESSOR_INPUTS=(APPLE_SUCCESSOR_CAP,APPLE_SUCCESSOR_POLICY,
    'packaging/apple/ordinary-guided-store-candidate.py','packaging/apple/ordinary-apple-sources-proof.py',
    *[APPLE_SUCCESSOR_EVIDENCE+route+suffix for route in APPLE_SUCCESSOR_ROUTES
      for suffix in ('-host.zip','-provider.json','-sources.zip','-sources-provider.json')])


def apple_successor_graph(repo,anchor,raw):
    require(all(isinstance(v,str) and SHA.fullmatch(v) for v in
        (APPLE_SUCCESSOR_BASE,APPLE_SUCCESSOR_BASE_TREE,APPLE_SUCCESSOR_PRODUCT,APPLE_SUCCESSOR_PRODUCT_TREE)) and
        digest(APPLE_SUCCESSOR_PRODUCT_DELTA) and type(APPLE_SUCCESSOR_PRODUCT_COUNT) is int and
        1<=APPLE_SUCCESSOR_PRODUCT_COUNT<=600,'Final independently reviewed Apple successor source is not bound')
    r=decode(raw)
    require(isinstance(r,dict) and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256',
        'reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==APPLE_SUCCESSOR_SCOPE and
        r['base']==APPLE_SUCCESSOR_BASE and r['reviewed_product']==APPLE_SUCCESSOR_PRODUCT and
        r['product_delta_sha256']==APPLE_SUCCESSOR_PRODUCT_DELTA and type(r['pr']) is int and r['pr']>APPLE_SUCCESSOR_DESKTOP_PR and
        r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
        'Invalid independently reviewed Apple successor receipt')
    require(repair_tree(repo,APPLE_SUCCESSOR_BASE)==APPLE_SUCCESSOR_BASE_TREE and
        repair_tree(repo,APPLE_SUCCESSOR_PRODUCT)==APPLE_SUCCESSOR_PRODUCT_TREE and
        repair_tree(repo,APPLE_SUCCESSOR_PROOF_PARENT)==APPLE_SUCCESSOR_PROOF_TREE and
        repair_parents(repo,APPLE_SUCCESSOR_PRODUCT)==[APPLE_SUCCESSOR_BASE,APPLE_SUCCESSOR_PROOF_PARENT],
        'Exact Apple successor product ancestry or tree differs')
    delta=changed_bytes(repo,APPLE_SUCCESSOR_BASE,APPLE_SUCCESSOR_PRODUCT)
    require(len(delta)==APPLE_SUCCESSOR_PRODUCT_COUNT and sources_change_digest(delta)==APPLE_SUCCESSOR_PRODUCT_DELTA,
        'Exact independently reviewed Apple successor product bytes differ')
    require(decode(blob(repo,APPLE_SUCCESSOR_PRODUCT,APPLE_SUCCESSOR_CAP))=={'schema':1,'routes':{k:{'sources':True,'guided':True} for k in APPLE_SUCCESSOR_ROUTES}},
        'Exact independently reviewed Apple parity candidates differ')
    policy=decode(blob(repo,APPLE_SUCCESSOR_PRODUCT,APPLE_SUCCESSOR_POLICY))
    require(type(policy) is dict and set(policy)=={'schema','routes'} and type(policy['schema']) is int and policy['schema']==1 and
        set(policy['routes'])==set(APPLE_SUCCESSOR_ROUTES),'Exact reviewed ordinary Apple candidate policy differs')
    for route in APPLE_SUCCESSOR_ROUTES:
        pin=policy['routes'][route];require(type(pin) is dict and type(pin.get('sources_evidence')) is dict,'Missing reviewed Apple proof pin')
        for suffix,h in (('-host.zip',pin.get('artifact_sha256')),('-provider.json',pin.get('provider_metadata_sha256')),
            ('-sources.zip',pin['sources_evidence'].get('artifact_sha256')),('-sources-provider.json',pin['sources_evidence'].get('provider_metadata_sha256'))):
            value=blob(repo,APPLE_SUCCESSOR_PRODUCT,APPLE_SUCCESSOR_EVIDENCE+route+suffix)
            require(value is not None and digest(h) and sha(value)==h,'Exact retained reviewed Apple proof archive differs')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==APPLE_SUCCESSOR_BASE,'Exact Apple candidate normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[APPLE_SUCCESSOR_PRODUCT] and repair_parents(repo,head)==[control] and
        repair_tree(repo,anchor)==repair_tree(repo,head),'Exact Apple candidate normal merge topology differs')
    control_delta=changed_bytes(repo,APPLE_SUCCESSOR_PRODUCT,control)
    require(set(control_delta)==APPLE_SUCCESSOR_CONTROL_PATHS and all(v['before'] and v['after'] and v['before']!=v['after'] for v in control_delta.values()) and
        sources_change_digest(control_delta)==r['control_delta_sha256'],'Unreviewed exact Apple successor control bytes')
    for path in APPLE_SUCCESSOR_CONTROL_PATHS|{APPLE_SUCCESSOR_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Apple successor review source mode: '+path)
    require(changed_bytes(repo,control,head)=={APPLE_SUCCESSOR_RECEIPT:{'before':None,'after':sha(raw)}} and
        blob(repo,head,APPLE_SUCCESSOR_RECEIPT)==blob(repo,anchor,APPLE_SUCCESSOR_RECEIPT)==raw,'Exact Apple successor receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_apple_successor(repo,source,raw,_depth):
    require(_depth<32,'Apple successor review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',APPLE_SUCCESSOR_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Exact Apple successor anchor missing')
    r=apple_successor_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,APPLE_SUCCESSOR_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('desktop_review',{}).get('pr')==APPLE_SUCCESSOR_DESKTOP_PR and
        records.get('rolling_current')==APPLE_SUCCESSOR_BASE and records.get('rolling_native') is not None,
        'Actual prior reviewed desktop/Play admission required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,APPLE_SUCCESSOR_BASE,name),'Prior reviewed candidate qualification differs: '+name)
    for name in APPLE_SUCCESSOR_INPUTS:
        require(blob(repo,source,name)==blob(repo,APPLE_SUCCESSOR_PRODUCT,name),'Exact reviewed Apple successor input differs: '+name)
    prior_native=records['rolling_native']
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['apple_successor_review']={**r,'prior_native':prior_native}
    return mode,marker,records



# Exact reviewed Apple projection and Windows toolchain correction after #640. The Apple-facing
# product bytes and all original runtime evidence are retained; the whole
# application projection also covers two independently reviewed desktop-only
# build wrappers, so the immutable published product must carry fresh pins.
# The Windows release-only toolchain split and its exact note review are
# outside this Apple product-tree domain, but are separately byte-bound.
# Neither this receipt nor its hashes authorizes signing or provider action.
APPLE_PROJECTION_RECEIPT='packaging/guided-android-reviewed-apple-projection-refresh.json'
APPLE_PROJECTION_SCOPE='exact-reviewed-apple-projection-refresh-candidate'
APPLE_PROJECTION_BASE='a2717347be39e84ebc54de4d9435904458bce960'
APPLE_PROJECTION_BASE_TREE='636897c49d7fb991ac9e0c0478d96d4dc9634e44'
APPLE_PROJECTION_PRODUCT='1df5a83ee78e9eeb15656529bae1f806143b6c85'
APPLE_PROJECTION_PRODUCT_TREE='c55c04786bf024e3221a193210926782df6220ac'
APPLE_PROJECTION_PRODUCT_DELTA='fad92834b6c529423da25f943245b38eedbff03e76826feddf4609806967a1ea'
APPLE_PROJECTION_PREVIOUS_PR=640
APPLE_PROJECTION_PRODUCT_PATHS=frozenset({APPLE_SUCCESSOR_POLICY,
    '.github/workflows/app-release-candidates.yml',
    'packaging/windows-sources-sdk-artifact.py',
    'packaging/tests/test_windows_sources_sdk_artifact.py',
    'packaging/tests/test_desktop_sources_ordinary_release.py',
    'release-notes/fragments/install-apple-windows-parity-toolchain.txt',
    'release-notes/localized-fragments.json',
    'release-notes/play-cumulative-compact/afaa51bca5ffc0a0344d46b6fb54d7bf68f48dad0ebff5be06ad04fd3c0b17a4.json',
    'release-notes/play-cumulative-compound/c491b395362cf7c892f0a75db2e1bec81920d8544f59ffd6bb375cf0b65968e8.json'})
APPLE_PROJECTION_CONTROL_PATHS=frozenset({ROLLING_POLICY,ROLLING_TEST})
# Exactly the ordinary Apple source-projection domain. Do not exclude the
# desktop-only wrappers or derive an expected digest from a receipt.
APPLE_PROJECTION_PATHS=('lib','native','pubspec.yaml','pubspec.lock','docs/third-party',
    'android/app/src/stillwater/assets','packaging/audio-sources',
    'packaging/prepare-apple-guided-visual.py','packaging/check-guided-release-content.py',
    'packaging/apple/guided-delivery-admission.py','packaging/apple/production-feature-plumbing.py',
    'packaging/apple/ordinary-guided-store-candidate.py','packaging/apple/ordinary-apple-sources-proof.py',
    APPLE_SUCCESSOR_CAP,'packaging/apple/prepare-production.py','packaging/apple/signed-mac-sources-ui',
    'packaging/apple/signing.sh','packaging/apple/mac-app-store-signing-core-v2.sh')
APPLE_PROJECTION_PLATFORMS={'ios-testflight':'ios','macos-store':'macos'}
APPLE_PROJECTION_OLD={'ios-testflight':'456a229aaaae55d5fc02b2087a71e6b6488cc36d1de1f4431cbb3f952aaaacb5',
    'macos-store':'858fc875656c6ddd521f315e4824884cc61ce1ff045952fad14ab4f0655f3274'}
APPLE_PROJECTION_NEW={'ios-testflight':'0e4c5a71a4cb49204ad4a3c555b1675a97b59f96c4b450effbf09eaa2e585090',
    'macos-store':'eec60fb542e1cc33385cd9cbde1c160d208b61f51319dd52b83eaa698000d08a'}


def apple_projection_policy(repo,base,product):
    previous=decode(blob(repo,base,APPLE_SUCCESSOR_POLICY))
    corrected=decode(blob(repo,product,APPLE_SUCCESSOR_POLICY))
    require(type(previous) is dict and set(previous)=={'schema','routes'} and
        type(previous['schema']) is int and previous['schema']==1 and set(previous['routes'])==set(APPLE_PROJECTION_PLATFORMS),
        'Exact prior Apple candidate policy differs')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        prior=previous['routes'][route]
        require(type(prior) is dict and prior.get('product_projection_sha256')==APPLE_PROJECTION_OLD[route],
            'Prior reviewed Apple projection pin differs')
        old_tree=command(repo,'ls-tree','-r','-z',base,'--',*APPLE_PROJECTION_PATHS,platform)
        new_tree=command(repo,'ls-tree','-r','-z',product,'--',*APPLE_PROJECTION_PATHS,platform)
        require(bool(old_tree) and new_tree==old_tree and sha(new_tree)==APPLE_PROJECTION_NEW[route],
            'Apple projection refresh differs from actual reviewed product tree')
        prior['product_projection_sha256']=APPLE_PROJECTION_NEW[route]
    require(corrected==previous,'Apple projection refresh changes more than the two reviewed hashes')
    for name in APPLE_SUCCESSOR_INPUTS:
        if name!=APPLE_SUCCESSOR_POLICY:
            require(blob(repo,product,name)==blob(repo,base,name),'Apple source/evidence input changed: '+name)


def apple_projection_graph(repo,anchor,raw):
    require(all(isinstance(v,str) and SHA.fullmatch(v) for v in
        (APPLE_PROJECTION_BASE,APPLE_PROJECTION_BASE_TREE,APPLE_PROJECTION_PRODUCT,APPLE_PROJECTION_PRODUCT_TREE)) and
        digest(APPLE_PROJECTION_PRODUCT_DELTA),'Final independently reviewed Apple projection product is not bound')
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256',
        'reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==APPLE_PROJECTION_SCOPE and
        r['base']==APPLE_PROJECTION_BASE and r['reviewed_product']==APPLE_PROJECTION_PRODUCT and
        r['product_delta_sha256']==APPLE_PROJECTION_PRODUCT_DELTA and type(r['pr']) is int and r['pr']>APPLE_PROJECTION_PREVIOUS_PR and
        r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
        'Invalid independently reviewed Apple projection receipt')
    require(repair_tree(repo,APPLE_PROJECTION_BASE)==APPLE_PROJECTION_BASE_TREE and
        repair_tree(repo,APPLE_PROJECTION_PRODUCT)==APPLE_PROJECTION_PRODUCT_TREE and
        repair_parents(repo,APPLE_PROJECTION_PRODUCT)==[APPLE_PROJECTION_BASE],
        'Exact Apple projection product ancestry or tree differs')
    delta=changed_bytes(repo,APPLE_PROJECTION_BASE,APPLE_PROJECTION_PRODUCT)
    require(set(delta)==APPLE_PROJECTION_PRODUCT_PATHS and sources_change_digest(delta)==APPLE_PROJECTION_PRODUCT_DELTA,
        'Exact independently reviewed Apple projection product bytes differ')
    apple_projection_policy(repo,APPLE_PROJECTION_BASE,APPLE_PROJECTION_PRODUCT)
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==APPLE_PROJECTION_BASE,'Exact Apple projection normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[APPLE_PROJECTION_PRODUCT] and repair_parents(repo,head)==[control] and
        repair_tree(repo,anchor)==repair_tree(repo,head),'Exact Apple projection normal merge topology differs')
    control_delta=changed_bytes(repo,APPLE_PROJECTION_PRODUCT,control)
    require(set(control_delta)==APPLE_PROJECTION_CONTROL_PATHS and all(v['before'] and v['after'] and v['before']!=v['after'] for v in control_delta.values()) and
        sources_change_digest(control_delta)==r['control_delta_sha256'],'Unreviewed exact Apple projection control bytes')
    for path in APPLE_PROJECTION_PRODUCT_PATHS|APPLE_PROJECTION_CONTROL_PATHS|{APPLE_PROJECTION_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Apple projection source mode: '+path)
    require(changed_bytes(repo,control,head)=={APPLE_PROJECTION_RECEIPT:{'before':None,'after':sha(raw)}} and
        blob(repo,head,APPLE_PROJECTION_RECEIPT)==blob(repo,anchor,APPLE_PROJECTION_RECEIPT)==raw,'Exact Apple projection receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_apple_projection(repo,source,raw,_depth):
    require(_depth<32,'Apple projection review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',APPLE_PROJECTION_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Exact Apple projection anchor missing')
    r=apple_projection_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,APPLE_PROJECTION_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('apple_successor_review',{}).get('pr')==APPLE_PROJECTION_PREVIOUS_PR and
        records.get('apple_successor_review',{}).get('anchor')==APPLE_PROJECTION_BASE and
        records.get('rolling_current')==APPLE_PROJECTION_BASE and records.get('rolling_native')==APPLE_PROJECTION_BASE,
        'Actual prior reviewed Apple candidate admission required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,APPLE_PROJECTION_BASE,name),'Prior reviewed candidate qualification differs: '+name)
    for name in APPLE_SUCCESSOR_INPUTS:
        require(blob(repo,source,name)==blob(repo,APPLE_PROJECTION_PRODUCT,name),'Exact reviewed Apple projection input differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['apple_projection_review']={**r,'prior_native':APPLE_PROJECTION_BASE}
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records


# Bind the exact next reviewed product and its source-only control, using
# the existing normal merge, CI and installed runtime evidence requirements.
WINDOWS_PLAY_RECEIPT='packaging/guided-android-reviewed-windows-play-repair.json'
WINDOWS_PLAY_SCOPE='exact-reviewed-windows-package-and-independent-play-repair'
WINDOWS_PLAY_BASE='b441c97740304afa0c90da708c0c942971468761'
WINDOWS_PLAY_BASE_TREE='075a09aea251ef6f50b6b21b49afc017787af466'
WINDOWS_PLAY_PRODUCT='d399ac2015c76fc12a3f7195c44d327999491df1'
WINDOWS_PLAY_PRODUCT_TREE='a8010ab118c98fcb4b496c2fe00ea7a888666829'
WINDOWS_PLAY_PRODUCT_DELTA='fd0736b5a7c0ff7f07131f9eb7d681c4bbb3b721687b87b643110d5950bb1ace'
WINDOWS_PLAY_PRIOR_NATIVE='38c19c15390b97b52b27412696a0c6d36ebc7969'
WINDOWS_PLAY_PRODUCT_PATHS=frozenset(['.github/workflows/app-release-candidates.yml', '.github/workflows/google-play-closed-alpha.yml', '.github/workflows/repository-changelog-sync.yml', 'packaging/isolated-windows-native-sources-proof.py', 'packaging/partial_release_origin.py', 'packaging/play/admission.py', 'packaging/play/test_partial_release_origin.py', 'packaging/tests/test_android_desktop_source_adapter.py', 'packaging/tests/test_desktop_sources_ordinary_release.py', 'packaging/tests/test_windows_sources_sdk_artifact.py', 'packaging/with-ordinary-desktop-source.py', 'release-notes/fragments/fix-windows-mega-native-proof-isolation.txt', 'release-notes/localized-fragments.json'])
WINDOWS_PLAY_CONTROL_PATHS=frozenset({ROLLING_POLICY,'packaging/tests/test_apple389_queue_recovery_control.py','packaging/tests/test_windows_play_repair_control.py'})


def windows_play_graph(repo,anchor,raw):
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256','reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==WINDOWS_PLAY_SCOPE and r['base']==WINDOWS_PLAY_BASE and
        r['reviewed_product']==WINDOWS_PLAY_PRODUCT and r['product_delta_sha256']==WINDOWS_PLAY_PRODUCT_DELTA and
        type(r['pr']) is int and r['pr']>643 and r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
        'Invalid exact reviewed Windows/Play repair candidate')
    require(repair_tree(repo,WINDOWS_PLAY_BASE)==WINDOWS_PLAY_BASE_TREE and
        repair_tree(repo,WINDOWS_PLAY_PRODUCT)==WINDOWS_PLAY_PRODUCT_TREE and repair_parents(repo,WINDOWS_PLAY_PRODUCT)==[WINDOWS_PLAY_BASE],
        'Windows/Play exact reviewed product ancestry or tree differs')
    delta=changed_bytes(repo,WINDOWS_PLAY_BASE,WINDOWS_PLAY_PRODUCT)
    require(set(delta)==WINDOWS_PLAY_PRODUCT_PATHS and sources_change_digest(delta)==WINDOWS_PLAY_PRODUCT_DELTA,
        'Windows/Play exact independently reviewed product bytes differ')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        old=command(repo,'ls-tree','-r','-z',WINDOWS_PLAY_BASE,'--',*APPLE_PROJECTION_PATHS,platform)
        new=command(repo,'ls-tree','-r','-z',WINDOWS_PLAY_PRODUCT,'--',*APPLE_PROJECTION_PATHS,platform)
        require(bool(old) and old==new and sha(new)==APPLE_PROJECTION_NEW[route], 'Windows/Play repair must preserve exact Apple product projection')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==WINDOWS_PLAY_BASE,'Windows/Play exact normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[WINDOWS_PLAY_PRODUCT] and repair_parents(repo,head)==[control] and repair_tree(repo,anchor)==repair_tree(repo,head),
        'Windows/Play exact normal merge topology differs')
    changes=changed_bytes(repo,WINDOWS_PLAY_PRODUCT,control)
    require(set(changes)==WINDOWS_PLAY_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in changes.values()) and sources_change_digest(changes)==r['control_delta_sha256'],
        'Windows/Play exact independently reviewed control bytes differ')
    for path in WINDOWS_PLAY_PRODUCT_PATHS|WINDOWS_PLAY_CONTROL_PATHS|{WINDOWS_PLAY_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Windows/Play repair source mode: '+path)
    require(changed_bytes(repo,control,head)=={WINDOWS_PLAY_RECEIPT:{'before':None,'after':sha(raw)}} and
        blob(repo,anchor,WINDOWS_PLAY_RECEIPT)==blob(repo,head,WINDOWS_PLAY_RECEIPT)==raw,'Windows/Play exact receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_windows_play(repo,source,raw,_depth):
    require(_depth<32,'Windows/Play repair review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',WINDOWS_PLAY_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Windows/Play exact normal merge anchor absent')
    r=windows_play_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,WINDOWS_PLAY_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('apple_projection_review',{}).get('pr')==641 and
        records.get('apple_projection_review',{}).get('anchor')==WINDOWS_PLAY_PRIOR_NATIVE and records.get('rolling_native')==WINDOWS_PLAY_PRIOR_NATIVE and
        records.get('rolling_current')==WINDOWS_PLAY_BASE and records.get('metadata_only_source')==WINDOWS_PLAY_BASE,
        'Windows/Play exact prior reviewed product and Apple delivery control required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,APPLE_PROJECTION_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT,*APPLE_SUCCESSOR_INPUTS):
        require(blob(repo,source,name)==blob(repo,WINDOWS_PLAY_BASE,name),'Prior reviewed Windows/Play qualification differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['windows_play_review']={**r,'prior_native':WINDOWS_PLAY_PRIOR_NATIVE}
    # Preserve the previous metadata exclusion without confusing the new
    # actual product with the earlier metadata-only source.
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records


# Bind the exact next reviewed product and its source-only control, using
# the existing normal merge, CI and installed runtime evidence requirements.
WINDOWS_CHECKOUT_RECEIPT='packaging/guided-android-reviewed-windows-checkout-notes.json'
WINDOWS_CHECKOUT_SCOPE='exact-reviewed-windows-checkout-and-authored-play-notes'
WINDOWS_CHECKOUT_BASE='4c5727fbb049f2ae4ff5225c3e03bec43fc03512'
WINDOWS_CHECKOUT_BASE_TREE='21285b8e0282bdc887550a675c151355bc7171cc'
WINDOWS_CHECKOUT_PRODUCT='6bd3ab279389216c0d029aee272f19043ed2d70e'
WINDOWS_CHECKOUT_PRODUCT_TREE='f617db645528b9ee5d40b7f3ce736e418172d5dd'
WINDOWS_CHECKOUT_PRODUCT_DELTA='88444d311ff1fc4e19977e5517abb3b82f222a62060ef44906b9a1b37f5c2720'
WINDOWS_CHECKOUT_PRIOR_NATIVE='4c5727fbb049f2ae4ff5225c3e03bec43fc03512'
WINDOWS_CHECKOUT_PRODUCT_PATHS=frozenset(['.github/workflows/app-release-candidates.yml', 'packaging/play/admission.py', 'packaging/play/authored_channel_play_scope.py', 'packaging/play/cumulative_exact_additional_scope.py', 'packaging/play/test_authored_channel_play_scope.py', 'packaging/tests/test_windows_sources_sdk_artifact.py', 'release-notes/fragments/fix-windows-release-checkout-mode.txt', 'release-notes/localized-fragments.json', 'release-notes/play-authored-channel-scope.json', 'release-notes/play-cumulative-exact-additional-scope/0.1.0-alpha.392.json'])
WINDOWS_CHECKOUT_CONTROL_PATHS=frozenset({ROLLING_POLICY,'packaging/tests/test_windows_checkout_notes_control.py'})


def windows_checkout_graph(repo,anchor,raw):
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256','reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==WINDOWS_CHECKOUT_SCOPE and r['base']==WINDOWS_CHECKOUT_BASE and
        r['reviewed_product']==WINDOWS_CHECKOUT_PRODUCT and r['product_delta_sha256']==WINDOWS_CHECKOUT_PRODUCT_DELTA and
        type(r['pr']) is int and r['pr']>644 and r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
        'Invalid exact reviewed Windows checkout/Play notes repair candidate')
    require(repair_tree(repo,WINDOWS_CHECKOUT_BASE)==WINDOWS_CHECKOUT_BASE_TREE and
        repair_tree(repo,WINDOWS_CHECKOUT_PRODUCT)==WINDOWS_CHECKOUT_PRODUCT_TREE and repair_parents(repo,WINDOWS_CHECKOUT_PRODUCT)==[WINDOWS_CHECKOUT_BASE],
        'Windows checkout/Play notes exact reviewed product ancestry or tree differs')
    delta=changed_bytes(repo,WINDOWS_CHECKOUT_BASE,WINDOWS_CHECKOUT_PRODUCT)
    require(set(delta)==WINDOWS_CHECKOUT_PRODUCT_PATHS and sources_change_digest(delta)==WINDOWS_CHECKOUT_PRODUCT_DELTA,
        'Windows checkout/Play notes exact independently reviewed product bytes differ')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        old=command(repo,'ls-tree','-r','-z',WINDOWS_CHECKOUT_BASE,'--',*APPLE_PROJECTION_PATHS,platform)
        new=command(repo,'ls-tree','-r','-z',WINDOWS_CHECKOUT_PRODUCT,'--',*APPLE_PROJECTION_PATHS,platform)
        require(bool(old) and old==new and sha(new)==APPLE_PROJECTION_NEW[route], 'Windows checkout/Play notes repair must preserve exact Apple product projection')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==WINDOWS_CHECKOUT_BASE,'Windows checkout/Play notes exact normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[WINDOWS_CHECKOUT_PRODUCT] and repair_parents(repo,head)==[control] and repair_tree(repo,anchor)==repair_tree(repo,head),
        'Windows checkout/Play notes exact normal merge topology differs')
    changes=changed_bytes(repo,WINDOWS_CHECKOUT_PRODUCT,control)
    require(set(changes)==WINDOWS_CHECKOUT_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in changes.values()) and sources_change_digest(changes)==r['control_delta_sha256'],
        'Windows checkout/Play notes exact independently reviewed control bytes differ')
    for path in WINDOWS_CHECKOUT_PRODUCT_PATHS|WINDOWS_CHECKOUT_CONTROL_PATHS|{WINDOWS_CHECKOUT_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Windows checkout/Play notes repair source mode: '+path)
    require(changed_bytes(repo,control,head)=={WINDOWS_CHECKOUT_RECEIPT:{'before':None,'after':sha(raw)}} and
        blob(repo,anchor,WINDOWS_CHECKOUT_RECEIPT)==blob(repo,head,WINDOWS_CHECKOUT_RECEIPT)==raw,'Windows checkout/Play notes exact receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_windows_checkout(repo,source,raw,_depth):
    require(_depth<32,'Windows checkout/Play notes repair review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',WINDOWS_CHECKOUT_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Windows checkout/Play notes exact normal merge anchor absent')
    r=windows_checkout_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,WINDOWS_CHECKOUT_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('windows_play_review',{}).get('pr')==644 and
        records.get('windows_play_review',{}).get('anchor')==WINDOWS_CHECKOUT_BASE and records.get('rolling_native')==WINDOWS_CHECKOUT_BASE and
        records.get('rolling_current')==WINDOWS_CHECKOUT_BASE and records.get('metadata_only_source')!=WINDOWS_CHECKOUT_BASE,
        'Windows checkout/Play notes exact prior reviewed product and Apple delivery control required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,APPLE_PROJECTION_RECEIPT,WINDOWS_PLAY_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT,*APPLE_SUCCESSOR_INPUTS):
        require(blob(repo,source,name)==blob(repo,WINDOWS_CHECKOUT_BASE,name),'Prior reviewed Windows checkout/Play notes qualification differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['windows_checkout_review']={**r,'prior_native':WINDOWS_CHECKOUT_PRIOR_NATIVE}
    # Preserve the previous metadata exclusion without confusing the new
    # actual product with the earlier metadata-only source.
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records


WINDOWS_DIAGNOSTIC_RECEIPT='packaging/guided-android-reviewed-windows-endpoint-play-continuity.json'
WINDOWS_DIAGNOSTIC_SCOPE='exact-reviewed-windows-endpoint-and-play-ledger-continuity'
WINDOWS_DIAGNOSTIC_BASE='d853d23913df3c096c6ad71485edfae0c031212a'
WINDOWS_DIAGNOSTIC_BASE_TREE='10d9c26eb32dca2e58bfca2be22e94f07ff288e2'
WINDOWS_DIAGNOSTIC_PRODUCT='fdf73fa6157246aaebb51b6f3eb91519d5a3eb49'
WINDOWS_DIAGNOSTIC_PRODUCT_TREE='1e9d994244ef8e60dc473b257a403a7e7fc1b36a'
WINDOWS_DIAGNOSTIC_PRODUCT_DELTA='9b3dca410b80c16afe31a8720b1961cedd0a24f8a3c3f5ad4ccfc7514aface26'
WINDOWS_DIAGNOSTIC_PRIOR_NATIVE='d853d23913df3c096c6ad71485edfae0c031212a'
WINDOWS_DIAGNOSTIC_PRODUCT_PATHS=frozenset(['.github/workflows/app-release-candidates.yml', 'packaging/play/ledger.py', 'packaging/play/test_admission.py', 'packaging/test/windows-guided-ordinary-ui.ps1', 'packaging/test/windows-guided-silent-meter.cs', 'packaging/tests/test_guided_windows_ordinary_ui.py', 'packaging/tests/test_guided_windows_package_host.py', 'release-notes/fragments/fix-play-ledger-continuity.txt', 'release-notes/fragments/fix-windows-guided-endpoint-meter.txt', 'release-notes/localized-fragments.json', 'release-notes/play-authored-channel-scope.json', 'release-notes/play-cumulative-compact/600a5de15ccb37d991698efa5d217101f281c9498acab96c9a60d21f6613ae79.json', 'release-notes/play-cumulative-compound/d19c295977af6f9eba32f85333de934e42cdad7e8ab2af3b037b2f0c21332b28.json'])
WINDOWS_DIAGNOSTIC_PRODUCT_CHAIN=('0d5a766984791dd80e379d363eb5127f16aed99a', '68d4bd99f9437f4e53bd65994b69599127706b32', '8414993314ba1f6ea3bd30dfdd88238500922a7e', 'c2b4c454b4580ef1098071c6bb4b597f633b0f4d', '8879ac5792c1fd73103b8b4c5a284a4685da9bb5', '113525ce613c4b4a4f2b6c470546e010d3ff228e', 'fdf73fa6157246aaebb51b6f3eb91519d5a3eb49')
WINDOWS_DIAGNOSTIC_CONTROL_PATHS=frozenset({ROLLING_POLICY,'packaging/tests/test_windows_diagnostic_notes_control.py'})


def windows_diagnostic_graph(repo,anchor,raw):
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256','reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==WINDOWS_DIAGNOSTIC_SCOPE and r['base']==WINDOWS_DIAGNOSTIC_BASE and
        r['reviewed_product']==WINDOWS_DIAGNOSTIC_PRODUCT and r['product_delta_sha256']==WINDOWS_DIAGNOSTIC_PRODUCT_DELTA and
        type(r['pr']) is int and r['pr']==646 and r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
        'Invalid exact reviewed Windows endpoint/Play continuity repair candidate')
    require(repair_tree(repo,WINDOWS_DIAGNOSTIC_BASE)==WINDOWS_DIAGNOSTIC_BASE_TREE and
        repair_tree(repo,WINDOWS_DIAGNOSTIC_PRODUCT)==WINDOWS_DIAGNOSTIC_PRODUCT_TREE and all(repair_parents(repo,c)==[parent] for parent,c in zip((WINDOWS_DIAGNOSTIC_BASE,*WINDOWS_DIAGNOSTIC_PRODUCT_CHAIN),WINDOWS_DIAGNOSTIC_PRODUCT_CHAIN)) and WINDOWS_DIAGNOSTIC_PRODUCT_CHAIN[-1]==WINDOWS_DIAGNOSTIC_PRODUCT,
        'Windows endpoint/Play continuity exact reviewed product ancestry or tree differs')
    delta=changed_bytes(repo,WINDOWS_DIAGNOSTIC_BASE,WINDOWS_DIAGNOSTIC_PRODUCT)
    require(set(delta)==WINDOWS_DIAGNOSTIC_PRODUCT_PATHS and sources_change_digest(delta)==WINDOWS_DIAGNOSTIC_PRODUCT_DELTA,
        'Windows endpoint/Play continuity exact independently reviewed product bytes differ')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        old=command(repo,'ls-tree','-r','-z',WINDOWS_DIAGNOSTIC_BASE,'--',*APPLE_PROJECTION_PATHS,platform)
        new=command(repo,'ls-tree','-r','-z',WINDOWS_DIAGNOSTIC_PRODUCT,'--',*APPLE_PROJECTION_PATHS,platform)
        require(bool(old) and old==new and sha(new)==APPLE_PROJECTION_NEW[route], 'Windows endpoint/Play continuity repair must preserve exact Apple product projection')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==WINDOWS_DIAGNOSTIC_BASE,'Windows endpoint/Play continuity exact normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[WINDOWS_DIAGNOSTIC_PRODUCT] and repair_parents(repo,head)==[control] and repair_tree(repo,anchor)==repair_tree(repo,head),
        'Windows endpoint/Play continuity exact normal merge topology differs')
    changes=changed_bytes(repo,WINDOWS_DIAGNOSTIC_PRODUCT,control)
    require(set(changes)==WINDOWS_DIAGNOSTIC_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in changes.values()) and sources_change_digest(changes)==r['control_delta_sha256'],
        'Windows endpoint/Play continuity exact independently reviewed control bytes differ')
    for path in WINDOWS_DIAGNOSTIC_PRODUCT_PATHS|WINDOWS_DIAGNOSTIC_CONTROL_PATHS|{WINDOWS_DIAGNOSTIC_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Windows endpoint/Play continuity repair source mode: '+path)
    require(changed_bytes(repo,control,head)=={WINDOWS_DIAGNOSTIC_RECEIPT:{'before':None,'after':sha(raw)}} and
        blob(repo,anchor,WINDOWS_DIAGNOSTIC_RECEIPT)==blob(repo,head,WINDOWS_DIAGNOSTIC_RECEIPT)==raw,'Windows endpoint/Play continuity exact receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_windows_diagnostic(repo,source,raw,_depth):
    require(_depth<32,'Windows endpoint/Play continuity repair review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',WINDOWS_DIAGNOSTIC_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Windows endpoint/Play continuity exact normal merge anchor absent')
    r=windows_diagnostic_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,WINDOWS_DIAGNOSTIC_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('windows_checkout_review',{}).get('pr')==645 and
        records.get('windows_checkout_review',{}).get('anchor')==WINDOWS_DIAGNOSTIC_BASE and records.get('rolling_native')==WINDOWS_DIAGNOSTIC_BASE and
        records.get('rolling_current')==WINDOWS_DIAGNOSTIC_BASE and records.get('metadata_only_source')!=WINDOWS_DIAGNOSTIC_BASE,
        'Windows endpoint/Play continuity exact prior reviewed product and Apple delivery control required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,APPLE_PROJECTION_RECEIPT,WINDOWS_PLAY_RECEIPT,WINDOWS_CHECKOUT_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT,*APPLE_SUCCESSOR_INPUTS):
        require(blob(repo,source,name)==blob(repo,WINDOWS_DIAGNOSTIC_BASE,name),'Prior reviewed Windows endpoint/Play continuity qualification differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['windows_diagnostic_review']={**r,'prior_native':WINDOWS_DIAGNOSTIC_PRIOR_NATIVE}
    # Preserve the previous metadata exclusion without confusing the new
    # actual product with the earlier metadata-only source.
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records


ANDROID_STORAGE_RECEIPT='packaging/guided-android-reviewed-android-storage-readiness.json'
ANDROID_STORAGE_SCOPE='exact-reviewed-android-storage-readiness-recovery'
ANDROID_STORAGE_BASE='35ada32348d8b363294ad19348b5d95f977701b9'
ANDROID_STORAGE_BASE_TREE='e97c1d694d1402dcbd4bf0d2305dd1e1f8e3527e'
ANDROID_STORAGE_PRODUCT='c4fc01da9859dac00a361bc27b6a12990e9bfcf0'
ANDROID_STORAGE_PRODUCT_TREE='cfaa63b3fc557f9bbeec9f28fb4051fa12d3806e'
ANDROID_STORAGE_PRODUCT_DELTA='0c26ef45b707358d5f242145aa253efa3b2b324cbe5e3b68c85afa431e73a63a'
ANDROID_STORAGE_PRIOR_NATIVE='d853d23913df3c096c6ad71485edfae0c031212a'
ANDROID_STORAGE_PRODUCT_PATHS=frozenset(['packaging/guided-android-reviewed-android-storage-readiness.json', 'packaging/guided_android_qa_storage.py', 'packaging/guided_android_release_policy.py', 'packaging/tests/test_android_storage_notes_control.py', 'packaging/tests/test_guided_android_qa_storage.py', 'release-notes/fragments/fix-android-storage-qualification.txt', 'release-notes/localized-fragments.json', 'release-notes/play-cumulative-compact/c054aff8f106cdf4865da6c4142d955a9b69b0c377cedf398aaf7cc38be60d1f.json', 'release-notes/play-cumulative-compound/5cf0b69872c2d36305634078829e31cb583d909eb18c8d6ca48e1220102b7bea.json'])
ANDROID_STORAGE_PRODUCT_CHAIN=('3bea6646aff6c350acafd1e068ebf751f21ae1e4', '8839f1f8867f05d12f1a3716374f4959cd91e085', '72891419331cd4acc3c863a883823ba1448c7b51', '46a233ebce4a6f32169034cca4e56b2a2082a4c4', 'c4fc01da9859dac00a361bc27b6a12990e9bfcf0')
ANDROID_STORAGE_CONTROL_PATHS=frozenset({ROLLING_POLICY,'packaging/tests/test_android_storage_notes_control.py'})


def android_storage_graph(repo,anchor,raw):
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256','reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==ANDROID_STORAGE_SCOPE and r['base']==ANDROID_STORAGE_BASE and
        r['reviewed_product']==ANDROID_STORAGE_PRODUCT and r['product_delta_sha256']==ANDROID_STORAGE_PRODUCT_DELTA and
        type(r['pr']) is int and r['pr']>646 and r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
        'Invalid exact reviewed Android storage readiness repair candidate')
    require(repair_tree(repo,ANDROID_STORAGE_BASE)==ANDROID_STORAGE_BASE_TREE and
        repair_tree(repo,ANDROID_STORAGE_PRODUCT)==ANDROID_STORAGE_PRODUCT_TREE and all(repair_parents(repo,c)==[parent] for parent,c in zip((ANDROID_STORAGE_BASE,*ANDROID_STORAGE_PRODUCT_CHAIN),ANDROID_STORAGE_PRODUCT_CHAIN)) and ANDROID_STORAGE_PRODUCT_CHAIN[-1]==ANDROID_STORAGE_PRODUCT,
        'Android storage readiness exact reviewed product ancestry or tree differs')
    delta=changed_bytes(repo,ANDROID_STORAGE_BASE,ANDROID_STORAGE_PRODUCT)
    require(set(delta)==ANDROID_STORAGE_PRODUCT_PATHS and sources_change_digest(delta)==ANDROID_STORAGE_PRODUCT_DELTA,
        'Android storage readiness exact independently reviewed product bytes differ')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        old=command(repo,'ls-tree','-r','-z',ANDROID_STORAGE_BASE,'--',*APPLE_PROJECTION_PATHS,platform)
        new=command(repo,'ls-tree','-r','-z',ANDROID_STORAGE_PRODUCT,'--',*APPLE_PROJECTION_PATHS,platform)
        require(bool(old) and old==new and sha(new)==APPLE_PROJECTION_NEW[route], 'Android storage readiness repair must preserve exact Apple product projection')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==ANDROID_STORAGE_BASE,'Android storage readiness exact normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[ANDROID_STORAGE_PRODUCT] and repair_parents(repo,head)==[control] and repair_tree(repo,anchor)==repair_tree(repo,head),
        'Android storage readiness exact normal merge topology differs')
    changes=changed_bytes(repo,ANDROID_STORAGE_PRODUCT,control)
    require(set(changes)==ANDROID_STORAGE_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in changes.values()) and sources_change_digest(changes)==r['control_delta_sha256'],
        'Android storage readiness exact independently reviewed control bytes differ')
    for path in ANDROID_STORAGE_PRODUCT_PATHS|ANDROID_STORAGE_CONTROL_PATHS|{ANDROID_STORAGE_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Android storage readiness repair source mode: '+path)
    require(changed_bytes(repo,control,head)=={ANDROID_STORAGE_RECEIPT:{'before':sha(blob(repo,ANDROID_STORAGE_PRODUCT,ANDROID_STORAGE_RECEIPT)),'after':sha(raw)}} and
        blob(repo,anchor,ANDROID_STORAGE_RECEIPT)==blob(repo,head,ANDROID_STORAGE_RECEIPT)==raw,'Android storage readiness exact receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_android_storage(repo,source,raw,_depth):
    require(_depth<32,'Android storage readiness repair review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',ANDROID_STORAGE_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Android storage readiness exact normal merge anchor absent')
    r=android_storage_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,ANDROID_STORAGE_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('windows_diagnostic_review',{}).get('pr')==646 and
        records.get('windows_diagnostic_review',{}).get('anchor')==ANDROID_STORAGE_BASE and records.get('rolling_native')==ANDROID_STORAGE_BASE and
        records.get('rolling_current')==ANDROID_STORAGE_BASE and records.get('metadata_only_source')!=ANDROID_STORAGE_BASE,
        'Android storage readiness exact prior reviewed product and Apple delivery control required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,APPLE_PROJECTION_RECEIPT,WINDOWS_PLAY_RECEIPT,WINDOWS_CHECKOUT_RECEIPT,WINDOWS_DIAGNOSTIC_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT,*APPLE_SUCCESSOR_INPUTS):
        require(blob(repo,source,name)==blob(repo,ANDROID_STORAGE_BASE,name),'Prior reviewed Android storage readiness qualification differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['android_storage_review']={**r,'prior_native':ANDROID_STORAGE_PRIOR_NATIVE}
    # Preserve the previous metadata exclusion without confusing the new
    # actual product with the earlier metadata-only source.
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records


METADATA_READ_RECEIPT='packaging/guided-android-reviewed-metadata-read-retry.json'
METADATA_READ_SCOPE='exact-reviewed-metadata-read-retry-recovery'
METADATA_READ_BASE='b965ef771ba2608450ccc0b14e586779256c3a0a'
METADATA_READ_BASE_TREE='fdf3e526b4a96b634d623377b1ea0de8b650ea93'
METADATA_READ_PRODUCT='0b80e6de2c746f4a37bca16413fd88a13db1241c'
METADATA_READ_PRODUCT_TREE='01edd5d662d1deb7b96d0dc8bc72ba82003749f8'
METADATA_READ_PRODUCT_DELTA='49651b4a5a4d8e325192fef1c009b4262d4f59600fb0af7628185f145c4db289'
METADATA_READ_PRIOR_NATIVE=METADATA_READ_BASE
METADATA_READ_PRODUCT_PATHS=frozenset(['packaging/guided_android_release_policy.py','packaging/tests/test_guided_metadata_read_retry.py','release-notes/fragments/fix-release-metadata-read-retry.txt','release-notes/localized-fragments.json','release-notes/play-cumulative-compact/1f7286fee4a2a949a7f48d52c0c7e07b9b485064207cbc7514ee22ed7c08eed9.json','release-notes/play-cumulative-compound/c587e70c833645bcb6517141275f9014edfd9a56c9dee35b97942ac5d68f3226.json'])
METADATA_READ_PRODUCT_CHAIN=('eb36c67bc121dfdc8dfa15e3728e3161e2289717','efc3cdb11241cb24cb5468499e7e8d04f16aa814',METADATA_READ_PRODUCT)
METADATA_READ_CONTROL_PATHS=frozenset({ROLLING_POLICY,'packaging/tests/test_guided_metadata_read_control.py'})


def metadata_read_graph(repo,anchor,raw):
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256','reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==METADATA_READ_SCOPE and r['base']==METADATA_READ_BASE and
        r['reviewed_product']==METADATA_READ_PRODUCT and r['product_delta_sha256']==METADATA_READ_PRODUCT_DELTA and
        type(r['pr']) is int and r['pr']>647 and r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']),
        'Invalid exact reviewed Metadata read retry repair candidate')
    require(repair_tree(repo,METADATA_READ_BASE)==METADATA_READ_BASE_TREE and
        repair_tree(repo,METADATA_READ_PRODUCT)==METADATA_READ_PRODUCT_TREE and all(repair_parents(repo,c)==[parent] for parent,c in zip((METADATA_READ_BASE,*METADATA_READ_PRODUCT_CHAIN),METADATA_READ_PRODUCT_CHAIN)) and METADATA_READ_PRODUCT_CHAIN[-1]==METADATA_READ_PRODUCT,
        'Metadata read retry exact reviewed product ancestry or tree differs')
    delta=changed_bytes(repo,METADATA_READ_BASE,METADATA_READ_PRODUCT)
    require(set(delta)==METADATA_READ_PRODUCT_PATHS and sources_change_digest(delta)==METADATA_READ_PRODUCT_DELTA,
        'Metadata read retry exact independently reviewed product bytes differ')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        old=command(repo,'ls-tree','-r','-z',METADATA_READ_BASE,'--',*APPLE_PROJECTION_PATHS,platform)
        new=command(repo,'ls-tree','-r','-z',METADATA_READ_PRODUCT,'--',*APPLE_PROJECTION_PATHS,platform)
        require(bool(old) and old==new and sha(new)==APPLE_PROJECTION_NEW[route], 'Metadata read retry repair must preserve exact Apple product projection')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==METADATA_READ_BASE,'Metadata read retry exact normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[METADATA_READ_PRODUCT] and repair_parents(repo,head)==[control] and repair_tree(repo,anchor)==repair_tree(repo,head),
        'Metadata read retry exact normal merge topology differs')
    changes=changed_bytes(repo,METADATA_READ_PRODUCT,control)
    require(set(changes)==METADATA_READ_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in changes.values()) and sources_change_digest(changes)==r['control_delta_sha256'],
        'Metadata read retry exact independently reviewed control bytes differ')
    for path in METADATA_READ_PRODUCT_PATHS|METADATA_READ_CONTROL_PATHS|{METADATA_READ_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Metadata read retry repair source mode: '+path)
    require(changed_bytes(repo,control,head)=={METADATA_READ_RECEIPT:{'before':None,'after':sha(raw)}} and
        blob(repo,anchor,METADATA_READ_RECEIPT)==blob(repo,head,METADATA_READ_RECEIPT)==raw,'Metadata read retry exact receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_metadata_read(repo,source,raw,_depth):
    require(_depth<32,'Metadata read retry repair review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',METADATA_READ_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Metadata read retry exact normal merge anchor absent')
    r=metadata_read_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,METADATA_READ_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('android_storage_review',{}).get('pr')==647 and
        records.get('android_storage_review',{}).get('anchor')==METADATA_READ_BASE and records.get('rolling_native')==METADATA_READ_BASE and
        records.get('rolling_current')==METADATA_READ_BASE and records.get('metadata_only_source')!=METADATA_READ_BASE,
        'Metadata read retry exact prior reviewed product and Apple delivery control required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,APPLE_PROJECTION_RECEIPT,WINDOWS_PLAY_RECEIPT,WINDOWS_CHECKOUT_RECEIPT,WINDOWS_DIAGNOSTIC_RECEIPT,ANDROID_STORAGE_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT,*APPLE_SUCCESSOR_INPUTS):
        require(blob(repo,source,name)==blob(repo,METADATA_READ_BASE,name),'Prior reviewed Metadata read retry qualification differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['metadata_read_review']={**r,'prior_native':METADATA_READ_PRIOR_NATIVE}
    # Preserve the previous metadata exclusion without confusing the new
    # actual product with the earlier metadata-only source.
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records



INDEPENDENT_RELEASE_RECEIPT='packaging/guided-android-reviewed-independent-platform-qualification.json'
INDEPENDENT_RELEASE_SCOPE='exact-reviewed-independent-platform-qualification'
INDEPENDENT_RELEASE_BASE='5573fa8603faaa715eed65fab8ccce453d9eb44a'
INDEPENDENT_RELEASE_BASE_TREE='10503604b191372738c924fd554cb74b5605a6d7'
INDEPENDENT_RELEASE_PRODUCT='d16035a491fe6e3c052dd36293ded39b835a26b0'
INDEPENDENT_RELEASE_PRODUCT_TREE='2591137a82f5ccc723fec8a2dbad1342fb31fd97'
INDEPENDENT_RELEASE_PRODUCT_DELTA='2f2502d45fee9ec75097a9eef795b6cd3b82e3596b6e06d462bfe9235eb31cd1'
INDEPENDENT_RELEASE_PRIOR_NATIVE=INDEPENDENT_RELEASE_BASE
INDEPENDENT_RELEASE_PRODUCT_PATHS=frozenset(['.github/workflows/app-release-candidates.yml', 'packaging/prepare-local-preview-pair.py', 'packaging/publish-local-preview-draft.py', 'packaging/test/linux-guided-held-package-ui.py', 'packaging/test/verify-windows-guided-held-package.py', 'packaging/test/windows-guided-held-package-ui.ps1', 'packaging/test/windows-guided-ordinary-ui.ps1', 'packaging/tests/test_android_local_preview_pair.py', 'packaging/tests/test_local_preview_draft_promotion.py', 'packaging/tests/test_windows_audio_host_default.py', 'packaging/verify-local-preview-upgrade.py', 'release-notes/fragments/fix-independent-platform-qualification.txt', 'release-notes/localized-fragments.json', 'release-notes/play-cumulative-compact/d6cdc3f38df3a9ab8b7930ec1e54a7ee84ff8f122277aaca83c924515115b0c7.json', 'release-notes/play-cumulative-compound/5c631bec8c7ab3f82cadb17171b2bac5f7857f1a1b0a5b752281f948931b6951.json'])
INDEPENDENT_RELEASE_PRODUCT_CHAIN=('56db1f747c77f7a94216ee8e7e1740064620a491',INDEPENDENT_RELEASE_PRODUCT)
INDEPENDENT_RELEASE_CONTROL_PATHS=frozenset({ROLLING_POLICY,'packaging/tests/test_guided_independent_release_control.py'})
INDEPENDENT_RELEASE_INITIAL_HEAD='d379e0d0cd2b43e9304f8b172289c43088c93965'
INDEPENDENT_RELEASE_FOLLOWUP='22a0a403c50940dbfd97f9a503a256f2e279653a'
INDEPENDENT_RELEASE_FOLLOWUP_TREE='ae724cbca88b26c5356beb90c666ad1329654aa5'
INDEPENDENT_RELEASE_FOLLOWUP_DELTA='bf4de9245a17f9585acd006d3f9781de7a0c47a1255b8fa6d9dd78a96de65bb5'
INDEPENDENT_RELEASE_FOLLOWUP_PATHS=frozenset({'packaging/apple/public-store-delivery-plan.py','packaging/partial_release_origin.py','packaging/play/test_partial_release_origin.py','packaging/publish-local-preview-draft.py','packaging/tests/test_android_preview_only_routing.py'})


def independent_release_graph(repo,anchor,raw):
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256','reviewed_control','control_delta_sha256','pr','android_platforms','desktop_platforms','reviewed_followup','followup_delta_sha256','reviewed_followup_control','followup_control_delta_sha256'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==INDEPENDENT_RELEASE_SCOPE and r['base']==INDEPENDENT_RELEASE_BASE and
        r['reviewed_product']==INDEPENDENT_RELEASE_PRODUCT and r['product_delta_sha256']==INDEPENDENT_RELEASE_PRODUCT_DELTA and
        type(r['pr']) is int and r['pr']>649 and r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']) and
        r['reviewed_followup']==INDEPENDENT_RELEASE_FOLLOWUP and r['followup_delta_sha256']==INDEPENDENT_RELEASE_FOLLOWUP_DELTA and
        isinstance(r['reviewed_followup_control'],str) and SHA.fullmatch(r['reviewed_followup_control']) and digest(r['followup_control_delta_sha256']),
        'Invalid exact reviewed Independent platform qualification repair candidate')
    require(repair_tree(repo,INDEPENDENT_RELEASE_BASE)==INDEPENDENT_RELEASE_BASE_TREE and
        repair_tree(repo,INDEPENDENT_RELEASE_PRODUCT)==INDEPENDENT_RELEASE_PRODUCT_TREE and all(repair_parents(repo,c)==[parent] for parent,c in zip((INDEPENDENT_RELEASE_BASE,*INDEPENDENT_RELEASE_PRODUCT_CHAIN),INDEPENDENT_RELEASE_PRODUCT_CHAIN)) and INDEPENDENT_RELEASE_PRODUCT_CHAIN[-1]==INDEPENDENT_RELEASE_PRODUCT,
        'Independent platform qualification exact reviewed product ancestry or tree differs')
    delta=changed_bytes(repo,INDEPENDENT_RELEASE_BASE,INDEPENDENT_RELEASE_PRODUCT)
    require(set(delta)==INDEPENDENT_RELEASE_PRODUCT_PATHS and sources_change_digest(delta)==INDEPENDENT_RELEASE_PRODUCT_DELTA,
        'Independent platform qualification exact independently reviewed product bytes differ')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        old=command(repo,'ls-tree','-r','-z',INDEPENDENT_RELEASE_BASE,'--',*APPLE_PROJECTION_PATHS,platform)
        new=command(repo,'ls-tree','-r','-z',INDEPENDENT_RELEASE_PRODUCT,'--',*APPLE_PROJECTION_PATHS,platform)
        require(bool(old) and old==new and sha(new)==APPLE_PROJECTION_NEW[route], 'Independent platform qualification repair must preserve exact Apple product projection')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==INDEPENDENT_RELEASE_BASE,'Independent platform qualification exact normal merge base differs')
    head=ps[1]
    initial=INDEPENDENT_RELEASE_INITIAL_HEAD;followup=INDEPENDENT_RELEASE_FOLLOWUP;followup_control=r['reviewed_followup_control']
    require(repair_parents(repo,control)==[INDEPENDENT_RELEASE_PRODUCT] and repair_parents(repo,initial)==[control] and
        repair_parents(repo,followup)==[initial] and repair_parents(repo,followup_control)==[followup] and repair_parents(repo,head)==[followup_control] and repair_tree(repo,anchor)==repair_tree(repo,head),
        'Independent platform qualification exact normal merge topology differs')
    old=blob(repo,initial,INDEPENDENT_RELEASE_RECEIPT)
    require(decode(old)=={k:v for k,v in r.items() if k not in {'reviewed_followup','followup_delta_sha256','reviewed_followup_control','followup_control_delta_sha256'}} and
        changed_bytes(repo,control,initial)=={INDEPENDENT_RELEASE_RECEIPT:{'before':None,'after':sha(old)}},'Original reviewed PR receipt changed')
    followup_changes=changed_bytes(repo,initial,followup)
    require(repair_tree(repo,followup)==INDEPENDENT_RELEASE_FOLLOWUP_TREE and set(followup_changes)==INDEPENDENT_RELEASE_FOLLOWUP_PATHS and sources_change_digest(followup_changes)==INDEPENDENT_RELEASE_FOLLOWUP_DELTA,'Exact downstream independent-origin correction differs')
    final_changes=changed_bytes(repo,followup,followup_control)
    require(set(final_changes)==INDEPENDENT_RELEASE_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in final_changes.values()) and sources_change_digest(final_changes)==r['followup_control_delta_sha256'],'Exact independently reviewed follow-up control differs')
    for route,platform in APPLE_PROJECTION_PLATFORMS.items():
        require(sha(command(repo,'ls-tree','-r','-z',followup,'--',*APPLE_PROJECTION_PATHS,platform))==APPLE_PROJECTION_NEW[route],'Independent follow-up must preserve exact Apple product projection')
    changes=changed_bytes(repo,INDEPENDENT_RELEASE_PRODUCT,control)
    require(set(changes)==INDEPENDENT_RELEASE_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in changes.values()) and sources_change_digest(changes)==r['control_delta_sha256'],
        'Independent platform qualification exact independently reviewed control bytes differ')
    for path in INDEPENDENT_RELEASE_PRODUCT_PATHS|INDEPENDENT_RELEASE_CONTROL_PATHS|INDEPENDENT_RELEASE_FOLLOWUP_PATHS|{INDEPENDENT_RELEASE_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe Independent platform qualification repair source mode: '+path)
    require(changed_bytes(repo,followup_control,head)=={INDEPENDENT_RELEASE_RECEIPT:{'before':sha(old),'after':sha(raw)}} and
        blob(repo,anchor,INDEPENDENT_RELEASE_RECEIPT)==blob(repo,head,INDEPENDENT_RELEASE_RECEIPT)==raw,'Independent platform qualification exact receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor)}


def selected_independent_release(repo,source,raw,_depth):
    require(_depth<32,'Independent platform qualification repair review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',INDEPENDENT_RELEASE_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Independent platform qualification exact normal merge anchor absent')
    r=independent_release_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,INDEPENDENT_RELEASE_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('metadata_read_review',{}).get('pr')==648 and
        records.get('metadata_read_review',{}).get('anchor')==INDEPENDENT_RELEASE_BASE and records.get('rolling_native')==INDEPENDENT_RELEASE_BASE and
        records.get('rolling_current')==INDEPENDENT_RELEASE_BASE and records.get('metadata_only_source')!=INDEPENDENT_RELEASE_BASE,
        'Independent platform qualification exact prior reviewed product and Apple delivery control required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,
        DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,APPLE_PROJECTION_RECEIPT,WINDOWS_PLAY_RECEIPT,WINDOWS_CHECKOUT_RECEIPT,WINDOWS_DIAGNOSTIC_RECEIPT,ANDROID_STORAGE_RECEIPT,METADATA_READ_RECEIPT,*DESKTOP_GATES,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
        *[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT,*APPLE_SUCCESSOR_INPUTS):
        require(blob(repo,source,name)==blob(repo,INDEPENDENT_RELEASE_BASE,name),'Prior reviewed Independent platform qualification qualification differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['independent_release_review']={**r,'prior_native':INDEPENDENT_RELEASE_PRIOR_NATIVE}
    # Preserve the previous metadata exclusion without confusing the new
    # actual product with the earlier metadata-only source.
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records


# Exact tvOS product successor: native proof is on the exact final product
# following the normal base reconciliation and reviewed note metadata.
TV_REVIEW_RECEIPT='packaging/guided-android-reviewed-tvos-native-successor.json'
TV_REVIEW_EVIDENCE='packaging/evidence/ordinary-tvos/native-source-review.json'
TV_REVIEW_SCOPE='exact-reviewed-tvos-native-product-successor'
TV_REVIEW_BASE='b3fb1c9e529e6da07262f81871d9c8c70ae365e8'
TV_REVIEW_BASE_TREE='0c9707444affea7045bf2508d58beda173b739be'
TV_REVIEW_PRODUCT='4b9c0078f56a779a4546961c0124f8004eba9301'
TV_REVIEW_PRODUCT_TREE='1a37ea8907a2047a5be3ba0b06007517760b7b04'
TV_REVIEW_PRODUCT_DELTA='1094831797cdbde4e701b2f0fd38c37e0ac5a1ae2fcd1903033efff09a380bd0'
TV_REVIEW_PROOF_SOURCE='eb69a0a5ae48b7e451ecfa177ae88634918665e3'
TV_REVIEW_PROOF_PARENTS=('545285f505e77ce99d8bc7e99f5e1deb844f62ee',)
TV_REVIEW_PROOF_RECONCILED_PARENTS=('35beaf15a9092660a77d8e363465176e4b357b51','5573fa8603faaa715eed65fab8ccce453d9eb44a')
TV_REVIEW_PRODUCT_PATHS=frozenset(['.github/workflows/app-feature-docs.yml', '.github/workflows/app-ui-regression.yml', '.github/workflows/apple-tvos-distribution-archive-proof.yml', '.github/workflows/apple-tvos-guided-native-rehearsal.yml', '.github/workflows/apple-tvos-protected-candidate-proof.yml', '.github/workflows/apple-tvos-recording-cache-rehearsal.yml', '.github/workflows/apple-tvos-release-draft-fixtures.yml', '.github/workflows/apple-tvos-sources-sdk-proof.yml', '.github/workflows/apple-tvos-store-autonomous.yml', 'native/CMakeLists.txt', 'native/engine.h', 'native/tests/guided_visual_flac_test.py', 'native/tests/labs_visual_mix_test.cpp', 'native/tests/tv_transfer_policy_test.cpp', 'native/timeline.hpp', 'native/timeline_flac.cpp', 'native/tv_transfer_policy.cpp', 'native/tv_transfer_policy.h', 'packaging/apple/tests/test_tvos_compiler_diagnostics.py', 'packaging/apple/tests/test_tvos_distribution.py', 'packaging/apple/tests/test_tvos_guided_route.py', 'packaging/apple/tests/test_tvos_recording_cache.py', 'packaging/apple/tests/test_tvos_release_draft.py', 'packaging/apple/tests/test_tvos_sources_toolchain.py', 'packaging/apple/tvos-compiler-diagnostics.py', 'packaging/apple/tvos-distribution-archive-proof.sh', 'packaging/apple/tvos-distribution-verify.py', 'packaging/apple/tvos-guided-native-rehearsal.sh', 'packaging/apple/tvos-ordinary-distribution-inputs.sh', 'packaging/apple/tvos-product-rehearsal.sh', 'packaging/apple/tvos-recording-cache-rehearsal.sh', 'packaging/apple/tvos-recording-native-fixture.py', 'packaging/apple/tvos-release-draft/admission.py', 'packaging/apple/tvos-release-draft/apple-tvos-store-autonomous.yml.in', 'packaging/apple/tvos-release-draft/payload.py', 'packaging/apple/tvos-release-draft/signing.sh', 'packaging/apple/tvos-sources-proof/CMakeLists.txt', 'packaging/apple/tvos-sources-proof/build.sh', 'packaging/apple/tvos-sources-proof/capture-dependency-failure.py', 'packaging/apple/tvos-sources-proof/collect-link-inputs.py', 'packaging/apple/tvos-sources-proof/link-probe.mm', 'packaging/apple/tvos-sources-proof/patch-mega-tvos.py', 'packaging/apple/tvos-sources-proof/triplets/arm64-tvos-ocf.cmake', 'packaging/apple/tvos-sources-proof/triplets/arm64-tvos-simulator-ocf.cmake', 'packaging/apple/tvos-sources-proof/triplets/tvos-toolchain.cmake', 'packaging/apple/verify-tvos-guided-executable.sh', 'packaging/ci-pull-request-base.py', 'packaging/tests/test_ci_pull_request_base.py', 'release-notes/fragments/fix-tvos-guided-executable-proof.txt', 'release-notes/fragments/fix-tvos-native-guided-compilation.txt', 'release-notes/fragments/install-tvos-recording-cache-proof.txt', 'release-notes/fragments/install-tvos-sources-dependent-proof-routing.txt', 'release-notes/fragments/install-tvos-sources-native-preparation.txt', 'release-notes/localized-fragments.json', 'release-notes/play-authored-channel-scope.json', 'release-notes/play-cumulative-compact/8b06e67aa0ead04a378089baa204e23324118e5e56025828c99dc1ed59fc3e77.json', 'tvos/distribution/Info.plist', 'tvos/distribution/OCFTVDistribution.xcodeproj/project.pbxproj', 'tvos/distribution/OCFTVSigned.xcodeproj/project.pbxproj', 'tvos/distribution/PrivacyInfo.xcprivacy', 'tvos/distribution/README.md', 'tvos/distribution/Release.xcconfig', 'tvos/distribution/check-build-context.sh', 'tvos/distribution/check-signed-context.sh', 'tvos/product/GUIDED_NATIVE_HELD.md', 'tvos/product/Info.plist', 'tvos/product/OCFTVProduct.swift', 'tvos/product/OCFTVProduct.xcodeproj/project.pbxproj', 'tvos/product/PrivacyInfo.xcprivacy', 'tvos/product/README.md', 'tvos/product/Resources/Copy.json', 'tvos/product/Resources/Recordings.json', 'tvos/product/SOURCES_NATIVE_HELD.md', 'tvos/product/TVGuidedManual.swift', 'tvos/product/TVGuidedNativeData.swift', 'tvos/product/TVGuidedOverlay.swift', 'tvos/product/TVGuidedRenderer.swift', 'tvos/product/TVGuidedSessionExport.swift', 'tvos/product/TVLocalTransfer.swift', 'tvos/product/TVNativeBackup.swift', 'tvos/product/TVPlayback.swift', 'tvos/product/TVPrivateSources.swift', 'tvos/product/TVRecordingCache.swift', 'tvos/product/TVRecordingStore.swift', 'tvos/product/TVRecordingTransfer.swift', 'tvos/product/TVSourceBridge.h', 'tvos/product/TVSourceReview.swift', 'tvos/product/Tests/Guided/fixtures/original-relaxation-unwind.dart.b64', 'tvos/product/Tests/Guided/main.swift', 'tvos/product/Tests/Guided/test_guided_projection.py', 'tvos/product/Tests/RecordingCache/main.swift', 'tvos/product/Tests/TVRemoteTests.swift', 'tvos/product/project_guided_native.py', 'tvos/product/project_recordings.py', 'tvos/product/stage_guided_development_payload.py'])
TV_REVIEW_CONTROL_PATHS=frozenset({ROLLING_POLICY,'packaging/tests/test_tvos_native_successor_control.py','packaging/tests/test_windows_play_repair_control.py','packaging/tests/test_windows_checkout_notes_control.py','packaging/tests/test_windows_diagnostic_notes_control.py','packaging/tests/test_android_storage_notes_control.py','packaging/tests/test_guided_metadata_read_control.py','packaging/tests/test_guided_independent_release_control.py',TV_REVIEW_EVIDENCE})
TV_REVIEW_PROJECTION=('tvos','native','lib','pubspec.yaml','pubspec.lock','android/app/src/stillwater/assets','docs/third-party',
    'packaging/prepare-apple-guided-visual.py','packaging/apple/tvos-sources-proof','packaging/apple/tvos-distribution-archive-proof.sh',
    'packaging/apple/tvos-distribution-verify.py','packaging/apple/tvos-ordinary-distribution-inputs.sh','packaging/apple/verify-tvos-guided-executable.sh',
    'packaging/apple/tests/test_tvos_distribution.py','packaging/apple/tests/test_tvos_guided_route.py','.github/workflows/apple-tvos-sources-sdk-proof.yml')
TV_REVIEW_PROOF_WORKFLOW='.github/workflows/apple-tvos-sources-sdk-proof.yml'


def tv_source_evidence(raw):
    row=decode(raw)
    require(type(row) is dict and set(row)=={'schema','source','run','attempt','job','sdk_artifact','archive_artifact','terminal','archive_receipt','terminal_sha256','archive_receipt_sha256'} and
        type(row['schema']) is int and row['schema']==1 and row['source']==TV_REVIEW_PROOF_SOURCE and
        all(type(row[k]) is int and row[k]>0 for k in ('run','job')) and type(row['attempt']) is int and row['attempt']==1,'Exact actual tvOS SDK proof identity missing')
    for name in ('sdk_artifact','archive_artifact'):
        a=row[name]
        require(type(a) is dict and set(a)=={'id','size','sha256'} and type(a['id']) is int and a['id']>0 and type(a['size']) is int and 0<a['size']<=32<<20 and digest(a['sha256']),
            'Exact actual tvOS artifact identity missing')
    require(row['sdk_artifact']['id']!=row['archive_artifact']['id'],'Distinct actual native and archive proof required')
    require(type(row['terminal']) is str and row['terminal']=='PASS both exact tvOS SDK device and simulator link/product proofs, TV private store typecheck, synthetic eviction and ordinary cached Sources remote fixtures\n' and sha(row['terminal'].encode())==row['terminal_sha256'],
        'Exact native TV terminal proof differs')
    # Preserve the original archive JSON bytes in the evidence record; do not
    # turn an unsigned archive into a signed, physical or provider assertion.
    require(type(row['archive_receipt']) is str and sha(row['archive_receipt'].encode())==row['archive_receipt_sha256'],'Exact original TV archive receipt differs')
    archive=decode(row['archive_receipt'].encode())
    require(isinstance(archive,dict) and archive.get('schema')==1 and archive.get('source')==TV_REVIEW_PROOF_SOURCE and archive.get('actual_linked_sources') is True and
        archive.get('review_only') is True and all(archive.get(k) is False for k in ('store_upload_allowed','signing_identity_verified','platform_record_verified','physical_device_verified','final_privacy_review_verified')) and
        all(digest(archive.get(k)) for k in ('executable_sha256','assets_sha256','guided_manifest_sha256','imports_sha256')),'Actual unsigned TV archive proof differs or overclaims')
    return row


def tv_successor_graph(repo,anchor,raw):
    r=decode(raw)
    require(type(r) is dict and set(r)=={'schema','scope','base','reviewed_product','product_delta_sha256','reviewed_control','control_delta_sha256','pr','proof_evidence_sha256','android_platforms','desktop_platforms'} and
        type(r['schema']) is int and r['schema']==1 and r['scope']==TV_REVIEW_SCOPE and r['base']==TV_REVIEW_BASE and r['reviewed_product']==TV_REVIEW_PRODUCT and
        r['product_delta_sha256']==TV_REVIEW_PRODUCT_DELTA and type(r['pr']) is int and r['pr']==629 and r['android_platforms']==SOURCES_ALL and r['desktop_platforms']==DESKTOP_PLATFORMS and
        isinstance(r['reviewed_control'],str) and SHA.fullmatch(r['reviewed_control']) and digest(r['control_delta_sha256']) and digest(r['proof_evidence_sha256']),'Invalid exact reviewed tvOS product receipt')
    require(repair_tree(repo,TV_REVIEW_BASE)==TV_REVIEW_BASE_TREE and repair_tree(repo,TV_REVIEW_PRODUCT)==TV_REVIEW_PRODUCT_TREE and
        repair_parents(repo,TV_REVIEW_PRODUCT)==[TV_REVIEW_PROOF_SOURCE,TV_REVIEW_BASE] and repair_parents(repo,TV_REVIEW_PROOF_SOURCE)==list(TV_REVIEW_PROOF_PARENTS) and repair_parents(repo,TV_REVIEW_PROOF_PARENTS[0])==list(TV_REVIEW_PROOF_RECONCILED_PARENTS) and ancestor(repo,TV_REVIEW_PROOF_RECONCILED_PARENTS[1],TV_REVIEW_BASE),'Exact ordinary TV proof/base merge graph differs')
    product=changed_bytes(repo,TV_REVIEW_BASE,TV_REVIEW_PRODUCT)
    require(set(product)==TV_REVIEW_PRODUCT_PATHS and sources_change_digest(product)==TV_REVIEW_PRODUCT_DELTA,'Exact ordinary TV reviewed product bytes differ')
    old=command(repo,'ls-tree','-r','-z',TV_REVIEW_PROOF_SOURCE,'--',*TV_REVIEW_PROJECTION)
    new=command(repo,'ls-tree','-r','-z',TV_REVIEW_PRODUCT,'--',*TV_REVIEW_PROJECTION)
    require(bool(old) and old==new,'Exact actual TV native proof input projection changed in reconciliation')
    ps=repair_parents(repo,anchor);control=r['reviewed_control']
    require(len(ps)==2 and ps[0]==TV_REVIEW_BASE,'Ordinary TV normal merge base differs')
    head=ps[1]
    require(repair_parents(repo,control)==[TV_REVIEW_PRODUCT] and repair_parents(repo,head)==[control] and repair_tree(repo,anchor)==repair_tree(repo,head),'Exact ordinary TV control/head/merge topology differs')
    delta=changed_bytes(repo,TV_REVIEW_PRODUCT,control)
    require(set(delta)==TV_REVIEW_CONTROL_PATHS and all(v['after'] and v['before']!=v['after'] for v in delta.values()) and sources_change_digest(delta)==r['control_delta_sha256'],'Unreviewed exact TV control/evidence bytes')
    proof=blob(repo,source=anchor,path=TV_REVIEW_EVIDENCE)
    require(proof and sha(proof)==r['proof_evidence_sha256'],'Exact tracked actual TV native proof missing')
    evidence=tv_source_evidence(proof)
    # Some reviewed TV build scripts are intentionally executable. Preserve
    # their exact product tree mode and blob, never allow an arbitrary mode.
    for path in TV_REVIEW_PRODUCT_PATHS:
        original=command(repo,'ls-tree','-z',TV_REVIEW_PRODUCT,'--',path)
        require(original.startswith((b'100644 blob ',b'100755 blob ')) and command(repo,'ls-tree','-z',head,'--',path)==original,'Unsafe or changed reviewed ordinary TV product mode/bytes: '+path)
    for path in TV_REVIEW_CONTROL_PATHS|{TV_REVIEW_RECEIPT}:
        require(command(repo,'ls-tree','-z',head,'--',path).startswith(b'100644 blob '),'Unsafe ordinary TV control mode: '+path)
    require(changed_bytes(repo,control,head)=={TV_REVIEW_RECEIPT:{'before':None,'after':sha(raw)}} and blob(repo,anchor,TV_REVIEW_RECEIPT)==blob(repo,head,TV_REVIEW_RECEIPT)==raw,'Ordinary TV exact receipt-only head required')
    return {**r,'anchor':anchor,'head':head,'tree':repair_tree(repo,anchor),'evidence':evidence}


def selected_tvos_native(repo,source,raw,_depth):
    require(_depth<32,'TV review chain exceeds reviewed bound')
    anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',TV_REVIEW_RECEIPT).decode().strip()
    require(SHA.fullmatch(anchor) and (anchor==source or ancestor(repo,anchor,source)),'Ordinary TV review anchor absent')
    r=tv_successor_graph(repo,anchor,raw)
    mode,marker,records=selected(repo,TV_REVIEW_BASE,_depth+1)
    require(mode==PENDING and marker is not None and records.get('independent_release_review',{}).get('pr')==650 and records.get('independent_release_review',{}).get('anchor')==TV_REVIEW_BASE and
        records.get('rolling_native')==TV_REVIEW_BASE and records.get('rolling_current')==TV_REVIEW_BASE,'Exact prior independently reviewed Windows/Play candidate required')
    for name in (MARKER,SUCCESSOR,ROLLING,SOURCES_BOOTSTRAP,SOURCES_REPAIR,HISTORY_RECEIPT,HISTORY_METADATA_RECEIPT,DESKTOP_RECEIPT,APPLE_SUCCESSOR_RECEIPT,APPLE_PROJECTION_RECEIPT,WINDOWS_PLAY_RECEIPT,WINDOWS_CHECKOUT_RECEIPT,WINDOWS_DIAGNOSTIC_RECEIPT,ANDROID_STORAGE_RECEIPT,METADATA_READ_RECEIPT,INDEPENDENT_RELEASE_RECEIPT,*DESKTOP_GATES,
        'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',*[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT,*APPLE_SUCCESSOR_INPUTS):
        require(blob(repo,source,name)==blob(repo,TV_REVIEW_BASE,name),'Prior reviewed product qualification differs: '+name)
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    records['tvos_native_review']={**r,'prior_native':TV_REVIEW_BASE}
    if reviewed_apple_metadata_only(repo,command(repo,'rev-parse',source+'^1').decode().strip(),source):records['metadata_only_source']=source
    return mode,marker,records


def verify_tvos_source_evidence(r,read):
    e=r['evidence'];run=e['run'];job=e['job'];source=e['source'];attempt=e['attempt']
    x=read(f'actions/runs/{run}/attempts/{attempt}')
    require((x.get('id'),x.get('run_attempt'),x.get('path'),x.get('event'),x.get('head_sha'),x.get('head_branch'),x.get('status'),x.get('conclusion'))==(run,attempt,TV_REVIEW_PROOF_WORKFLOW,'pull_request',source,'supervisor/tvos-sources-native-successor-20270101','completed','success') and x.get('repository',{}).get('full_name')==REPO and x.get('head_repository',{}).get('full_name')==REPO,'Actual originally qualified tvOS proof run absent')
    j=read(f'actions/runs/{run}/attempts/{attempt}/jobs?per_page=100');rows=j['jobs']
    require(j['total_count']==len(rows)==2 and {x.get('name') for x in rows}=={'source-projection','sdk-link-proof'} and all(x.get('run_id')==run and x.get('run_attempt')==attempt and x.get('head_sha')==source and x.get('status')=='completed' and x.get('conclusion')=='success' for x in rows),'Actual complete native and source-projection jobs absent')
    actual=next(x for x in rows if x['name']=='sdk-link-proof');require(actual['id']==job,'Actual original native SDK proof job differs')
    for name in ('Build exact tvOS arm64 device and simulator SDK targets','Archive exact ordinary production identity from the same qualified SDK inputs (no signing)'):
        found=[s for s in actual['steps'] if s.get('name')==name];require(len(found)==1 and found[0].get('conclusion')=='success','Actual exact TV native/archive proof step absent: '+name)
    for key,name in (('sdk_artifact','tvos-sources-sdk-native-evidence'),('archive_artifact','tvos-ordinary-distribution-archive-evidence')):
        p=e[key];a=read(f"actions/artifacts/{p['id']}");w=a.get('workflow_run',{})
        require(a.get('id')==p['id'] and a.get('name')==name and a.get('digest')=='sha256:'+p['sha256'] and a.get('size_in_bytes')==p['size'] and w.get('id')==run and w.get('head_sha')==source,'Actual native proof artifact metadata differs')


def selected(repo,source,_depth=0):
    require(blob(repo,source,SOURCES_PENDING) is None,'Sources parity is a pending-review draft, not release eligible')
    tvos_native=blob(repo,source,TV_REVIEW_RECEIPT)
    if tvos_native is not None:return selected_tvos_native(repo,source,tvos_native,_depth)
    independent_release=blob(repo,source,INDEPENDENT_RELEASE_RECEIPT)
    if independent_release is not None:return selected_independent_release(repo,source,independent_release,_depth)
    metadata_read=blob(repo,source,METADATA_READ_RECEIPT)
    if metadata_read is not None:return selected_metadata_read(repo,source,metadata_read,_depth)
    android_storage=blob(repo,source,ANDROID_STORAGE_RECEIPT)
    if android_storage is not None:return selected_android_storage(repo,source,android_storage,_depth)
    windows_diagnostic=blob(repo,source,WINDOWS_DIAGNOSTIC_RECEIPT)
    if windows_diagnostic is not None:return selected_windows_diagnostic(repo,source,windows_diagnostic,_depth)
    windows_checkout=blob(repo,source,WINDOWS_CHECKOUT_RECEIPT)
    if windows_checkout is not None:return selected_windows_checkout(repo,source,windows_checkout,_depth)
    windows_play=blob(repo,source,WINDOWS_PLAY_RECEIPT)
    if windows_play is not None:return selected_windows_play(repo,source,windows_play,_depth)
    apple_projection=blob(repo,source,APPLE_PROJECTION_RECEIPT)
    if apple_projection is not None:return selected_apple_projection(repo,source,apple_projection,_depth)
    apple_successor=blob(repo,source,APPLE_SUCCESSOR_RECEIPT)
    if apple_successor is not None:return selected_apple_successor(repo,source,apple_successor,_depth)
    desktop=blob(repo,source,DESKTOP_RECEIPT)
    if desktop is not None:return selected_desktop(repo,source,desktop,_depth)
    history=blob(repo,source,HISTORY_RECEIPT)
    if history is not None:
        metadata=blob(repo,source,HISTORY_METADATA_RECEIPT)
        if metadata is not None:return selected_history_metadata(repo,source,metadata,_depth)
        return selected_history_control(repo,source,history,_depth)
    repair=blob(repo,source,SOURCES_REPAIR)
    if repair is not None:return selected_sources_repair(repo,source,repair,_depth)
    raw=blob(repo,source,SOURCES_BOOTSTRAP)
    if raw is None:return selected_rolling(repo,source,_depth)
    require(_depth<32,'Sources review chain exceeds reviewed bound')
    r=decode(raw)
    require(isinstance(r,dict) and set(r)=={'schema','scope','base','pr','reviewed_feature','changes_sha256','expected_platforms'} and type(r['schema']) is int and r['schema']==1 and r['scope']=='guided-android-ordinary-sources-candidate' and type(r['pr']) is int and r['pr']>0 and isinstance(r['reviewed_feature'],str) and SHA.fullmatch(r['reviewed_feature']) and digest(r['changes_sha256']) and r['expected_platforms'] in (SOURCES_ARM64,SOURCES_ALL),'Invalid exact Sources qualification receipt')
    base=r['base'];anchor=command(repo,'log','--first-parent','-1','--format=%H',source,'--',SOURCES_BOOTSTRAP).decode().strip()
    require(isinstance(base,str) and SHA.fullmatch(base) and SHA.fullmatch(anchor) and ancestor(repo,base,anchor) and (anchor==source or ancestor(repo,anchor,source)), 'Exact reviewed Sources bootstrap missing')
    mode,marker,records=selected(repo,base,_depth+1)
    require(mode==PENDING and 'rolling_reviews' in records,'Sources may extend only existing reviewed Preview/closed Alpha')
    prior=records.get('sources_review')
    require((prior is None and r['expected_platforms']==SOURCES_ARM64) or
            (prior is not None and prior['expected_platforms']==SOURCES_ARM64 and r['expected_platforms']==SOURCES_ALL),
            'Sources bootstrap may add only the independently reviewed ABI-set successor')
    changes=changed_bytes(repo,base,anchor,allow_sources_relocations=r['expected_platforms']==SOURCES_ALL);changes.pop(SOURCES_BOOTSTRAP,None)
    require(bool(changes) and len(changes)<=600 and sources_change_digest(changes)==r['changes_sha256'],'Exact reviewed Sources bootstrap bytes differ')
    # Neither the bootstrap nor future Sources changes may replace prior
    # activation, ABI or independent historical evidence.
    for name in (MARKER,SUCCESSOR,ROLLING,'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',*[EVIDENCE+k+'.json' for k in requirement_set(parse_marker(marker))],PLAY_LOG_SNAPSHOT):
        require(blob(repo,source,name)==blob(repo,base,name),'Prior reviewed activation differs: '+name)
    require(blob(repo,source,SOURCES_BOOTSTRAP)==blob(repo,anchor,SOURCES_BOOTSTRAP),'Sources qualification receipt changed')
    native=latest_native_source(repo,anchor,source,sources_delta) if anchor!=source else None
    # The first integration changes native playback/recording as well; retain
    # independent actual installed ordinary Android qualification of that
    # exact protected source, without claiming the ARM64 provider ran there.
    records['rolling_native']=native if native is not None else anchor
    records['rolling_current']=source
    require(command(repo,'rev-parse',anchor+'^1').decode().strip()==base or ancestor(repo,base,anchor),'Sources bootstrap history does not include the reviewed base')
    record={**r,'anchor':anchor,'tree':command(repo,'rev-parse',anchor+'^{tree}').decode().strip()}
    records['sources_reviews']=[*records.get('sources_reviews',[]),record]
    records['sources_review']=record
    return mode,marker,records

def verify_sources_package(product,package,required,channel,arch):
    """Independently reconstruct exact SDK/notice evidence from actual APK/AAB."""
    platforms=SOURCES_ARM64 if required is True else ([] if not required else required)
    require(platforms in ([],SOURCES_ARM64,SOURCES_ALL),'Unexpected Sources reviewed platform scope')
    if channel=='github-preview':
        selected=[SOURCES_ABIS[arch]] if arch in SOURCES_ABIS and f'github-preview:{arch}' in platforms else []
        prefix='assets/';lib_prefix='lib/'
    else:
        selected=[SOURCES_ABIS[a] for a in ('arm64','armv7','x64') if f'play:{a}' in platforms]
        prefix='base/assets/';lib_prefix='base/lib/'
        require(not selected or len(selected)==3,'Play Sources requires exact three ABI set')
    with ZipFile(package) as archive:
        names=archive.namelist();require(len(names)==len(set(names)),'Duplicate Sources APK/AAB members')
        libs=sorted(n for n in names if n.endswith('/libmega.so'))
        notice_base=prefix+'third-party/'
        sdk_notices=[n for n in names if n==notice_base+'mega-license.txt' or n.startswith(notice_base+'mega-dependencies/')]
        if not selected:
            require(not libs and not sdk_notices,'Unexpected Sources SDK in unsupported package channel/ABI')
            return None
        require(libs==sorted(f'{lib_prefix}{abi}/libmega.so' for abi in selected),'Exact Sources SDK ABI members missing or unexpected')
        root=product/'android/audio-sources/notice-assets';expected={}
        for p in root.rglob('*'):
            if p.is_file():
                require(not p.is_symlink(),'Unsafe reviewed Sources notice')
                expected[prefix+str(p.relative_to(root))]=p.read_bytes()
        require(len(expected)>=2 and set(sdk_notices)==set(expected),'Sources notice membership differs')
        for name,raw in expected.items():
            item=archive.getinfo(name)
            require(stat.S_IFMT(item.external_attr>>16) in (0,stat.S_IFREG) and item.file_size==len(raw) and archive.read(item)==raw,'Exact Sources notice bytes differ')
        with tempfile.TemporaryDirectory(prefix='ocf-source-sdk-proof-') as t:
            stage=Path(t);hashes={}
            for abi in selected:
                item=archive.getinfo(f'{lib_prefix}{abi}/libmega.so')
                require(stat.S_IFMT(item.external_attr>>16) in (0,stat.S_IFREG) and 0<item.file_size<=128<<20,'Unsafe Sources SDK member')
                binary=stage/'libs'/abi/'libmega.so';binary.parent.mkdir(parents=True)
                binary.write_bytes(archive.read(item));hashes[abi]=sha(binary.read_bytes())
            if platforms==SOURCES_ARM64:
                verifier=product/'packaging/audio-sources/verify-mega-android-arm64.py'
                args=[str(verifier),str(stage),'--write']
            else:
                verifier=product/'packaging/audio-sources/verify-mega-android.py'
                args=[str(verifier),str(stage),'--abis',*selected,'--write']
            subprocess.run([os.sys.executable,*args],check=True,stdout=subprocess.DEVNULL)
            receipt=decode((stage/'receipt.json').read_bytes())
            entries=receipt['artifacts'] if len(selected)>1 else {selected[0]:receipt}
            require(set(entries)==set(selected) and all(entries[a]['sha256']==hashes[a] for a in selected),'Sources SDK package digest differs')
        return receipt


SUCCESSOR_WORKFLOWS={
    'ui':('.github/workflows/app-ui-regression.yml',{'Flutter analysis and Linux widget regression','Measured Visualizer regressions'}),
    'docs':('.github/workflows/app-feature-docs.yml',{'Check feature documentation and screenshot links'}),
}


def verify_exact_ci(source,ci,read):
    for kind,(path,names) in SUCCESSOR_WORKFLOWS.items():
        run=ci[kind];info=read(f'actions/runs/{run}/attempts/1')
        require((info.get('id'),info.get('run_attempt'),info.get('path'),info.get('event'),info.get('head_branch'),info.get('head_sha'),info.get('status'),info.get('conclusion'))==(run,1,path,'push','main',source,'completed','success') and info.get('repository',{}).get('full_name')==REPO and info.get('head_repository',{}).get('full_name')==REPO,'Exact successor CI not successful: '+kind)
        jobs=read(f'actions/runs/{run}/attempts/1/jobs?per_page=100');rows=jobs['jobs']
        require(jobs['total_count']==len(rows)==len(names) and {j.get('name') for j in rows}==names and all(j.get('run_id')==run and j.get('run_attempt')==1 and j.get('head_sha')==source and j.get('status')=='completed' and j.get('conclusion')=='success' for j in rows),'Exact successor CI job proof incomplete: '+kind)


def observe_rolling_ci(source,read):
    ids={}
    for kind,(path,_) in SUCCESSOR_WORKFLOWS.items():
        name=Path(path).name
        result=read(f'actions/workflows/{name}/runs?branch=main&event=push&head_sha={source}&per_page=100')
        rows=result['workflow_runs']
        require(result['total_count']==len(rows)<=100,'Incomplete exact main CI run inventory')
        require(len(rows)<=1,'Ambiguous exact main CI run')
        if not rows:return None
        run=rows[0]
        require(run.get('head_sha')==source and run.get('head_branch')=='main' and run.get('event')=='push' and run.get('path')==path and run.get('run_attempt')==1 and type(run.get('id')) is int and run['id']>0 and run.get('repository',{}).get('full_name')==REPO and run.get('head_repository',{}).get('full_name')==REPO,'Exact main CI run identity differs')
        if run.get('status')!='completed':
            require(run.get('status') in ('queued','in_progress','requested','waiting','pending') and run.get('conclusion') is None,'Unexpected main CI run lifecycle')
            return None
        require(run.get('conclusion')=='success','Exact main CI failed: '+kind)
        ids[kind]=run['id']
    verify_exact_ci(source,ids,read)
    return ids


def observe_normal_native(source,read):
    result=read(f'actions/workflows/guided-android-runtime-qualification.yml/runs?branch=main&event=push&head_sha={source}&per_page=100')
    rows=result['workflow_runs']
    require(result['total_count']==len(rows)<=100 and len(rows)<=1,'Incomplete or ambiguous normal native QA inventory')
    if not rows:return None
    info=rows[0];run=info.get('id')
    require(type(run) is int and run>0 and info.get('run_attempt')==1 and info.get('path')==HOST_WORKFLOW and info.get('event')=='push' and info.get('head_branch')=='main' and info.get('head_sha')==source and info.get('repository',{}).get('full_name')==REPO and info.get('head_repository',{}).get('full_name')==REPO,'Normal native QA source identity differs')
    if info.get('status')!='completed':
        require(info.get('status') in ('queued','in_progress','requested','waiting','pending') and info.get('conclusion') is None,'Unexpected normal native QA lifecycle')
        return None
    require(info.get('conclusion')=='success','Exact normal native QA failed')
    jobs=read(f'actions/runs/{run}/attempts/1/jobs?per_page=100');items=jobs['jobs']
    require(jobs['total_count']==len(items)<=100,'Incomplete normal native QA jobs')
    exact=[j for j in items if j.get('name')=='runtime-qa']
    require(len(exact)==1 and all(exact[0].get(k)==v for k,v in {'run_id':run,'run_attempt':1,'head_sha':source,'status':'completed','conclusion':'success'}.items()),'Exact installed native QA job missing or unsuccessful')
    artifacts=read(f'actions/runs/{run}/artifacts?per_page=100')
    require(artifacts['total_count']==len(artifacts['artifacts'])<=100,'Incomplete normal native evidence inventory')
    matches=[a for a in artifacts['artifacts'] if a.get('name')==HOST_ARTIFACT]
    require(len(matches)==1,'Exact normal native evidence artifact absent')
    art=matches[0];aid=art.get('id')
    require(type(aid) is int and aid>0,'Invalid normal native proof artifact ID')
    metadata=read(f'actions/artifacts/{aid}')
    wf=metadata.get('workflow_run',{})
    require(metadata.get('id')==aid and metadata.get('name')==HOST_ARTIFACT and metadata.get('expired') is False and wf.get('id')==run and wf.get('head_sha')==source and isinstance(metadata.get('digest'),str) and metadata['digest'].startswith('sha256:') and digest(metadata['digest'][7:]) and type(metadata.get('size_in_bytes')) is int and 0<metadata['size_in_bytes']<=MAX_HOSTED_ARCHIVE,'Normal hosted native evidence identity/bytes differ')
    return metadata


def verify_normal_native_archive(source,metadata,read_archive=None):
    if read_archive is None:
        argv=['gh','api','--hostname','github.com',f'repos/{REPO}/actions/artifacts/{metadata["id"]}/zip']
        with subprocess.Popen(argv,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as proc:
            try:raw=proc.stdout.read(MAX_HOSTED_ARCHIVE+1)
            finally:proc.stdout.close()
            require(proc.wait()==0,'Normal native observation archive unavailable')
    else:raw=read_archive(metadata['id'])
    require(len(raw)==metadata['size_in_bytes'] and len(raw)<=MAX_HOSTED_ARCHIVE and sha(raw)==metadata['digest'][7:],'Normal native observation archive bytes differ')
    with ZipFile(io.BytesIO(raw)) as z:
        rows=z.infolist();require(len(rows)==len({x.filename for x in rows}),'Duplicate normal native evidence member')
        for name in ('package-receipt.txt','runtime-receipt.txt'):
            item=z.getinfo(name)
            require(stat.S_IFMT(item.external_attr>>16) in (0,stat.S_IFREG) and not item.is_dir() and 0<item.file_size<=MAX_RECEIPT,'Unsafe normal native QA receipt member')
            value=z.read(item)
            if name=='package-receipt.txt':require(value.splitlines()[0]==b'Exact source '+source.encode(),'Normal native proof targets another source')
            else:require(value.startswith(b'Actual installed disposable API35 x64 Android. Native WebView phase pixel delta ') and b'Self-paced visual phase binding and synthetic three-lane shared audio clock tested;' in value,'Normal installed native runtime witness absent')



def verify_sources_merge(r,read):
    pr=read(f'pulls/{r["pr"]}')
    require(pr.get('merged') is True and pr.get('merge_commit_sha')==r['anchor'] and pr.get('base',{}).get('ref')=='main' and pr.get('base',{}).get('repo',{}).get('full_name')==REPO and pr.get('head',{}).get('repo',{}).get('full_name')==REPO,'Exact reviewed Sources integration PR does not match protected main')
    head=pr.get('head',{}).get('sha')
    require(isinstance(head,str) and SHA.fullmatch(head),'Missing exact reviewed Sources PR head')
    head_commit=read(f'git/commits/{head}')
    merged_commit=read(f'git/commits/{r["anchor"]}')
    require(head_commit.get('sha')==head and merged_commit.get('sha')==r['anchor'] and head_commit.get('tree',{}).get('sha')==merged_commit.get('tree',{}).get('sha')==r['tree'] and merged_commit.get('parents',[{}])[0].get('sha')==r['base'],'Reviewed Sources PR tree or protected-main parent differs')
    if head!=r['reviewed_feature']:
        comparison=read(f'compare/{r["reviewed_feature"]}...{head}')
        require(comparison.get('status')=='ahead' and comparison.get('merge_base_commit',{}).get('sha')==r['reviewed_feature'],'Approved Sources review ancestry differs')

def verify_repair_merge(read,number,base,head,anchor,tree):
    pr=read(f'pulls/{number}')
    # This one observed PR reports its opening base rather than its actual
    # normal merge parent. Do not accept a general stale-base exception.
    stale_history_base=(number,base,head,anchor,tree)==(
        HISTORY_PR,HISTORY_BASE,HISTORY_MERGED_HEAD,HISTORY_MERGED,HISTORY_MERGED_TREE)
    recorded_base=pr.get('base',{}).get('sha')
    if stale_history_base and recorded_base==HISTORY_OPEN_BASE:
        prior=read(f'git/commits/{base}')
        require(prior.get('sha')==base and prior.get('tree',{}).get('sha')==HISTORY_BASE_TREE and
                [p.get('sha') for p in prior.get('parents',[])]==[HISTORY_OPEN_BASE,HISTORY_BASE_SECOND_PARENT],
                'Exact opening-base to normal merge predecessor differs')
    else:
        require(recorded_base==base,'Actual exact repair/control PR recorded base differs')
    require(pr.get('number')==number and pr.get('merged') is True and pr.get('state')=='closed' and
            pr.get('draft') is False and pr.get('merge_commit_sha')==anchor and
            pr.get('base',{}).get('ref')=='main' and
            pr.get('base',{}).get('repo',{}).get('full_name')==REPO and
            pr.get('head',{}).get('repo',{}).get('full_name')==REPO and pr.get('head',{}).get('sha')==head,
            'Actual exact repair/control PR is not the reviewed normal merge')
    merged=read(f'git/commits/{anchor}');reviewed=read(f'git/commits/{head}')
    require(merged.get('sha')==anchor and reviewed.get('sha')==head and
            merged.get('tree',{}).get('sha')==reviewed.get('tree',{}).get('sha')==tree and
            [p.get('sha') for p in merged.get('parents',[])]==[base,head],
            'Actual reviewed repair/control head tree or merge ancestry differs')

def verify_sources_repair_review(r,read):
    verify_repair_merge(read,630,REPAIR_PRIOR,REPAIR_APPLE_HEAD,REPAIR_APPLE,REPAIR_APPLE_TREE)
    verify_repair_merge(read,REPAIR_PR,REPAIR_APPLE,r['head'],r['anchor'],r['tree'])

def verify_history_recovery(read):
    """Read-only proof of one actual failed freeze before any package existed."""
    prefix=f'actions/runs/{HISTORY_RECOVERY_RUN}/attempts/1'
    run=read(prefix)
    require((run.get('id'),run.get('run_attempt'),run.get('path'),run.get('event'),run.get('head_branch'),
             run.get('head_sha'),run.get('status'),run.get('conclusion'))==
            (HISTORY_RECOVERY_RUN,1,'.github/workflows/app-release-candidates.yml','push','main',HISTORY_BASE,'completed','failure')
            and run.get('repository',{}).get('full_name')==REPO and run.get('head_repository',{}).get('full_name')==REPO,
            'Exact failed history freeze recovery run differs')
    jobs=read(prefix+'/jobs?per_page=100');rows=jobs['jobs']
    require(jobs['total_count']==len(rows)==len(HISTORY_RECOVERY_JOBS) and
            {j['id']:(j['name'],j['conclusion']) for j in rows}==HISTORY_RECOVERY_JOBS and
            all(j.get('run_id')==HISTORY_RECOVERY_RUN and j.get('run_attempt')==1 and
                j.get('head_sha')==HISTORY_BASE and j.get('status')=='completed' for j in rows),
            'Exact failed freeze and skipped package jobs differ')
    art=read(f'actions/runs/{HISTORY_RECOVERY_RUN}/artifacts?per_page=100')
    require(art.get('total_count')==0 and art.get('artifacts')==[],
            'Failed history freeze unexpectedly produced artifacts')
    ref=read('git/ref/tags/'+HISTORY_RECOVERY_TAG)
    require(ref.get('ref')=='refs/tags/'+HISTORY_RECOVERY_TAG and ref.get('object',{}).get('type')=='commit' and
            ref['object'].get('sha')==HISTORY_BASE,'Original failed freeze tag is not immutable exact source')


def verify_history_metadata_failure(read):
    prefix=f'actions/runs/{HISTORY_METADATA_FAILED_RUN}/attempts/1'
    run=read(prefix)
    require((run.get('id'),run.get('run_attempt'),run.get('path'),run.get('event'),run.get('head_branch'),
             run.get('head_sha'),run.get('status'),run.get('conclusion'))==
             (HISTORY_METADATA_FAILED_RUN,1,'.github/workflows/app-release-candidates.yml','push','main',HISTORY_MERGED,'completed','failure')
            and run.get('repository',{}).get('full_name')==REPO and run.get('head_repository',{}).get('full_name')==REPO,
            'Exact history metadata plan failure differs')
    jobs=read(prefix+'/jobs?per_page=100');rows=jobs['jobs']
    require(jobs['total_count']==len(rows)==len(HISTORY_METADATA_FAILED_JOBS) and
            {j['id']:(j['name'],j['conclusion']) for j in rows}==HISTORY_METADATA_FAILED_JOBS and
            all(j.get('run_id')==HISTORY_METADATA_FAILED_RUN and j.get('run_attempt')==1 and
                j.get('head_sha')==HISTORY_MERGED and j.get('status')=='completed' for j in rows),
            'Exact metadata plan failure and skipped tag/package jobs differ')
    art=read(f'actions/runs/{HISTORY_METADATA_FAILED_RUN}/artifacts?per_page=100')
    require(art.get('total_count')==0 and art.get('artifacts')==[],
            'Failed metadata validation unexpectedly produced artifacts')


def verify_android_storage_failure(read,read_archive=None):
    run=53304510523;aid=18468572098;prefix=f'actions/runs/{run}/attempts/1'
    info=read(prefix)
    require((info.get('id'),info.get('run_attempt'),info.get('path'),info.get('event'),info.get('head_branch'),info.get('head_sha'),info.get('status'),info.get('conclusion'))==
        (run,1,HOST_WORKFLOW,'push','main',ANDROID_STORAGE_BASE,'completed','failure') and info.get('repository',{}).get('full_name')==REPO and info.get('head_repository',{}).get('full_name')==REPO,'Exact prior Android storage run identity differs')
    jobs=read(prefix+'/jobs?per_page=100');rows=jobs['jobs']
    expected={165077576461:('route','success'),165077699888:('runtime-qa','failure'),165077701393:('tv-reconnaissance','skipped')}
    require(jobs['total_count']==len(rows)==3 and {j.get('id'):(j.get('name'),j.get('conclusion')) for j in rows}==expected and all(j.get('run_id')==run and j.get('run_attempt')==1 and j.get('head_sha')==ANDROID_STORAGE_BASE and j.get('status')=='completed' for j in rows),'Exact prior Android storage jobs differ')
    failed=next(j for j in rows if j.get('id')==165077699888)
    require([x.get('name') for x in failed.get('steps',[]) if x.get('conclusion')=='failure']==['Actual installed offline detailed Android visual practice'],'Exact prior failed test step differs')
    art=read(f'actions/artifacts/{aid}');wf=art.get('workflow_run',{})
    expected_sha='77d6ed49ec4fd1c7e499b6375fb8e9c3f7a4d77993d917afb420b9ffa6cbf6ad'
    require(art.get('id')==aid and art.get('name')==HOST_ARTIFACT and art.get('expired') is False and art.get('size_in_bytes')==20361 and art.get('digest')=='sha256:'+expected_sha and wf.get('id')==run and wf.get('head_sha')==ANDROID_STORAGE_BASE,'Exact prior storage failure artifact differs')
    if read_archive is None:
        with subprocess.Popen(['gh','api','--hostname','github.com',f'repos/{REPO}/actions/artifacts/{aid}/zip'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as proc:
            try:raw=proc.stdout.read(20362)
            finally:proc.stdout.close()
            require(proc.wait()==0,'Exact prior storage failure archive unavailable')
    else:raw=read_archive(aid)
    require(len(raw)==20361 and sha(raw)==expected_sha,'Exact prior storage failure archive bytes differ')
    with ZipFile(io.BytesIO(raw)) as z:
        names=z.namelist()
        require(len(names)==len(set(names)) and 'runtime-receipt.txt' not in names,'Prior storage failure must have no installed runtime receipt')
        state=decode(z.read('external-storage-readiness.json'))
        require(state.get('qualified') is False and state.get('installed_runtime_verified') is False and state.get('state',{}).get('probe_readback') is False and state.get('state',{}).get('download_writable') is True,'Exact pre-install storage probe failure differs')
        diag=decode(z.read('adb-errors.json'))
        require(len(diag)==1 and diag[0].get('operation')=='shell-fixed-probe' and diag[0].get('category')=='permission-denied' and diag[0].get('safe_phrases')==['Operation not permitted'],'Exact pre-install permission failure differs')
        require(z.read('package-receipt.txt').splitlines()[0]==b'Exact source '+ANDROID_STORAGE_BASE.encode(),'Prior storage failure source differs')


def verify_metadata_read_failure(read):
    run=53309785515
    prefix=f'actions/runs/{run}/attempts/1'
    info=read(prefix)
    require((info.get('id'),info.get('run_attempt'),info.get('path'),info.get('event'),info.get('head_branch'),info.get('head_sha'),info.get('status'),info.get('conclusion'))==(run,1,'.github/workflows/app-release-candidates.yml','push','main',METADATA_READ_BASE,'completed','failure') and info.get('repository',{}).get('full_name')==REPO and info.get('head_repository',{}).get('full_name')==REPO,'Exact prior metadata planner run differs')
    jobs=read(prefix+'/jobs?per_page=100');rows=jobs['jobs']
    expected={165094105562:('plan','failure'),165101286533:('Freeze a no-publish changelog fixture','skipped'),165101287803:('tag','skipped'),165101288668:('Wait for exact protected-main Play readiness','skipped'),165101288924:('Freeze the release notes before building','skipped'),165101289398:('Windows Sources SDK (reviewed Visual Studio 2022 toolchain)','skipped'),165101289770:('Android unsigned ${{ matrix.format }} signing input','skipped'),165101289900:('Linux amd64 Debian package','skipped'),165101290305:('Windows x64 portable ZIP','skipped'),165101291779:('Verify hosted desktop packages for promotion','skipped'),165101293511:('Windows per-user Setup from verified same-run ZIP','skipped'),165101294653:('Publish only verified desktop installers from main','skipped'),165101295517:('Confirm complete immutable published history','skipped'),165101295618:('Append only verified Windows Setup to the existing public release','skipped')}
    require(jobs['total_count']==len(rows)==len(expected) and {j['id']:(j['name'],j['conclusion']) for j in rows}==expected and all(j.get('run_id')==run and j.get('run_attempt')==1 and j.get('head_sha')==METADATA_READ_BASE and j.get('status')=='completed' for j in rows),'Exact prior metadata planner job results differ')
    artifacts=read(f'actions/runs/{run}/artifacts?per_page=100')
    require(artifacts.get('total_count')==0 and artifacts.get('artifacts')==[],'Prior metadata planner unexpectedly produced an artifact')


def verify_independent_release_failure(read):
    run=53316150252
    prefix=f'actions/runs/{run}/attempts/1'
    info=read(prefix)
    require((info.get('id'),info.get('run_attempt'),info.get('path'),info.get('event'),info.get('head_branch'),info.get('head_sha'),info.get('status'),info.get('conclusion'))==(run,1,'.github/workflows/app-release-candidates.yml','push','main',INDEPENDENT_RELEASE_BASE,'completed','failure') and info.get('repository',{}).get('full_name')==REPO and info.get('head_repository',{}).get('full_name')==REPO,'Exact prior independent-platform run differs')
    jobs=read(prefix+'/jobs?per_page=100');rows=jobs['jobs']
    expected={165114085824: ('plan', 'success'), 165122833346: ('tag', 'success'), 165122833408: ('Wait for exact protected-main Play readiness', 'success'), 165122836013: ('Freeze a no-publish changelog fixture', 'skipped'), 165122867109: ('Freeze the release notes before building', 'success'), 165123130193: ('Android unsigned aab signing input', 'success'), 165123130194: ('Linux amd64 Debian package', 'failure'), 165123130204: ('Android unsigned preview-armv7 signing input', 'success'), 165123130212: ('Android unsigned preview-arm64 signing input', 'success'), 165123130225: ('Windows Sources SDK (reviewed Visual Studio 2022 toolchain)', 'success'), 165123130247: ('Android unsigned preview-x64 signing input', 'success'), 165130241277: ('Windows x64 portable ZIP', 'failure'), 165134026331: ('Verify hosted desktop packages for promotion', 'skipped'), 165134027876: ('Windows per-user Setup from verified same-run ZIP', 'skipped'), 165134028694: ('Publish only verified desktop installers from main', 'skipped'), 165134028727: ('Confirm complete immutable published history', 'skipped'), 165134029412: ('Append only verified Windows Setup to the existing public release', 'skipped')}
    require(jobs['total_count']==len(rows)==len(expected) and {j['id']:(j['name'],j['conclusion']) for j in rows}==expected and all(j.get('run_id')==run and j.get('run_attempt')==1 and j.get('head_sha')==INDEPENDENT_RELEASE_BASE and j.get('status')=='completed' for j in rows),'Exact prior independent-platform job results differ')


def verify_successor_ci(records,read=None,wait=False,monotonic=time.monotonic,sleep=time.sleep):
    if read is None:read=gh
    if 'successor' in records:
        r=records['successor'];verify_exact_ci(r['reviewed_product'],r['ci'],read)
    for r in records.get('rolling_reviews',[]):
        if wait:
            deadline=monotonic()+ROLLING_WAIT_SECONDS
            while True:
                ids=observe_rolling_ci(r['reviewed_product'],read)
                if ids is not None:
                    require(ids==r['ci'],'Reviewed product CI run identity changed')
                    break
                require(monotonic()<deadline,'Reviewed exact product CI incomplete')
                sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
        else:verify_exact_ci(r['reviewed_product'],r['ci'],read)
        proof=r['runtime'];pr=read(f'pulls/{proof["pr"]}')
        require(pr.get('merged') is True and pr.get('merge_commit_sha')==r['reviewed_product'] and pr.get('head',{}).get('sha')==proof['source'] and pr.get('base',{}).get('ref')=='main' and pr.get('base',{}).get('repo',{}).get('full_name')==REPO and pr.get('head',{}).get('repo',{}).get('full_name')==REPO,'Runtime witness does not bind exact merged reviewed product')
    for r in records.get('sources_reviews',[]):verify_sources_merge(r,read)
    if 'sources_repair_review' in records:
        verify_sources_repair_review(records['sources_repair_review'],read)
        require(records.get('sources_review',{}).get('anchor')==REPAIR_PRIOR and
                records['sources_review']['expected_platforms']==SOURCES_ALL,
                'Exact prior all-six Sources repair review required')
        require(records.get('rolling_native') is not None and records.get('rolling_current') is not None,
                'Exact current protected repair CI and installed native proof required')
    if 'desktop_review' in records:
        r=records['desktop_review']
        verify_repair_merge(read,r['pr'],DESKTOP_BASE,r['head'],r['anchor'],r['tree'])
        require(records.get('history_metadata_review',{}).get('anchor')==DESKTOP_BASE and
                records.get('rolling_native') not in (None,DESKTOP_BASE) and
                records.get('rolling_current') not in (None,DESKTOP_BASE),
                'Exact current desktop candidate native and protected-main CI required')
        deadline=monotonic()+ROLLING_WAIT_SECONDS
        while True:
            if observe_rolling_ci(DESKTOP_BASE,read) is not None:break
            require(wait and monotonic()<deadline,'Prior exact desktop predecessor CI incomplete')
            sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
        metadata=observe_normal_native(DESKTOP_BASE,read)
        require(metadata is not None,'Prior exact desktop predecessor installed native QA incomplete')
        verify_normal_native_archive(DESKTOP_BASE,metadata)
    if 'apple_successor_review' in records:
        r=records['apple_successor_review']
        verify_repair_merge(read,r['pr'],APPLE_SUCCESSOR_BASE,r['head'],r['anchor'],r['tree'])
        require(records.get('desktop_review',{}).get('pr')==APPLE_SUCCESSOR_DESKTOP_PR and records.get('rolling_native') not in (None,r['prior_native']) and
            records.get('rolling_current') not in (None,APPLE_SUCCESSOR_BASE),'Exact current Apple successor Android native and protected-main CI required')
        deadline=monotonic()+ROLLING_WAIT_SECONDS
        while True:
            if observe_rolling_ci(APPLE_SUCCESSOR_BASE,read) is not None:break
            require(wait and monotonic()<deadline,'Prior exact Apple successor predecessor CI incomplete')
            sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
        metadata=observe_normal_native(r['prior_native'],read)
        require(metadata is not None,'Prior exact Apple successor predecessor installed native QA incomplete')
        verify_normal_native_archive(r['prior_native'],metadata)
    if 'independent_release_review' in records:
        r=records['independent_release_review']
        verify_repair_merge(read,r['pr'],INDEPENDENT_RELEASE_BASE,r['head'],r['anchor'],r['tree'])
        verify_independent_release_failure(read)
        require(records.get('metadata_read_review',{}).get('anchor')==INDEPENDENT_RELEASE_BASE and r['prior_native']==INDEPENDENT_RELEASE_BASE and records.get('rolling_current') not in (None,INDEPENDENT_RELEASE_BASE) and records.get('rolling_native') not in (None,INDEPENDENT_RELEASE_BASE),'Exact current independent qualification protected-main CI and native proof required')
        require(observe_rolling_ci(INDEPENDENT_RELEASE_BASE,read) is not None,'Prior exact platform predecessor CI incomplete')
        metadata=observe_normal_native(INDEPENDENT_RELEASE_BASE,read)
        require(metadata is not None,'Prior exact platform predecessor installed native QA incomplete')
        verify_normal_native_archive(INDEPENDENT_RELEASE_BASE,metadata)
    if 'metadata_read_review' in records:
        r=records['metadata_read_review']
        verify_repair_merge(read,r['pr'],METADATA_READ_BASE,r['head'],r['anchor'],r['tree'])
        verify_metadata_read_failure(read)
        require(records.get('android_storage_review',{}).get('anchor')==METADATA_READ_BASE and r['prior_native']==METADATA_READ_BASE and records.get('rolling_current') not in (None,METADATA_READ_BASE) and records.get('rolling_native') not in (None,METADATA_READ_BASE),'Exact current metadata retry protected-main CI and native proof required')
        require(observe_rolling_ci(METADATA_READ_BASE,read) is not None,'Prior exact metadata planner predecessor CI incomplete')
        metadata=observe_normal_native(METADATA_READ_BASE,read)
        require(metadata is not None,'Prior exact metadata planner installed native QA incomplete')
        verify_normal_native_archive(METADATA_READ_BASE,metadata)
    if 'android_storage_review' in records:
        r=records['android_storage_review']
        verify_repair_merge(read,r['pr'],ANDROID_STORAGE_BASE,r['head'],r['anchor'],r['tree'])
        verify_android_storage_failure(read)
        require(records.get('windows_diagnostic_review',{}).get('anchor')==ANDROID_STORAGE_BASE and r['prior_native']==ANDROID_STORAGE_PRIOR_NATIVE and
            records.get('rolling_current') not in (None,ANDROID_STORAGE_BASE) and records.get('rolling_native') not in (None,ANDROID_STORAGE_BASE,ANDROID_STORAGE_PRIOR_NATIVE),
            'Exact corrected protected-main CI and fresh installed native proof required')
        # The failed source still must have its own ordinary shared CI; only
        # the expressly verified pre-app native failure is superseded.
        deadline=monotonic()+ROLLING_WAIT_SECONDS
        while True:
            if observe_rolling_ci(ANDROID_STORAGE_BASE,read) is not None:break
            require(wait and monotonic()<deadline,'Prior exact storage predecessor CI incomplete')
            sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
    if 'windows_diagnostic_review' in records:
        r=records['windows_diagnostic_review']
        verify_repair_merge(read,r['pr'],WINDOWS_DIAGNOSTIC_BASE,r['head'],r['anchor'],r['tree'])
        require(records.get('windows_checkout_review',{}).get('anchor')==WINDOWS_DIAGNOSTIC_BASE and r['prior_native']==WINDOWS_DIAGNOSTIC_BASE and records.get('rolling_current') not in (None,WINDOWS_DIAGNOSTIC_BASE) and records.get('rolling_native') not in (None,WINDOWS_DIAGNOSTIC_BASE),'Exact current Windows endpoint/Play continuity protected-main CI and native proof required')
        metadata=observe_normal_native(WINDOWS_DIAGNOSTIC_BASE,read)
        require(metadata is not None,'Prior exact Windows endpoint predecessor installed native QA incomplete')
        verify_normal_native_archive(WINDOWS_DIAGNOSTIC_BASE,metadata)
    if 'windows_checkout_review' in records:
        r=records['windows_checkout_review']
        verify_repair_merge(read,r['pr'],WINDOWS_CHECKOUT_BASE,r['head'],r['anchor'],r['tree'])
        require(records.get('windows_play_review',{}).get('anchor')==WINDOWS_CHECKOUT_BASE and r['prior_native']==WINDOWS_CHECKOUT_BASE and records.get('rolling_current') not in (None,WINDOWS_CHECKOUT_BASE) and records.get('rolling_native') not in (None,WINDOWS_CHECKOUT_BASE),'Exact current Windows checkout/Play notes protected-main CI and native proof required')
        metadata=observe_normal_native(WINDOWS_CHECKOUT_BASE,read)
        require(metadata is not None,'Prior exact Windows checkout predecessor installed native QA incomplete')
        verify_normal_native_archive(WINDOWS_CHECKOUT_BASE,metadata)
    if 'tvos_native_review' in records:
        r=records['tvos_native_review']
        verify_repair_merge(read,r['pr'],TV_REVIEW_BASE,r['head'],r['anchor'],r['tree'])
        verify_tvos_source_evidence(r,read)
        require(records.get('independent_release_review',{}).get('anchor')==TV_REVIEW_BASE and r['prior_native']==TV_REVIEW_BASE and records.get('rolling_current') not in (None,TV_REVIEW_BASE) and records.get('rolling_native') not in (None,TV_REVIEW_BASE),'Exact current TV protected-main CI/native proof required')
        require(observe_rolling_ci(TV_REVIEW_BASE,read) is not None,'Prior exact TV predecessor shared CI incomplete')
        metadata=observe_normal_native(TV_REVIEW_BASE,read)
        require(metadata is not None,'Prior exact TV predecessor installed Android QA incomplete')
        verify_normal_native_archive(TV_REVIEW_BASE,metadata)
    if 'windows_play_review' in records:
        r=records['windows_play_review']
        verify_repair_merge(read,r['pr'],WINDOWS_PLAY_BASE,r['head'],r['anchor'],r['tree'])
        require(records.get('apple_projection_review',{}).get('anchor')==WINDOWS_PLAY_PRIOR_NATIVE and r['prior_native']==WINDOWS_PLAY_PRIOR_NATIVE and records.get('rolling_current') not in (None,WINDOWS_PLAY_BASE) and records.get('rolling_native') not in (None,WINDOWS_PLAY_PRIOR_NATIVE),'Exact current Windows/Play protected-main CI and native proof required')
        metadata=observe_normal_native(WINDOWS_PLAY_PRIOR_NATIVE,read)
        require(metadata is not None,'Prior exact Windows/Play predecessor installed native QA incomplete')
        verify_normal_native_archive(WINDOWS_PLAY_PRIOR_NATIVE,metadata)
    if 'apple_projection_review' in records:
        r=records['apple_projection_review']
        verify_repair_merge(read,r['pr'],APPLE_PROJECTION_BASE,r['head'],r['anchor'],r['tree'])
        require(records.get('apple_successor_review',{}).get('anchor')==APPLE_PROJECTION_BASE and
            r['prior_native']==APPLE_PROJECTION_BASE and records.get('rolling_native') not in (None,APPLE_PROJECTION_BASE) and
            records.get('rolling_current') not in (None,APPLE_PROJECTION_BASE),'Exact current Apple projection Android native and protected-main CI required')
        deadline=monotonic()+ROLLING_WAIT_SECONDS
        while True:
            if observe_rolling_ci(APPLE_PROJECTION_BASE,read) is not None:break
            require(wait and monotonic()<deadline,'Prior exact Apple projection predecessor CI incomplete')
            sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
        metadata=observe_normal_native(APPLE_PROJECTION_BASE,read)
        require(metadata is not None,'Prior exact Apple projection predecessor installed native QA incomplete')
        verify_normal_native_archive(APPLE_PROJECTION_BASE,metadata)
    if 'history_metadata_review' in records:
        r=records['history_metadata_review']
        verify_repair_merge(read,r['pr'],HISTORY_MERGED,r['head'],r['anchor'],r['tree'])
        verify_history_metadata_failure(read)
        require(records.get('history_control_review',{}).get('anchor')==HISTORY_MERGED and
                records.get('rolling_native') not in (None,HISTORY_BASE,HISTORY_MERGED) and
                records.get('rolling_current') not in (None,HISTORY_MERGED),
                'Exact current metadata-corrected native and protected-main CI required')
    if 'history_control_review' in records:
        r=records['history_control_review']
        verify_repair_merge(read,HISTORY_PR,HISTORY_BASE,r['head'],r['anchor'],r['tree'])
        if r['scope']==HISTORY_RECOVERY_SCOPE:
            verify_history_recovery(read)
            require(records.get('rolling_native')!=HISTORY_BASE,'Fresh recovery requires new exact-source native QA')
        require(records.get('sources_repair_review',{}).get('anchor')==HISTORY_BASE and
                records.get('rolling_current') is not None and records.get('rolling_native') is not None,
                'Exact prior/current history qualification required')
        deadline=monotonic()+ROLLING_WAIT_SECONDS
        while True:
            if observe_rolling_ci(HISTORY_BASE,read) is not None:break
            require(wait and monotonic()<deadline,'Prior exact history CI incomplete')
            sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
        if records['rolling_current']!=r['anchor']:
            deadline=monotonic()+ROLLING_WAIT_SECONDS
            while True:
                if observe_rolling_ci(r['anchor'],read) is not None:break
                require(wait and monotonic()<deadline,'Exact history control merge CI incomplete')
                sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
        if records['rolling_native']!=HISTORY_BASE:
            metadata=observe_normal_native(HISTORY_BASE,read)
            require(metadata is not None,'Prior exact history installed native QA incomplete')
            verify_normal_native_archive(HISTORY_BASE,metadata)
    native=records.get('rolling_native')
    if native is not None:
        deadline=monotonic()+ROLLING_WAIT_SECONDS
        while True:
            metadata=observe_normal_native(native,read)
            if metadata is not None:
                verify_normal_native_archive(native,metadata)
                break
            require(wait and monotonic()<deadline,'Normal exact-source installed Android QA incomplete')
            sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))
    source=records.get('rolling_current')
    if source is not None:
        deadline=monotonic()+ROLLING_WAIT_SECONDS
        while True:
            if observe_rolling_ci(source,read) is not None:return
            require(wait and monotonic()<deadline,'Exact current protected main CI incomplete')
            sleep(min(ROLLING_POLL_SECONDS,max(0,deadline-monotonic())))


def gh(path):
    # Use the existing authenticated read-only GitHub client on fixed public
    # metadata paths. The protected plan has Actions read only; native builds
    # never receive this token. Avoid shared anonymous runner-rate exhaustion.
    require(re.fullmatch(r'actions/(?:runs/[1-9][0-9]*/attempts/1(?:/jobs\?per_page=100)?|artifacts/[1-9][0-9]*|runs/[1-9][0-9]*/artifacts\?per_page=100|workflows/(?:app-ui-regression|app-feature-docs|guided-android-runtime-qualification)\.yml/runs\?branch=main&event=push&head_sha=[a-f0-9]{40}&per_page=100)|pulls/[1-9][0-9]*|git/commits/[a-f0-9]{40}|git/ref/tags/v0\.1\.0-alpha\.384|compare/[a-f0-9]{40}\.\.\.[a-f0-9]{40}',path), 'Unexpected hosted metadata path')
    # Read-only metadata may briefly return a gateway/server failure while
    # another exact job is finishing. Never retry an authorization error,
    # malformed successful response, missing proof, or any mutation.
    args=['gh','api','--hostname','github.com',f'repos/{REPO}/{path}']
    for attempt in range(3):
        try:
            raw=subprocess.check_output(args,stderr=subprocess.PIPE,timeout=30)
            break
        except (subprocess.CalledProcessError,subprocess.TimeoutExpired) as exc:
            transient=isinstance(exc,subprocess.TimeoutExpired) or bool(re.search(rb'\bHTTP (?:500|502|503|504)\b',exc.stderr or b''))
            if not transient or attempt==2:
                raise ValueError('Hosted proof metadata read unavailable') from None
            time.sleep((5,15)[attempt])
    require(0<len(raw)<=2<<20,'Unexpected hosted proof metadata bounds')
    return json.loads(raw,object_pairs_hook=unique)


def hosted_metadata(r,read=gh):
    h=r['hosted'];run=h['run_id']; source=r['source']
    info=read(f'actions/runs/{run}/attempts/1')
    require((info.get('id'),info.get('run_attempt'),info.get('path'),info.get('event'),info.get('head_sha'),info.get('status'),info.get('conclusion'))==(run,1,HOST_WORKFLOW,'pull_request',source,'completed','success') and info.get('repository',{}).get('full_name')==REPO and info.get('head_repository',{}).get('full_name')==REPO,'Actual original exact hosted native Android proof not successful')
    jobs=read(f'actions/runs/{run}/attempts/1/jobs?per_page=100');rows=jobs['jobs']
    require(jobs['total_count']==len(rows)<=100,'Incomplete hosted proof jobs')
    exact=[j for j in rows if j.get('name')=='runtime-qa'];require(len(exact)==1 and exact[0].get('id')==h['job_id'] and exact[0].get('head_sha')==source and exact[0].get('run_id')==run and exact[0].get('run_attempt')==1 and exact[0].get('conclusion')=='success','Exact hosted runtime job absent or unsuccessful')
    # The immutable observation digest is reviewed and retained in the source
    # receipt. The original job/attempt must be real, not a local QA flag.
    # Expired hosted artifacts require re-proof/review, never hash-only fallback.
    art=read(f'actions/artifacts/{h["artifact_id"]}')
    wf=art.get('workflow_run',{})
    require(art.get('name')==HOST_ARTIFACT and art.get('id')==h['artifact_id'] and art.get('expired') is False and art.get('digest')=='sha256:'+h['artifact_sha256'] and wf.get('id')==run and wf.get('head_sha')==source,'Hosted native observation artifact unavailable or differs')
    require(type(art.get('size_in_bytes')) is int and 0<art['size_in_bytes']<=MAX_HOSTED_ARCHIVE,'Hosted observation archive bounds changed')
    return art


def hosted_archive(r,metadata,read_archive=None):
    """Read the actual original public Actions observation archive, not just its digest.

    Only future qualified protected plan uses the existing read-only gh client
    which already reads exact release metadata. No key or token handling, no
    artifact download while the marker is held. No extraction/private output.
    """
    h=r['hosted']
    if read_archive is None:
        argv=['gh','api','--hostname','github.com',f'repos/{REPO}/actions/artifacts/{h["artifact_id"]}/zip']
        with subprocess.Popen(argv,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as proc:
            try: raw=proc.stdout.read(MAX_HOSTED_ARCHIVE+1)
            finally: proc.stdout.close()
            require(proc.wait()==0,'Original hosted observation archive unavailable')
    else: raw=read_archive(h['artifact_id'])
    require(len(raw)==metadata['size_in_bytes'] and len(raw)<=MAX_HOSTED_ARCHIVE and sha(raw)==h['artifact_sha256'],'Original hosted observation archive bytes differ')
    with ZipFile(io.BytesIO(raw)) as z:
        rows=z.infolist();require(len(rows)==len({x.filename for x in rows}),'Duplicate hosted evidence member')
        for name,expected in (('package-receipt.txt',h['package_receipt_sha256']),('runtime-receipt.txt',h['runtime_receipt_sha256'])):
            item=z.getinfo(name)
            require(stat.S_IFMT(item.external_attr>>16) in (0,stat.S_IFREG) and not item.is_dir() and 0<item.file_size<=MAX_RECEIPT,'Unsafe hosted proof receipt member')
            value=z.read(item);require(sha(value)==expected,'Hosted native receipt bytes differ: '+name)
            if name=='package-receipt.txt':
                require(value.splitlines()[0]==b'Exact source '+r['source'].encode(),'Hosted QA actually targeted another source')
            else:
                require(value.startswith(b'Actual installed disposable API35 x64 Android. Native WebView phase pixel delta ') and b'Self-paced visual phase binding and synthetic three-lane shared audio clock tested;' in value,'Hosted runtime witness is absent or not the agreed native QA')



def reviewed_play_log(repo,source,identity,read_live):
    """Exact reviewed public job log; allow a byte-identical retained snapshot
    when GitHub's scoped workflow token cannot download the original log.
    Provider job and artifact metadata and the original artifact remain live.
    A successful but different live response is never replaced by the snapshot.
    """
    live=read_live(identity['job_id'])
    if live is not None:
        return live
    compressed=blob(repo,source,PLAY_LOG_SNAPSHOT)
    require(compressed is not None and 0<len(compressed)<=MAX_HOSTED_ARCHIVE,'Original Play job log and reviewed snapshot unavailable')
    with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as f:
        raw=f.read(MAX_HOSTED_ARCHIVE+1)
    require(0<len(raw)<=MAX_HOSTED_ARCHIVE and sha(raw)==identity['supplemental_ui_capture_failure_sha256'],'Reviewed Play job log snapshot bytes differ')
    return raw


def play_pre_delivery_archive(repo,source,records,read=gh,read_archive=None):
    r=records['play_pre_delivery'];h=r['hosted_play']
    if read_archive is None:
        def read_archive(artifact_id):
            require(type(artifact_id) is int and artifact_id==h['artifact_id'],'Wrong reviewed Play artifact ID')
            argv=['gh','api','--hostname','github.com',f'repos/{REPO}/actions/artifacts/{artifact_id}/zip']
            with subprocess.Popen(argv,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as proc:
                try:raw=proc.stdout.read(MAX_HOSTED_ARCHIVE+1)
                finally:proc.stdout.close()
                require(proc.wait()==0,'Original held Play observation archive unavailable')
            return raw
    def read_log(job_id):
        require(type(job_id) is int and job_id==h['job_id'],'Wrong reviewed Play job log ID')
        with subprocess.Popen(['gh','api','--hostname','github.com',f'repos/{REPO}/actions/jobs/{job_id}/logs'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as proc:
            try:raw=proc.stdout.read(MAX_HOSTED_ARCHIVE+1)
            finally:proc.stdout.close()
            return raw if proc.wait()==0 else None
    return sequence.verify_play_shaped_artifact(r['source'],h,read,read_archive,lambda _:reviewed_play_log(repo,source,h,read_log))

def protected_env(source,env=None):
    if env is None:env=os.environ
    require(all(env.get(k)==v for k,v in {'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_EVENT_NAME':'push','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','GITHUB_SHA':source}.items()),'Guided production candidate requires original protected main push; no manual/rehearsal downgrade')


def verified_release_plan(source,mode,env=None):
    """Reuse the successful exact protected plan's already validated provider proof.

    This is only the existing Android job dependency, not a user/runner flag
    admitting other sources. Independent local signer and Play writer lack
    these job outputs and recheck original provider metadata normally.
    """
    if env is None:env=os.environ
    if 'OCF_GUIDED_PLAN_RESULT' not in env:return False
    protected_env(source,env)
    require(mode in GUIDED_MODES and env.get('OCF_GUIDED_PLAN_RESULT')=='success'
            and env.get('SOURCE')==source and env.get('GUIDED_ANDROID_MODE')==mode,
            'Exact protected Android release plan proof absent or differs')
    return True


def notice_files(root):
    dirs=('stillwater','stillwater-light-box','stillwater-paths')
    names=[f'docs/third-party/{d}/{n}' for d in dirs for n in ('INTEGRATION.md','runtime-receipt.json')]
    names += [f'docs/third-party/{d}/{n}' for d in dirs[1:] for n in ('OFL-Cormorant.txt','OFL-DM-Sans.txt')]
    names += ['docs/third-party/opal/receipt.json','docs/third-party/mpfb-humanoid/ATTRIBUTION.md','docs/third-party/mpfb-humanoid/LICENSE.ASSETS.md','docs/third-party/mpfb-humanoid/LICENSE.md']
    content=importlib.import_module('regular-locale-payload')
    return {NOTICE_ROOT+n.removeprefix('docs/third-party/'):content.read_regular(root,n,128<<10) for n in names}


def archive_binding(repo,source,product,mode,marker):
    expected=blob(repo,source,MARKER)
    p=product/MARKER
    require(not p.is_symlink() and ((not p.exists() and expected is None) or (p.is_file() and p.read_bytes()==expected)),'Product archive guided policy differs')
    successor=blob(repo,source,SUCCESSOR); sp=product/SUCCESSOR
    require(not sp.is_symlink() and ((successor is None and not sp.exists()) or (sp.is_file() and sp.read_bytes()==successor)),'Product archive successor review differs')
    rolling=blob(repo,source,ROLLING); rp=product/ROLLING
    require(not rp.is_symlink() and ((rolling is None and not rp.exists()) or (rp.is_file() and rp.read_bytes()==rolling)),'Product archive rolling review differs')
    sources=blob(repo,source,SOURCES_BOOTSTRAP); sp=product/SOURCES_BOOTSTRAP
    require(not sp.is_symlink() and ((sources is None and not sp.exists()) or (sp.is_file() and sp.read_bytes()==sources)),'Product archive Sources review differs')
    history=blob(repo,source,HISTORY_RECEIPT); hp=product/HISTORY_RECEIPT
    require(not hp.is_symlink() and ((history is None and not hp.exists()) or
            (hp.is_file() and hp.read_bytes()==history)),'Product archive history control review differs')
    metadata=blob(repo,source,HISTORY_METADATA_RECEIPT); mp=product/HISTORY_METADATA_RECEIPT
    require(not mp.is_symlink() and ((metadata is None and not mp.exists()) or
            (mp.is_file() and mp.read_bytes()==metadata)),'Product archive history metadata review differs')
    desktop=blob(repo,source,DESKTOP_RECEIPT); dp=product/DESKTOP_RECEIPT
    require(not dp.is_symlink() and ((desktop is None and not dp.exists()) or
            (dp.is_file() and dp.read_bytes()==desktop)),'Product archive desktop candidate review differs')
    if desktop is not None:
        for name in DESKTOP_GATES:
            dp=product/name
            require(dp.is_file() and not dp.is_symlink() and dp.read_bytes()==blob(repo,source,name),
                    'Product archive desktop candidate capability differs: '+name)
    apple_successor=blob(repo,source,APPLE_SUCCESSOR_RECEIPT); ap=product/APPLE_SUCCESSOR_RECEIPT
    require(not ap.is_symlink() and ((apple_successor is None and not ap.exists()) or
        (ap.is_file() and ap.read_bytes()==apple_successor)),'Product archive Apple successor review differs')
    if apple_successor is not None:
        for name in APPLE_SUCCESSOR_INPUTS:
            ap=product/name
            require(ap.is_file() and not ap.is_symlink() and ap.read_bytes()==blob(repo,source,name),
                'Product archive exact reviewed Apple successor input differs: '+name)
    independent_release=blob(repo,source,INDEPENDENT_RELEASE_RECEIPT); ir=product/INDEPENDENT_RELEASE_RECEIPT
    require(not ir.is_symlink() and ((independent_release is None and not ir.exists()) or (ir.is_file() and ir.read_bytes()==independent_release)),'Product archive exact reviewed independent platform receipt differs')
    metadata_read=blob(repo,source,METADATA_READ_RECEIPT); mr=product/METADATA_READ_RECEIPT
    require(not mr.is_symlink() and ((metadata_read is None and not mr.exists()) or (mr.is_file() and mr.read_bytes()==metadata_read)),'Product archive exact reviewed metadata read retry receipt differs')
    android_storage=blob(repo,source,ANDROID_STORAGE_RECEIPT); ad=product/ANDROID_STORAGE_RECEIPT
    require(not ad.is_symlink() and ((android_storage is None and not ad.exists()) or (ad.is_file() and ad.read_bytes()==android_storage)),'Product archive exact reviewed Android storage readiness receipt differs')
    windows_diagnostic=blob(repo,source,WINDOWS_DIAGNOSTIC_RECEIPT); wd=product/WINDOWS_DIAGNOSTIC_RECEIPT
    require(not wd.is_symlink() and ((windows_diagnostic is None and not wd.exists()) or (wd.is_file() and wd.read_bytes()==windows_diagnostic)),'Product archive exact reviewed Windows endpoint/Play continuity receipt differs')
    windows_checkout=blob(repo,source,WINDOWS_CHECKOUT_RECEIPT); wc=product/WINDOWS_CHECKOUT_RECEIPT
    require(not wc.is_symlink() and ((windows_checkout is None and not wc.exists()) or (wc.is_file() and wc.read_bytes()==windows_checkout)),'Product archive exact reviewed Windows checkout/Play notes receipt differs')
    tvos_native=blob(repo,source,TV_REVIEW_RECEIPT); tv=product/TV_REVIEW_RECEIPT
    require(not tv.is_symlink() and ((tvos_native is None and not tv.exists()) or (tv.is_file() and tv.read_bytes()==tvos_native)),'Product archive reviewed TV source receipt differs')
    if tvos_native is not None:
        evidence=product/TV_REVIEW_EVIDENCE
        require(not evidence.is_symlink() and evidence.is_file() and evidence.read_bytes()==blob(repo,source,TV_REVIEW_EVIDENCE),'Product archive actual TV native evidence differs')
    windows_play=blob(repo,source,WINDOWS_PLAY_RECEIPT); wp=product/WINDOWS_PLAY_RECEIPT
    require(not wp.is_symlink() and ((windows_play is None and not wp.exists()) or (wp.is_file() and wp.read_bytes()==windows_play)),'Product archive exact reviewed Windows/Play repair receipt differs')
    apple_projection=blob(repo,source,APPLE_PROJECTION_RECEIPT); ap=product/APPLE_PROJECTION_RECEIPT
    require(not ap.is_symlink() and ((apple_projection is None and not ap.exists()) or
        (ap.is_file() and ap.read_bytes()==apple_projection)),'Product archive Apple projection refresh review differs')
    repair=blob(repo,source,SOURCES_REPAIR); pp=product/SOURCES_REPAIR
    require(not pp.is_symlink() and ((repair is None and not pp.exists()) or
            (pp.is_file() and pp.read_bytes()==repair)),'Product archive repair review differs')
    if repair is not None:
        for rel in REPAIR_SCRIPT_PATHS:
            build=product/rel
            require(build.is_file() and not build.is_symlink() and build.read_bytes()==blob(repo,source,rel),
                    'Product archive exact reviewed SDK build script differs: '+rel)
    if sources is not None:
        rel='packaging/audio-sources/verify-mega-android.py' if decode(sources)['expected_platforms']==SOURCES_ALL else 'packaging/audio-sources/verify-mega-android-arm64.py'
        require((repo/rel).read_bytes()==(product/rel).read_bytes(),'Control/product Sources SDK verifier differs')
    if rolling is not None:
        proof=decode(rolling)['runtime']['path'];w=product/proof
        require(w.is_file() and not w.is_symlink() and w.read_bytes()==blob(repo,source,proof),'Product archive rolling runtime proof differs')
    if mode in GUIDED_MODES:
        require(marker==expected,'Exact guided production marker differs')
        for kind in requirement_set(parse_marker(marker)):
            p=product/(EVIDENCE+kind+'.json')
            require(p.is_file() and not p.is_symlink() and p.read_bytes()==blob(repo,source,EVIDENCE+kind+'.json'),'Product archive qualification differs')
        # The exact same source verifier and content/localized-note algorithms
        # must run on the protected control and archived product.
        verifiers=('guided_android_release_policy.py','check-guided-release-content.py','check-guided-android-assets.py','prepare-apple-guided-visual.py','regular-locale-payload.py','regular-locale-pins.json','stage-localized-release-notes.py','sync-repository-changelog.py','check-localized-release-notes.py','bundled_changelog.py')
        if mode==PENDING:verifiers+=('guided_android_alpha_sequence.py',)
        for rel in verifiers:
            require((repo/'packaging'/rel).read_bytes()==(product/'packaging'/rel).read_bytes(),'Control/product guided content verifier differs: '+rel)


def require_product_candidate(source,records):
    # The exact control merge can retain historical qualification for later
    # candidates, but is itself never a new package/release source.
    require(records.get('metadata_only_source')!=source,'Reviewed Apple metadata-only control is not a product release candidate')
    history=records.get('history_control_review',{})
    require(history.get('anchor')!=source or
            (history.get('scope')==HISTORY_RECOVERY_SCOPE and records.get('rolling_native')==source),
            'Exact Play/history control merge is not a product release candidate')
    metadata=records.get('history_metadata_review',{})
    require(metadata.get('anchor')!=source or records.get('rolling_native')==source,
            'Exact metadata correction requires new candidate native qualification')
    desktop=records.get('desktop_review',{})
    require(desktop.get('anchor')!=source or records.get('rolling_native')==source,
            'Exact desktop candidate requires new native qualification')
    independent_release=records.get('independent_release_review',{})
    require(independent_release.get('anchor')!=source or records.get('rolling_native')==source,'Independent platform release requires new native qualification')
    metadata_read=records.get('metadata_read_review',{})
    require(metadata_read.get('anchor')!=source or records.get('rolling_native')==source,'Exact metadata read retry requires new native qualification')
    android_storage=records.get('android_storage_review',{})
    require(android_storage.get('anchor')!=source or records.get('rolling_native')==source,'Exact Android storage readiness repair requires new native qualification')
    windows_diagnostic=records.get('windows_diagnostic_review',{})
    require(windows_diagnostic.get('anchor')!=source or records.get('rolling_native')==source,'Exact Windows endpoint/Play continuity repair requires new native qualification')
    windows_checkout=records.get('windows_checkout_review',{})
    require(windows_checkout.get('anchor')!=source or records.get('rolling_native')==source,'Exact Windows checkout/Play notes repair requires new native qualification')
    tvos_native=records.get('tvos_native_review',{})
    require(tvos_native.get('anchor')!=source or records.get('rolling_native')==source,'Exact TV product successor requires new native qualification')
    windows_play=records.get('windows_play_review',{})
    require(windows_play.get('anchor')!=source or records.get('rolling_native')==source,'Exact Windows/Play repair requires new native qualification')
    projection=records.get('apple_projection_review',{})
    require(projection.get('anchor')!=source or records.get('rolling_native')==source,
            'Exact Apple projection refresh requires new native qualification')


def stage(repo,source,product,channel):
    require(channel in ('github-preview','play'),'Unexpected guided production route')
    mode,marker,records=selected(repo,source);require(mode in GUIDED_MODES,'Held source cannot stage a guided candidate')
    require_product_candidate(source,records)
    protected_env(source)
    require(command(repo,'rev-parse','HEAD').decode().strip()==source and not command(repo,'status','--porcelain','--untracked-files=no'),'Clean exact protected product checkout required')
    require(not (product/'.git').exists(),'Use an exact fresh product archive')
    archive_binding(repo,source,product,mode,marker)
    # The original protected plan already fetched and verified the actual
    # provider proof once. Do not pass its read token into native builds.
    if not verified_release_plan(source,mode):
        verify_successor_ci(records)
        hosted_metadata(records['hosted_android'])
        if mode==PENDING:play_pre_delivery_archive(repo,source,records)
    out=product/ARCHIVE_ROOT
    cursor=product
    for part in ARCHIVE_ROOT.split('/'):
        cursor=cursor/part;require(not cursor.is_symlink(),'Redirected guided release source stage')
    require(not out.exists(),'Refusing prior guided release stage')
    contents={PACKAGE_MARK:marker,**notice_files(product)}
    successor=blob(repo,source,SUCCESSOR)
    if successor is not None:contents[PACKAGE_SUCCESSOR]=successor
    rolling=blob(repo,source,ROLLING)
    if rolling is not None:contents[PACKAGE_ROLLING]=rolling
    sources=blob(repo,source,SOURCES_BOOTSTRAP)
    if sources is not None:contents[PACKAGE_SOURCES]=sources
    for name,data in contents.items():
        p=out/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
    return sha(marker)


def verify_package(repo,source,product,package,channel,version,build,frozen,arch=None):
    require(channel in ('github-preview','play'),'Unexpected guided Android package channel')
    with ZipFile(package) as archive:
        require(not any(n.endswith('/ocf-sources-local-qualification.txt') for n in archive.namelist()),
                'Local Sources qualification cannot be signed or released')
    mode,marker,records=selected(repo,source);require_product_candidate(source,records);archive_binding(repo,source,product,mode,marker)
    if blob(repo,source,MARKER) is None:return mode
    if mode in GUIDED_MODES and not verified_release_plan(source,mode):
        verify_successor_ci(records)
        hosted_metadata(records['hosted_android'])
        if mode==PENDING:play_pre_delivery_archive(repo,source,records)
    kind='apk' if channel=='github-preview' else 'aab';prefix='assets/' if kind=='apk' else 'base/assets/'
    guided_assets=importlib.import_module('check-guided-android-assets')
    # Bound all expected data before the existing closed-set asset validator
    # reads it; a malformed package must not inflate unbounded members.
    expected_guided=guided_assets.expected_assets(product)
    with ZipFile(package) as archive:
        names=archive.namelist();require(len(names)==len(set(names)),'Duplicate guided APK/AAB member')
        for name,value in expected_guided.items():
            if mode in GUIDED_MODES or name.startswith('flutter_assets/'):
                item=archive.getinfo(prefix+name)
                require(stat.S_IFMT(item.external_attr>>16) in (0,stat.S_IFREG) and item.file_size==len(value),'Unsafe guided package asset size or type: '+name)
    guided_assets.verify(product,package,kind,mode in GUIDED_MODES)
    if 'sources_review' in records:verify_sources_package(product,package,records['sources_review']['expected_platforms'],channel,arch)
    with ZipFile(package) as archive:
        members={n for n in archive.namelist() if n.startswith(prefix+NOTICE_ROOT) or n in (prefix+PACKAGE_MARK,prefix+PACKAGE_SUCCESSOR,prefix+PACKAGE_ROLLING,prefix+PACKAGE_SOURCES)}
        if mode==ORDINARY:
            require(not members,'Held package unexpectedly contains guided production policy or notices');return mode
        expected={PACKAGE_MARK:marker,**notice_files(product)}
        successor=blob(repo,source,SUCCESSOR)
        if successor is not None:expected[PACKAGE_SUCCESSOR]=successor
        rolling=blob(repo,source,ROLLING)
        if rolling is not None:expected[PACKAGE_ROLLING]=rolling
        sources=blob(repo,source,SOURCES_BOOTSTRAP)
        if sources is not None:expected[PACKAGE_SOURCES]=sources
        require(members=={prefix+n for n in expected},'Missing or unexpected guided production source notices')
        for name,value in expected.items():
            item=archive.getinfo(prefix+name)
            require(stat.S_IFMT(item.external_attr>>16) in (0,stat.S_IFREG) and item.file_size==len(value) and archive.read(item)==value,'Guided production source notice differs: '+name)
        lib='lib/' if kind=='apk' else 'base/lib/'
        abis={'arm64':'arm64-v8a','x64':'x86_64','armv7':'armeabi-v7a'}
        expected_abis={abis[arch]} if kind=='apk' else set(abis.values())
        libs={name[len(lib):].split('/')[0]:name for name in archive.namelist() if re.fullmatch(re.escape(lib)+r'[^/]+/libocf_engine\.so',name)}
        require(set(libs)==expected_abis,'Guided native engine ABI inventory differs')
        with tempfile.TemporaryDirectory(prefix='ocf-guided-exports-') as tmp:
            for abi,name in libs.items():
                require(0<archive.getinfo(name).file_size<=128<<20,'Unexpected guided engine member size')
                path=Path(tmp)/(abi+'.so');path.write_bytes(archive.read(name))
                symbols=subprocess.check_output(['readelf','--wide','--dyn-syms',str(path)],text=True)
                for symbol in ('ocf_play_guided_visual_mix_v1','ocf_guided_visual_mix_gain_v1'):
                    require(any(re.search(r'\bFUNC\s+(?:GLOBAL|WEAK)\s+DEFAULT\s+(?!UND\b)\S+\s+'+symbol+r'$',line) for line in symbols.splitlines()),'Missing guided engine dynamic export '+symbol)
    content=importlib.import_module('check-guided-release-content')
    checked=content.check(product,source,channel,version,build,frozen,sha(frozen),package=package)
    require(checked['exact_content_bytes_verified'] and not checked['publication_authorized'],'Guided candidate content check failed')
    return mode


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',required=True);p.add_argument('--normal-runtime-route',action='store_true');p.add_argument('--protected-build',action='store_true');p.add_argument('--prepare-archive',type=Path);p.add_argument('--channel',choices=('github-preview','play'));p.add_argument('--verify-package',type=Path);p.add_argument('--product',type=Path);p.add_argument('--version');p.add_argument('--build',type=int);p.add_argument('--frozen',type=Path);p.add_argument('--arch',choices=('arm64','x64','armv7'))
    a=p.parse_args()
    try:
        if a.normal_runtime_route:
            protected_env(a.source)
            require(command(ROOT,'rev-parse','HEAD').decode().strip()==a.source,'Normal native QA must run on exact protected source')
            mode,_,records=selected(ROOT,a.source)
            print('android' if mode in GUIDED_MODES and records.get('rolling_native')==a.source else 'none')
        elif a.prepare_archive:
            require(a.protected_build and a.channel is not None and a.verify_package is None,'Protected production staging only')
            print(stage(ROOT,a.source,a.prepare_archive,a.channel))
        elif a.verify_package:
            require(a.product and a.channel and a.version and a.build and a.frozen,'Exact package verification inputs required')
            mode=verify_package(ROOT,a.source,a.product,a.verify_package,a.channel,a.version,a.build,a.frozen.read_bytes(),a.arch)
            print(mode)
        else:
            mode,_,records=selected(ROOT,a.source)
            require_product_candidate(a.source,records)
            if mode in GUIDED_MODES:
                require(a.protected_build,'Qualified source must use protected original production route')
                protected_env(a.source);verify_successor_ci(records,wait=True);hosted=records['hosted_android'];hosted_archive(hosted,hosted_metadata(hosted))
                if mode==PENDING:play_pre_delivery_archive(ROOT,a.source,records)
            print(mode)
    except (ValueError,OSError,KeyError,subprocess.CalledProcessError) as exc:p.error(str(exc))

if __name__=='__main__':main()
