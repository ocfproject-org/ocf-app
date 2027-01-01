#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Review primitives for ordinary desktop guided package admission.

Not an active release route. Protected workflow must authenticate an exact
current-run artifact via GitHub, validate its ZIP digest and use these checks
before the existing publisher can stage it. A document or env flag alone
never authorizes a release; the special signed admission remains unchanged.
"""
import re
import runpy
from pathlib import Path

ROOT=Path(__file__).resolve().parent
M=runpy.run_path(str(ROOT/'guided-desktop-production.py'))
P=runpy.run_path(str(ROOT/'test/linux-guided-ordinary-ui.py'))
require=M['require']


def origin(row, *, source, run, attempt, platform, digest):
    """Validate authenticated Actions API metadata, not caller assertions."""
    require(M['REV'].fullmatch(source) and platform in ('linux','windows') and
            re.fullmatch(r'[1-9][0-9]*',str(run)) and re.fullmatch(r'[1-9][0-9]*',str(attempt)) and
            M['HEX64'].fullmatch(digest),'invalid ordinary proof target')
    arch='linux-amd64' if platform=='linux' else 'windows-x64'
    require(row['expired'] is False and row['digest']=='sha256:'+digest and
            str(row['workflow_run']['id'])==str(run) and
            row['name']==f'ocf-{arch}-{source}-{run}-{attempt}',
            'proof artifact does not belong to this exact protected build')


def exact_package_review(package, build_raw, review_raw, runtime, *, source, version, platform):
    """Bind the current actual installed runtime to exact prospective package bytes.

    `runtime` is emitted by the actual hosted installed runtime driver and
    authenticated through the independent current-run artifact. A historical
    proof may qualify the native source, never replace this current package.
    """
    import json
    build=json.loads(build_raw,object_pairs_hook=M['unique'])
    review=json.loads(review_raw,object_pairs_hook=M['unique'])
    role='deb' if platform=='linux' else 'zip'
    channel='github-linux-deb' if platform=='linux' else 'github-windows-preview'
    build_number=version.rsplit('.',1)[-1]
    M['validate_build_review'](review,channel,source,version,build_number)
    require(build_raw==M['canonical'](build) and review_raw==M['canonical'](review),
            'noncanonical review document')
    require(set(build)=={'schema','kind','source','platform','version','build','build_review_sha256','artifacts','packageBuilt','actualInstalledGuidedRuntimeVerified','productionAdmission','distributionAuthorized'} and
            type(build['schema']) is int and build['schema']==1 and build['kind']=='held-guided-package-build-only' and
            (build['source'],build['platform'],build['version'],build['build'])==(source,platform,version,build_number) and
            build['build_review_sha256']==M['digest'](review_raw) and build['packageBuilt'] is True and
            build['actualInstalledGuidedRuntimeVerified'] is False and build['productionAdmission'] is False and
            build['distributionAuthorized'] is False,'exact candidate build review differs')
    roles={'deb'} if platform=='linux' else {'zip','setup'}
    require(set(build['artifacts'])==roles,'unexpected package roles')
    for record in build['artifacts'].values():
        require(set(record)=={'sha256','bytes'} and M['HEX64'].fullmatch(record['sha256']) and
                type(record['bytes']) is int and 0<record['bytes']<=256<<20,'invalid package bytes receipt')
    require(build['artifacts'][role]=={'sha256':M['hash_file'](package),'bytes':package.stat().st_size},
            'current package bytes differ from actual build')
    require(type(runtime['schema']) is int and runtime['schema']==1 and runtime['source']==source and
            runtime['kind']==f'held-{platform}-installed-guided-representative' and runtime['passed'] is True and
            runtime['actualInstalledBytesVerified'] is True and runtime['phase']=='complete' and
            runtime['productionAdmission'] is False and runtime['distributionAuthorized'] is False and
            runtime['coldAppearanceSaved'] is True and runtime['coldPathsOptionObserved'] is True,
            'actual current installed guided runtime failed or incomplete')
    rows=runtime['scenes']; require(isinstance(rows,list) and len(rows)==2,'missing representative scenes')
    actions=({'save-appearance','hide-show'},
             {'change-duration','play-pause','seek-reset','camera-reset'} if platform=='linux' else
             {'change-duration','play-pause','restart','camera-reset'})
    for i,row in enumerate(rows):
        require(set(row)=={'actions','pixels','scene'} and row['scene']==('stillwater','paths')[i] and
                len(row['actions'])==len(actions[i]) and set(row['actions'])==actions[i] and
                P['valid_pixels'](row['pixels'],i==1),'incomplete guided runtime scene')
    if platform=='linux':
        require(runtime['package_sha256']==build['artifacts']['deb']['sha256'] and
                runtime['appearanceSaved'] is True and runtime['pathsOptionsSaved'] is True and
                runtime['failureControlDiagnostic'] is None and runtime['pendingFullscreenPixels'] is None and
                runtime['fullscreenStage']=='fullscreen-exited' and runtime['visibilityLifecycleStage']=='show-observed' and
                runtime['viewportGeometryMethod']=='owned-fullscreen-client','Linux package or lifecycle evidence differs')
        witnesses=runtime['fullscreenWitnesses']; require(isinstance(witnesses,list) and len(witnesses)==4,'missing fullscreen witnesses')
        for row,phase in zip(witnesses,('stillwater','paths','cold-appearance','cold-paths')):
            require(set(row)=={'phase','clientWidth','clientHeight','chromeHidden','restoredControls'} and row['phase']==phase and
                    row['chromeHidden'] is True and row['restoredControls'] is True and
                    type(row['clientWidth']) is int and 160<=row['clientWidth']<=1440 and
                    type(row['clientHeight']) is int and 90<=row['clientHeight']<=1700,'invalid fullscreen witness')
        silent=runtime['silentVisualMonitor'];require(set(silent)=={'samples','peak'} and
                type(silent['samples']) is int and 4800<=silent['samples']<=384000 and
                type(silent['peak']) is int and 0<=silent['peak']<=8,'visual-only route was not silent')
    else:
        require(runtime['artifacts']==build['artifacts'],'Windows Setup/ZIP runtime identity differs')
        silent=runtime['silentVisualMonitor'];require(set(silent)=={'samples','peak','actualRenderEndpoints'} and silent['actualRenderEndpoints'] is True and type(silent['samples']) is int and silent['samples']>=50 and type(silent['peak']) in (float,int) and 0<=silent['peak']<=.001,'Windows actual render endpoint silence absent')
    return {'source':source,'platform':platform,'version':version,'package_sha256':build['artifacts'][role]['sha256'],
            'build_review_sha256':build['build_review_sha256'], 'actual_installed_runtime_verified':True,
            'distribution_authorized':False}

CAPABILITY='qualified-current-package-v1'

def enabled(root):
    import json
    record=json.loads((root/'packaging/ordinary-release-capabilities.json').read_bytes(),object_pairs_hook=M['unique'])
    require(record['schema']==1,'unexpected ordinary capability schema')
    value=record.get('desktop_guided')
    require(value in (None,CAPABILITY),'unreviewed ordinary guided capability')
    return value==CAPABILITY


def protected_build_scope(root,source,platform,env):
    """Only the explicit reviewed capability on the real main-push build job.

    This selects candidate preparation, never publication. The verifier still
    authenticates the resulting artifact and exact current runtime separately.
    """
    required={'OCF_ORDINARY_GUIDED_REVIEW':'1','GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted',
              'GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'push','GITHUB_REF':'refs/heads/main',
              'GITHUB_SHA':source,'REVIEWED_SOURCE':source,'GITHUB_JOB':platform,
              'GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/app-release-candidates.yml@refs/heads/main'}
    return bool(platform in ('linux','windows') and M['REV'].fullmatch(source) and enabled(root) and
                all(env.get(k)==v for k,v in required.items()) and re.fullmatch(r'[1-9][0-9]*',env.get('GITHUB_RUN_ATTEMPT','')) and not any(env.get(k) for k in
                ('OCF_DESKTOP_GUIDED_HOST_PROOF','OCF_DESKTOP_GUIDED_ADMISSION_RECORD','OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE','OCF_DESKTOP_GUIDED_PRODUCTION')))

def review_only_scope(root,source,platform,env):
    """Exact separate draft marker: synthetic candidate and receipts only."""
    import json
    required={'OCF_ORDINARY_GUIDED_REHEARSAL':'1','GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted',
              'GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'pull_request',
              'GITHUB_REF':'refs/pull/634/merge','GITHUB_HEAD_REF':'supervisor/guided-desktop-ordinary-admission-20270101',
              'REVIEWED_SOURCE':source,'GITHUB_JOB':platform+'-package','GITHUB_RUN_ATTEMPT':'1',
              'GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/guided-desktop-native-proof.yml@refs/pull/634/merge'}
    if (platform!='linux' or not M['REV'].fullmatch(source) or enabled(root) or
            not all(env.get(k)==v for k,v in required.items()) or any(env.get(k) for k in
            ('OCF_ORDINARY_GUIDED_REVIEW','OCF_DESKTOP_GUIDED_HOST_PROOF','OCF_DESKTOP_GUIDED_ADMISSION_RECORD','OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE','OCF_DESKTOP_GUIDED_PRODUCTION'))):
        return False
    try:
        path=Path(env['GITHUB_EVENT_PATH'])
        if not path.is_file() or path.is_symlink() or path.stat().st_size>2<<20:return False
        route=runpy.run_path(str(ROOT/'route-guided-desktop-successor.py'))
        selected=route['select'](json.loads(path.read_bytes()),env.get('GITHUB_RUN_ATTEMPT'))
        return selected=={'platform':platform+'-package','source':source,'webview2_sha256':M['WEBVIEW2_SHA256'] if platform=='windows' else '', 'review_scope':'ordinary-candidate-634'}
    except (OSError,ValueError,TypeError,KeyError):return False


def candidate_scope(root,source,platform,env):
    return protected_build_scope(root,source,platform,env) or review_only_scope(root,source,platform,env)

if __name__=='__main__':
    import argparse,os
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('action',choices=['enabled','scope']);p.add_argument('--source');p.add_argument('--platform',choices=['linux','windows']);a=p.parse_args()
    if a.action=='enabled':print('1' if enabled(ROOT.parent) else '0')
    elif not candidate_scope(ROOT.parent,a.source,a.platform,os.environ):p.error('ordinary guided build scope is not authorized by current reviewed source')


def validate_source_inputs(root,review,dependency_raw):
    """Re-derive independent, scoped historical pins on exact current checkout."""
    import json
    R=runpy.run_path(str(ROOT/'prepare-held-guided-desktop-review.py'))
    platform=review['platform'];source=review['source'];evidence=review['evidence']
    expected=R['reviewed_inputs'](root,platform,source)
    require(all(evidence[k]==v for k,v in expected.items()) and
            evidence['native_source_proof']==R['proof'](root,platform) and
            evidence['native_dependencies']==M['digest'](dependency_raw),'reviewed native/source provenance differs')
    base=M['base_files'](root)
    if platform=='windows':
        R['proof'](root,'sdk')
        doc=json.loads(dependency_raw.decode('utf-8-sig'),object_pairs_hook=M['unique'])
        require(doc['source']==source and doc['passed'] is True and doc['archive_hashes_verified'] is True and
                doc['nuget_authenticode_microsoft_valid'] is True and doc['nuget_fixed_signer_config_verified'] is True and
                doc['archive_sha256_expected']==M['WEBVIEW2_SHA256'] and doc['version']==M['WEBVIEW2_VERSION'] and
                doc['distribution_authorized'] is False and review['sdk']['signature_receipt_sha256']==M['digest'](dependency_raw),
                'fresh verified official SDK receipt absent')
        for k in ('notices/webview2/LICENSE.webview2.txt','notices/webview2/source-receipt.json'):
            base[k]=review['runtime_files'][k]
    else:
        require(0<len(dependency_raw)<2048 and len(dependency_raw.splitlines())==3 and
                all(any(re.fullmatch(re.escape(name)+rb'(?::[a-z0-9-]+)?=[^\r\n]+',line) is not None for line in dependency_raw.splitlines()) for name in
                    (b'libwebkit2gtk-4.1-dev',b'libgtk-3-dev',b'libjavascriptcoregtk-4.1-dev')),'Linux dependency receipt differs')
    require(base==review['runtime_files'],'current runtime assets differ from scoped source review')


def verify_guided_members(rows, read, prefix, review):
    """Inspect archive members directly, no untrusted extraction or execution."""
    wanted=dict(review['runtime_files']);wanted['admission-summary.json']=M['digest'](M['candidate_summary'](review))
    actual={};seen=set()
    for name,item,directory,regular,size in rows:
        if name.rstrip('/')==prefix.rstrip('/'):
            require(directory,'guided root is not a directory');continue
        if not name.startswith(prefix):
            require('/data/ocf_guided/' not in '/'+name.rstrip('/')+'/','guided member outside exact package prefix');continue
        rel=name[len(prefix):].rstrip('/')
        if not rel:
            require(directory,'guided path is not a directory');continue
        M['safe_relative'](rel)
        require(rel not in seen,'duplicate guided archive member');seen.add(rel)
        if directory:
            require(any(k.startswith(rel+'/') for k in wanted),'unexpected guided directory');continue
        require(regular and rel in wanted and 0<size<=12<<20,'unsafe or unexpected guided file')
        data=read(item,size+1);require(len(data)==size,'truncated guided archive member');actual[rel]=M['digest'](data)
    require(actual==wanted,'exact packaged guided runtime assets/summary differ')

LINUX_BASELINE_VERSION='0.1.0-alpha.380'
LINUX_BASELINE_SHA256='103f95616daaad811ef07c144f732f9060a877553e3ed3465baca2aa04fda011'

def validate_linux_rollback(row,source,version,package_sha):
    require(row=={'schema':1,'source':source,'version':version,'package_sha256':package_sha,
                  'baseline_version':LINUX_BASELINE_VERSION,'baseline_sha256':LINUX_BASELINE_SHA256,
                  'actual_downgrade_verified':True,'actual_upgrade_verified':True,'synthetic_profile_unchanged':True},
            'actual same-package downgrade/upgrade receipt absent')
