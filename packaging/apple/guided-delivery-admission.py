#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Dormant additional Apple guided delivery staging/admission; no provider calls.

A protected reviewed control commit must pin independent exact-source evidence
before this adapter can stage normal runtime assets and matching native/Dart
binding. Existing Apple channel admission, signing, archive verification,
ledger, upload/notarization and actual delivery checks remain separate.
No current workflow invokes this adapter; policy is held.
"""
from argparse import ArgumentParser
from hashlib import sha256
from importlib import import_module
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
POLICY = 'packaging/apple/guided-delivery-policy.json'
sys.path.insert(0, str(ROOT/'packaging'))
assets = import_module('prepare-apple-guided-visual')
content = import_module('check-guided-release-content')
locale = import_module('regular-locale-payload')
notes = import_module('stage-localized-release-notes')
host = import_module('verify-guided-native-host-receipt')
HEX40 = re.compile(r'[a-f0-9]{40}\Z')
HEX64 = re.compile(r'[a-f0-9]{64}\Z')
PREVIEW = 'org.ocfproject.ocfPreview'
PRODUCTION = 'org.ocfproject.ocf'
ROUTES = {
    'ios-unsigned-preview': ('ios', 'preview', 'apple-unsigned-preview.yml'),
    'ios-owner-adhoc': ('ios', 'production', 'apple-ios-adhoc-owner.yml'),
    'ios-internal-qa': ('ios', 'production', 'apple-internal-qa-ios.yml'),
    'ios-autonomous-internal': ('ios', 'production', 'apple-autonomous-qa.yml'),
    'ios-testflight': ('ios', 'production', 'apple-testflight.yml'),
    'macos-unsigned-preview': ('macos', 'preview', 'apple-unsigned-preview.yml'),
    'macos-developer-id': ('macos', 'production', 'apple-notarization.yml'),
    'macos-store': ('macos', 'production', 'apple-mac-app-store.yml'),
}
# No public release receipt is synthesized here. Normalized evidence wrappers
# must be independently reviewed/pinned in the protected control commit;
# raw evidence remains in the owner's existing immutable ledger/evidence store.
CHECKS = {
    'physical': {'actual_device', 'full_detailed_host', 'all_scenes_and_real_pixels', 'cue_seek_pause_gaps', 'audio_mix_and_routes', 'saved_settings_and_transfer', 'reduced_motion_lifecycle_awake', 'native_picker_privacy', 'all_advertised_locale_inner_outer', 'unchanged_english'},
    'archive': {'exact_archive_to_app_binding', 'actual_bundle_version_build', 'exact_architectures_and_platform_sdk', 'native_and_dart_normal_marks', 'proof_marks_absent', 'actual_dynamic_guided_mix_exports', 'no_labs_or_android_exports'},
    'signing': {'separate_existing_channel_policy', 'exact_candidate_signature_and_identity', 'profile_entitlements_or_hardened_runtime', 'privacy_and_permissions', 'no_release_or_store_bypass'},
    'upgrade': {'same_identity_upgrade', 'existing_library_and_settings_preserved', 'rollback_verified', 'portable_typed_recipe_and_preferences'},
    'review': {'exact_source_and_full_scope_reviewed', 'actual_host_run_and_job_independently_verified', 'actual_artifact_and_raw_receipts_reviewed', 'exact_frozen_notes_and_advertised_locales_reviewed', 'separate_release_approval_required'},
    'existing-admission': {'protected_channel_guard_verified', 'immutable_source_release_and_build_ledger_verified', 'required_ci_and_runner_verified', 'no_competing_delivery_lane', 'existing_store_or_encryption_hold_preserved'},
}
FILES = {'host.json', 'content.json'} | {kind+'.json' for kind in CHECKS}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def valid_hash(value, regex=HEX64):
    return isinstance(value, str) and regex.fullmatch(value) is not None and any(c != '0' for c in value)


def digest(raw):
    return sha256(raw).hexdigest()


def canonical(value):
    return (json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=True, allow_nan=False)+'\n').encode()


def git(*args):
    return subprocess.check_output(['git', '--no-replace-objects', '-C', str(ROOT), *args])


def read_policy(raw, route):
    data = json.loads(raw, object_pairs_hook=host.unique)
    require(type(data) is dict and set(data)=={'schema','admitted','routes'} and type(data['schema']) is int and data['schema']==1 and set(data['routes'])==set(ROUTES), 'Malformed held Apple guided delivery policy')
    require(data['admitted'] is True and route in ROUTES and data['routes'][route] is not None, 'Apple guided delivery held; no staged assets or signer authorization')
    d = data['routes'][route]
    required = {'source','build','tag','candidate_archive_sha256','frozen_history_sha256','locale_receipt_sha256','host_run','host_job','evidence'}
    require(type(d) is dict and set(d) in (required, required | {'native_marketing_version','evidence_archive'}) and valid_hash(d['source'],HEX40) and type(d['build']) is int and 1<=d['build']<=9999 and d['tag']==f"v0.1.0-alpha.{d['build']}", 'Invalid exact guided delivery source or build')
    require('native_marketing_version' not in d or (route in ('ios-testflight','macos-store') and d['native_marketing_version']=='1.0'), 'Unexpected explicit guided Store marketing version')
    if 'native_marketing_version' in d:
        a=d['evidence_archive']
        require(type(a) is dict and set(a)=={'artifact_id','run_id','head_sha','sha256'} and all(type(a[k]) is int and a[k]>0 for k in ('artifact_id','run_id')) and valid_hash(a['head_sha'],HEX40) and valid_hash(a['sha256']), 'Missing exact reviewed guided evidence archive identity')
    require(all(valid_hash(d[k]) for k in ('candidate_archive_sha256','frozen_history_sha256','locale_receipt_sha256')) and all(type(d[k]) is int and d[k]>0 for k in ('host_run','host_job')), 'Missing independent artifact/provenance or actual host run/job')
    require(type(d['evidence']) is dict and set(d['evidence'])==FILES and all(valid_hash(v) for v in d['evidence'].values()) and len(set(d['evidence'].values()))==len(FILES), 'Missing independent receipt pins')
    return d


def check_context(d, route, env):
    platform, identity, workflow = ROUTES[route]
    expected = {'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'workflow_dispatch',
                'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
                'GITHUB_WORKFLOW_REF':f'ocfproject-org/ocf-app/.github/workflows/{workflow}@refs/heads/main',
                'OCF_REVIEWED_SHA':d['source'],'OCF_APPLE_BUILD_NUMBER':str(d['build']),'OCF_APPLE_VERSION':d.get('native_marketing_version','0.1.0')}
    require(all(env.get(k)==v for k,v in expected.items()), 'Protected exact Apple route context mismatch')
    if 'native_marketing_version' in d:
        require(route in ('ios-testflight','macos-store') and env.get('OCF_APPLE_PUBLIC_STORE_VERSION')==d['native_marketing_version']=='1.0', 'Explicit public Store marketing context required')
    control = env.get('OCF_APPROVED_WORKFLOW_SHA')
    require(valid_hash(control,HEX40) and env.get('GITHUB_SHA')==control and re.fullmatch(r'[1-9][0-9]*',env.get('GITHUB_RUN_ID','')), 'Missing exact reviewed control identity')
    return control


def check_control(control,d,raw):
    require(git('rev-parse','HEAD').decode().strip()==control and git('rev-parse',d['tag']+'^{}').decode().strip()==d['source'], 'Exact protected source or immutable tag changed')
    require(not git('status','--porcelain','--untracked-files=no'), 'Tracked protected control checkout modified')
    require(git('show',f'{control}:{POLICY}')==raw, 'Policy is not the exact tracked protected control')
    subprocess.run(['git','--no-replace-objects','-C',str(ROOT),'merge-base','--is-ancestor',d['source'],control],check=True)
    require(set(git('diff','--name-only',d['source'],control).decode().splitlines()) == {POLICY}, 'Protected review must be policy-only over the exact product source')
    # Review control may add the policy, not replace the admitted staging,
    # source content, native/Dart checks, or existing Apple signature verifier.
    for path in ('packaging/apple/guided-delivery-admission.py','packaging/prepare-apple-guided-visual.py','packaging/check-guided-release-content.py',
                 'packaging/apple/verify-guided-native-host-receipt.py','packaging/apple/verify-runtime-native-exports.py',
                 'native/apple/GuidedVisualHost.swift','lib/guided_native_viewport.dart','packaging/apple/prepare-production.py'):
        require(git('rev-parse',f"{d['source']}:{path}")==git('rev-parse',f'{control}:{path}'), 'Reviewed product helper changed: '+path)


def validate_evidence(d, route, folder):
    platform, kind, _ = ROUTES[route]
    channel = f'apple-{platform}-{kind}'
    require(folder.is_dir() and not folder.is_symlink() and {p.name for p in folder.iterdir()}==FILES, 'Exact independent evidence directory required')
    parsed = {}
    for name, expected in d['evidence'].items():
        raw = assets.regular(folder,name,128*1024)
        require(digest(raw)==expected, 'Independent evidence bytes changed: '+name)
        parsed[name] = json.loads(raw,object_pairs_hook=host.unique)
    actual = parsed['host.json']
    require(actual == host.verify(actual['unmarked'],actual['marked'],platform,d['source']), 'Actual host witness failed exact schema or physical/proof distinction')
    # Exact platform/locale package bytes, not just an arbitrary tree claim.
    row = parsed['content.json']
    expected = {'source':d['source'],'channel':channel,'version':f"0.1.0-alpha.{d['build']}",'build':d['build'],
                'locale_receipt_sha256':d['locale_receipt_sha256'],'frozen_history_sha256':d['frozen_history_sha256'],
                'runtime_files':13,'art_files':6,'common_content_files':18,'localized_note_files':4,
                'localized_files':len(locale.load_pins()['localized']),'unchanged_english_files':len(locale.load_pins()['english']),
                'exact_content_bytes_verified':True,
                'native_identity_or_signer_verified':False,'native_feature_mark_verified':False,'native_engine_exports_verified':False,
                'installed_runtime_verified':False,'physical_qualification_verified':False,'release_admission_verified':False,'publication_authorized':False}
    require(all(row.get(k)==v and type(row[k]) is type(v) for k,v in expected.items()), 'Independent exact content check mismatch')
    if row.get('content_scope')=='actual-native-archive-asset-bytes':
        require(row.get('package_sha256')==d['candidate_archive_sha256'], 'Exact reviewed archive differs')
    else:
        require(row.get('content_scope')=='extracted-content-tree-only' and row.get('archive_to_tree_binding_verified') is False and platform=='macos', 'Missing independent archive/content binding')
    expected_arch = ['arm64'] if platform=='ios' else ['arm64','x86_64']
    devices = ['iphone','ipad'] if platform=='ios' else ['mac-arm64','mac-x86_64']
    raw_pins = set()
    for category, checks in CHECKS.items():
        v = parsed[category+'.json']
        fields={'schema','kind','source','route','build','candidate_archive_sha256','raw_evidence_sha256','checks','platform','architectures','device_classes','host_run','host_job','xcode','xcode_build','sdk','flutter','locales'}
        if 'native_marketing_version' in d:
            fields.add('native_marketing_version')
        require(type(v) is dict and set(v)==fields, 'Invalid independent receipt shape: '+category)
        require(type(v['schema']) is int and v['schema']==1 and v['kind']==category and v['source']==d['source'] and v['route']==route and type(v['build']) is int and v['build']==d['build'] and v['candidate_archive_sha256']==d['candidate_archive_sha256'] and valid_hash(v['raw_evidence_sha256']) and v['raw_evidence_sha256'] not in raw_pins, 'Independent receipt identity mismatch: '+category)
        require(v['platform']==platform and v['architectures']==expected_arch and v['device_classes']==devices and v['host_run']==d['host_run'] and v['host_job']==d['host_job'] and (v['xcode'],v['xcode_build'],v['sdk'],v['flutter'])==('26.5','17F42','26.5','ae9b586f34a8443573f82ef57c3bf914a908cbf7') and v['locales']==['en-US','es','pt-BR','fr','zh-Hans'], 'Independent platform/SDK/physical/locale scope mismatch: '+category)
        if 'native_marketing_version' in d:
            require(v['native_marketing_version']==d['native_marketing_version'],'Independent exact native Store marketing version differs: '+category)
        require(type(v['checks']) is dict and set(v['checks'])==checks and all(x is True for x in v['checks'].values()), 'Incomplete independent evidence: '+category)
        raw_pins.add(v['raw_evidence_sha256'])
    return channel


def binding(d, route):
    # No arbitrary caller-provided digest. Both compiled marks bind all the
    # exact reviewed per-route receipts from the protected control policy.
    _, kind, _ = ROUTES[route]
    return {'bundle':PREVIEW if kind=='preview' else PRODUCTION,'version':d.get('native_marketing_version','0.1.0'),'build':str(d['build']),
            'purpose':'delivery','digest':digest(canonical({'route':route,'reviewed':d}))}


def marker(bind):
    return assets.DELIVERY_MARK.removesuffix('nil') + f'(bundle: "{bind["bundle"]}", version: "{bind["version"]}", build: "{bind["build"]}", purpose: "{bind["purpose"]}", digest: "{bind["digest"]}")'


def prepare_stage(root,d,route,channel,*,read_source):
    require(root.is_dir() and not root.is_symlink() and not (root/'.git').exists(), 'Use only the existing exact disposable source stage')
    # Locale and notes were staged by the separate ordinary release route.
    expected_locale=locale.receipt(locale.load_pins(),channel,d['source'],f"0.1.0-alpha.{d['build']}",d['build'])
    require(digest(locale.encode(expected_locale))==d['locale_receipt_sha256'] and assets.regular(root,locale.RECEIPT)==locale.encode(expected_locale), 'Wrong staged exact locale receipt')
    locale.verified_bytes(root,expected_locale['english']); locale.verified_bytes(root,expected_locale['localized'])
    frozen=assets.regular(root,'CHANGELOG.md')
    require(digest(frozen)==d['frozen_history_sha256'], 'Wrong frozen published notes')
    for path,data in notes.expected_packs(root,frozen,f"0.1.0-alpha.{d['build']}",d['frozen_history_sha256']).items():
        require(assets.regular(root,path)==data,'Wrong staged localized note: '+path)
    # Check exact host/bridge/Dart and all runtime/notices before mutating.
    paths=[assets.HOST,'native/apple/GuidedVisualContract.swift','native/apple/GuidedVisualDocuments.swift','lib/guided_native_viewport.dart']
    for name in assets.RUNTIMES:
        paths.append(f'android/app/src/stillwater/assets/{name}/index.html')
        paths.extend(f'docs/third-party/{name}/{n}' for n in ('runtime-receipt.json','INTEGRATION.md'))
        if name!='stillwater': paths.extend(f'docs/third-party/{name}/{n}' for n in ('OFL-Cormorant.txt','OFL-DM-Sans.txt'))
    require(all(assets.regular(root,p)==read_source(p) for p in paths), 'Guided source archive differs from exact reviewed product')
    bind=binding(d,route)
    assets.prepare(root,host_proof=False)
    path=root/assets.HOST; source=path.read_text(); require(source.count(assets.DELIVERY_MARK)==1,'Missing delivery mark anchor')
    path.write_text(source.replace(assets.DELIVERY_MARK,marker(bind)))
    assets.verify(root,root,True,delivery_marker=marker(bind))
    return {'schema':1,'route':route,'source':d['source'],'build':d['build'],'binding':bind,
            'dart_defines':['--dart-define=OCF_MAIN_GUIDED_VISUALS=true',f'--dart-define=OCF_APPLE_GUIDED_DELIVERY={bind["digest"]}',
                            '--dart-define=OCF_APPLE_GUIDED_DELIVERY_PURPOSE=delivery'],
            'runtime_files':13,'host_proof':False,'publication_authorized':False}


def verify_content_stage(root,flutter,d,route,channel,package=None):
    bind=binding(d,route)
    assets.verify(root,flutter,True,delivery_marker=marker(bind))
    frozen=assets.regular(root,'CHANGELOG.md')
    result=content.check(root,d['source'],channel,f"0.1.0-alpha.{d['build']}",d['build'],frozen,d['frozen_history_sha256'],flutter=flutter)
    if package is not None:
        archive=content.check(root,d['source'],channel,f"0.1.0-alpha.{d['build']}",d['build'],frozen,d['frozen_history_sha256'],package=package)
        result['actual_package_sha256']=archive['package_sha256']
    return {**result,'route':route,'delivery_binding':bind['digest'],'staged_native_binding_verified':True,
            'compiled_native_binding_verified':False,'signed_archive_binding_verified':False,'publication_authorized':False}


def main():
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('action',choices=('stage','verify-content'))
    parser.add_argument('route',choices=ROUTES)
    parser.add_argument('archive',type=Path)
    parser.add_argument('evidence',type=Path)
    parser.add_argument('--flutter-assets',type=Path)
    parser.add_argument('--package',type=Path,help='Actual IPA or ZIP; PKG/DMG use independent native extraction')
    a=parser.parse_args()
    raw=assets.regular(ROOT,POLICY,128*1024)
    d=read_policy(raw,a.route)  # Default held before any archive/receipt access.
    control=check_context(d,a.route,os.environ); check_control(control,d,raw)
    channel=validate_evidence(d,a.route,a.evidence)
    if a.action=='stage':
        require(a.flutter_assets is None and a.package is None,'Unexpected final tree/package for staging')
        result=prepare_stage(a.archive,d,a.route,channel,read_source=lambda p:git('show',f"{d['source']}:{p}"))
    else:
        require(a.flutter_assets is not None and a.flutter_assets.name=='flutter_assets','Actual independently extracted app tree required')
        result=verify_content_stage(a.archive,a.flutter_assets,d,a.route,channel,a.package)
    print(json.dumps(result,sort_keys=True))

if __name__=='__main__':
    try: main()
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError) as exc:
        sys.exit('Apple guided delivery refused: '+str(exc))
