# SPDX-License-Identifier: Apache-2.0
"""Credential-free proof of an exact modern, independently published partial release.

This is deliberately not a general allowance for failing workflows. A known
ordinary triple-ABI producer must finish its first attempt, every relevant job
must succeed, and only the enumerated independent platform jobs may fail.
Public tag and frozen notes remain independently verified. No provider access.
"""
import re
import hashlib
import json
import subprocess

from public_release_history import verified_entry

REPO_ID = 1481042039
WORKFLOW_ID = 449191347
WORKFLOW = '.github/workflows/app-release-candidates.yml'
SHA = re.compile(r'[a-f0-9]{40}\Z')
TAG = re.compile(r'v0\.1\.0-alpha\.[1-9][0-9]{0,8}\Z')
READINESS = 'Wait for exact protected-main Play readiness'
REHEARSAL = 'Freeze a no-publish changelog fixture'
LINUX = 'Linux amd64 Debian package'
WINDOWS = 'Windows x64 portable ZIP'
SDK = 'Windows Sources SDK (reviewed Visual Studio 2022 toolchain)'
SETUP = 'Windows per-user Setup from verified same-run ZIP'
APPEND = 'Append only verified Windows Setup to the existing public release'
PUBLICATION = frozenset({'plan', 'tag', 'Freeze the release notes before building',
    'Verify hosted desktop packages for promotion', 'Publish only verified desktop installers from main',
    'Confirm complete immutable published history'})
INDEPENDENT_RECEIPT='OCF-ANDROID-INDEPENDENT-RELEASE.json'
ANDROID = frozenset(f'Android unsigned {kind} signing input'
                    for kind in ('aab', 'preview-arm64', 'preview-armv7', 'preview-x64'))


def require(ok, message):
    if not ok:
        raise ValueError(message)


def exact_failure(row, run_id, source):
    return (isinstance(row, dict) and type(run_id) is int and run_id > 0
            and isinstance(source, str) and SHA.fullmatch(source)
            and row.get('id') == run_id and row.get('workflow_id') == WORKFLOW_ID
            and row.get('path') == WORKFLOW and row.get('head_sha') == source
            and row.get('repository', {}).get('id') == REPO_ID
            and row.get('head_repository', {}).get('id') == REPO_ID
            and row.get('event') == 'push' and row.get('head_branch') == 'main'
            and row.get('status') == 'completed' and row.get('conclusion') == 'failure'
            and row.get('run_attempt') == 1)


def complete_rows(pages, key):
    require(isinstance(pages, list) and pages and all(isinstance(p, dict)
            and isinstance(p.get(key), list) and type(p.get('total_count')) is int for p in pages),
            'Incomplete partial release inventory')
    rows = [r for p in pages for r in p[key]]
    require(all(p['total_count'] == len(rows) for p in pages), 'Incomplete partial release inventory count')
    return rows


def verify_jobs(rows, run_id, source, *, sdk_job, lane):
    require(lane in ('play', 'changelog', 'android-independent') and type(sdk_job) is bool, 'Unknown partial release lane')
    require(isinstance(rows,list) and rows and all(isinstance(j,dict)
            and isinstance(j.get('name'),str) and type(j.get('id')) is int and j['id'] > 0
            and j.get('status') == 'completed' and j.get('run_id') == run_id
            and j.get('run_attempt') == 1 and j.get('head_sha') == source for j in rows),
            'Partial release job provenance or completion differs')
    jobs = {j['name']: j for j in rows}
    expected = PUBLICATION | ANDROID | {READINESS, REHEARSAL, LINUX, WINDOWS, SETUP, APPEND}
    if sdk_job:
        expected |= {SDK}
    require(len(jobs) == len(rows) == len({j['id'] for j in rows}) and set(jobs) == expected,
            'Unknown, absent or duplicate partial release job')
    conclusions = {name: j.get('conclusion') for name,j in jobs.items()}
    for name,j in jobs.items():
        result = conclusions[name]
        require(result in ('success','failure','skipped') and isinstance(j.get('steps'),list),
                'Cancelled, incomplete or unexpected partial release job: '+name)
        if result == 'skipped':
            require(j.get('runner_name') is None and j['steps'] == [], 'Partial job unexpectedly ran: '+name)
        else:
            require(isinstance(j.get('runner_name'),str) and bool(j['runner_name']) and bool(j['steps'])
                    and all(isinstance(s,dict) and s.get('status') == 'completed' for s in j['steps']),
                    'Missing actual terminal partial release job: '+name)
    if lane == 'android-independent':
        needed={'plan','tag','Freeze the release notes before building',READINESS}|ANDROID
        held={'Verify hosted desktop packages for promotion','Publish only verified desktop installers from main','Confirm complete immutable published history',REHEARSAL,SETUP,APPEND}
        require(sdk_job and all(conclusions[n]=='success' for n in needed) and all(conclusions[n]=='skipped' for n in held), 'Independent Android origin requires complete Android inputs and no desktop publication')
        require(conclusions[LINUX]=='failure' and conclusions[WINDOWS] in ('success','failure') and (conclusions[SDK]=='success' or conclusions[WINDOWS]=='failure'), 'Independent release lacks exact failed/held desktop outcome')
        return jobs
    required = PUBLICATION
    if lane == 'play':
        # Deliberately retain all reviewed Android input requirements; this is
        # a cross-platform independence fix, not an incomplete Android admit.
        required |= ANDROID | {READINESS}
    else:
        # A read-only changelog reconciliation has no provider dependency.
        # The global terminal/job-shape checks still reject cancellation and
        # partial skips; a skipped Play readiness job may mean Play was disabled.
        require(conclusions[READINESS] in ('success','failure','skipped'), 'Unexpected Play readiness result')
    require(all(conclusions[n] == 'success' for n in required), 'Required partial release job failed')
    require(conclusions[REHEARSAL] == 'skipped', 'Unexpected rehearsal on ordinary release')
    require(conclusions[LINUX] in ('success','failure') and conclusions[WINDOWS] in ('success','failure')
            and 'success' in (conclusions[LINUX],conclusions[WINDOWS]), 'No independently successful desktop package')
    if sdk_job:
        require(conclusions[SDK] in ('success','failure') and
                (conclusions[SDK] == 'success' or conclusions[WINDOWS] == 'failure'),
                'Windows package and SDK results disagree')
    if conclusions[WINDOWS] == 'failure':
        require(conclusions[SETUP] == conclusions[APPEND] == 'skipped', 'Failed Windows package unexpectedly promoted')
    else:
        require(conclusions[SETUP] in ('success','failure'), 'Successful Windows package missing Setup result')
        require(conclusions[APPEND] in ('success','failure') if conclusions[SETUP] == 'success'
                else conclusions[APPEND] == 'skipped', 'Windows Setup and promotion results disagree')
    if lane == 'changelog':
        require(all(conclusions[n] in ('success','failure') for n in ANDROID), 'Missing Android terminal result')
    independent = {LINUX, WINDOWS, SETUP, APPEND} | ({SDK} if sdk_job else set())
    if lane == 'changelog':
        independent |= ANDROID | {READINESS}
    failed = {name for name,result in conclusions.items() if result == 'failure'}
    require(bool(failed) and failed <= independent, 'Not an independently published partial release')
    return jobs


def read_independent_receipt(asset_id):
    # Approved GitHub release asset only, not arbitrary URL or provider data.
    return subprocess.check_output(['gh','api','--method','GET','-H','Accept: application/octet-stream',f'repos/ocfproject-org/ocf-app/releases/assets/{asset_id}'],stderr=subprocess.DEVNULL)


def verify_independent_assets(release, tag, source, run_id, jobs, *, read_asset=read_independent_receipt):
    rows=release.get('assets');require(isinstance(rows,list) and len(rows)<=100, 'Invalid independent release inventory')
    assets={row['name']:row for row in rows};require(len(assets)==len(rows),'Duplicate independent release asset')
    a=assets.get(INDEPENDENT_RECEIPT);require(isinstance(a,dict) and type(a.get('id')) is int and a['id']>0 and a.get('state')=='uploaded' and type(a.get('size')) is int and 0<a['size']<=32768,'Missing bounded independent release receipt')
    raw=read_asset(a['id']);require(isinstance(raw,bytes) and len(raw)==a['size'] and a.get('digest')=='sha256:'+hashlib.sha256(raw).hexdigest(),'Independent receipt bytes differ from published asset')
    proof=json.loads(raw);require(set(proof)=={'schema','kind','tag','source','run_id','run_attempt','release_id','body_sha256','runtime_proof_sha256','assets','origin_jobs','origin_artifacts'},'Invalid independent receipt schema')
    require((proof['schema'],proof['kind'],proof['tag'],proof['source'],proof['run_id'],proof['run_attempt'],proof['release_id'],proof['body_sha256'])==(1,'verified-independent-android-publication',tag,source,run_id,1,release['id'],hashlib.sha256(release['body'].encode()).hexdigest()),'Independent receipt exact identity differs')
    require(isinstance(proof['runtime_proof_sha256'],str) and re.fullmatch('[a-f0-9]{64}',proof['runtime_proof_sha256']),'Absent local runtime proof binding')
    version=tag[1:];apks={f'ocf-preview_{version}_android_{arch}.apk' for arch in ('arm64','x64','armv7')}
    names=apks|{name+'.sha256' for name in apks}|{'SHA256SUMS.txt','OCF-ANDROID-PREVIEW-UPDATE.json','OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json','OCF-ANDROID-UPDATE.json'}
    require(isinstance(proof['assets'],dict) and set(proof['assets'])==names,'Independent receipt lacks complete signed ABI asset and update inventory')
    for name,digest in proof['assets'].items():
        row=assets.get(name);require(isinstance(digest,str) and re.fullmatch('sha256:[a-f0-9]{64}',digest) and isinstance(row,dict) and row.get('digest')==digest and row.get('state')=='uploaded' and type(row.get('size')) is int and row['size']>0,'Independent published asset missing or changed: '+name)
    require(proof['assets']['OCF-ANDROID-PREVIEW-UPDATE.json']==proof['assets']['OCF-ANDROID-UPDATE.json'],'Independent updater aliases differ')
    required_names={'plan','tag','Freeze the release notes before building'}|{f'Android unsigned preview-{arch} signing input' for arch in ('arm64','x64','armv7')}
    require(proof['origin_jobs']=={name:jobs[name]['id'] for name in required_names},'Independent receipt original job IDs differ')
    require(isinstance(proof['origin_artifacts'],dict) and set(proof['origin_artifacts'])=={'arm64','x64','armv7'},'Missing original ABI evidence')
    for arch,row in proof['origin_artifacts'].items():
        require(isinstance(row,dict) and set(row)=={'id','name','size_in_bytes','digest'} and type(row['id']) is int and row['id']>0 and type(row['size_in_bytes']) is int and 0<row['size_in_bytes']<=512*1024**2 and row['name']==f'ocf-github-preview-{arch}-unsigned-{source}-{run_id}-1' and re.fullmatch('sha256:[a-f0-9]{64}',row['digest']),'Independent original ABI digest or provenance missing')
    require(len({row['id'] for row in proof['origin_artifacts'].values()})==3,'Duplicate original ABI IDs')
    return proof


def verify_partial(run_id, source, control, row, *, read, git, lane, event=None, read_asset=read_independent_receipt):
    require(exact_failure(row, run_id, source), 'Not the exact first terminal partial main push')
    if event is not None:
        require(isinstance(event,dict) and event.get('action') == 'completed'
                and event.get('repository',{}).get('id') == REPO_ID
                and exact_failure(event.get('workflow_run'), run_id, source),
                'Partial release event does not bind the exact original main run')
    require(isinstance(control,str) and SHA.fullmatch(control) and
            source in git('rev-list','--first-parent',control).splitlines(), 'Partial source is not protected main ancestry')
    # Determine the reviewed job inventory by reading the exact source's
    # workflow, not a guessed latest runner or the caller's checkout.
    workflow = git('show',source+':'+WORKFLOW)
    sdk_job = '\n  windows-sources-sdk:\n' in workflow
    require(not sdk_job or ('    name: '+SDK+'\n') in workflow, 'Unknown Windows SDK producer shape')
    jobs = complete_rows(read(f'actions/runs/{run_id}/attempts/1/jobs?per_page=100',pages=True),'jobs')
    tags = [tag for tag in git('tag','--points-at',source).splitlines() if TAG.fullmatch(tag)]
    require(len(tags) == 1, 'No unique partial release tag')
    tag = tags[0]
    remote = read('git/ref/tags/'+tag)
    require(remote.get('ref') == 'refs/tags/'+tag and remote.get('object',{}).get('type') == 'commit'
            and remote['object'].get('sha') == source, 'Partial published lightweight tag differs')
    release = read('releases/tags/'+tag)
    verified_entry(release,source)
    require(type(release.get('id')) is int and release['id'] > 0, 'Missing actual partial published release ID')
    independent=any(a.get('name')==INDEPENDENT_RECEIPT for a in release.get('assets',[]))
    if independent:
        require('audio-runtime-pending' in workflow and INDEPENDENT_RECEIPT in git('show',source+':packaging/publish-local-preview-draft.py'), 'Independent publication route not present in exact reviewed source')
        indexed=verify_jobs(jobs,run_id,source,sdk_job=sdk_job,lane='android-independent')
        verify_independent_assets(release,tag,source,run_id,indexed,read_asset=read_asset)
    else:
        indexed=verify_jobs(jobs,run_id,source,sdk_job=sdk_job,lane=lane)
    return tag,release,indexed


def main():
    """Read-only guard for the changelog workflow's independent failure path."""
    import json
    import os
    from pathlib import Path

    repo = 'ocfproject-org/ocf-app'
    env = os.environ
    require(all(env.get(k) == v for k,v in {
        'GITHUB_ACTIONS':'true', 'GITHUB_REPOSITORY':repo, 'GITHUB_REPOSITORY_ID':str(REPO_ID),
        'GITHUB_REF':'refs/heads/main', 'GITHUB_REF_PROTECTED':'true', 'GITHUB_RUN_ATTEMPT':'1',
        'GITHUB_EVENT_NAME':'workflow_run',
        'GITHUB_WORKFLOW_REF':repo+'/.github/workflows/repository-changelog-sync.yml@refs/heads/main'
    }.items()), 'Wrong protected partial changelog workflow context')
    def git(*args):
        return subprocess.check_output(['git','--no-replace-objects',*args],text=True,stderr=subprocess.DEVNULL).strip()
    def read(path, *, pages=False):
        argv = ['gh','api','-H','Cache-Control: no-cache, no-store','-H','Pragma: no-cache']
        if pages:
            argv += ['--paginate','--slurp']
        return json.loads(subprocess.check_output([*argv,f'repos/{repo}/{path}'],stderr=subprocess.DEVNULL))
    event = json.loads(Path(env['GITHUB_EVENT_PATH']).read_bytes())
    run = event['workflow_run']['id']
    source = event['workflow_run']['head_sha']
    require(type(run) is int and run > 0, 'Invalid original partial run ID')
    control = git('rev-parse','HEAD')
    require(git('remote','get-url','origin') in ('https://github.com/'+repo,'https://github.com/'+repo+'.git')
            and read('git/ref/heads/main').get('object',{}).get('sha') == control, 'Protected changelog main moved')
    row = read(f'actions/runs/{run}')
    tag,_,_ = verify_partial(run,source,control,row,read=read,git=git,lane='changelog',event=event)
    print('Verified independently published partial release: '+tag)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError, subprocess.CalledProcessError):
        # The read-only API can fail; never continue to reconciliation without proof.
        import sys
        sys.exit('Partial release origin verification failed; no reconciliation')
