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
    return {'source':source,'platform':platform,'version':version,'package_sha256':build['artifacts'][role]['sha256'],
            'build_review_sha256':build['build_review_sha256'], 'actual_installed_runtime_verified':True,
            'distribution_authorized':False}
