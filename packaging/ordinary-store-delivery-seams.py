#!/usr/bin/env python3
"""Cross-store catch-up routing; no provider network or upload side effect.

The active Play writer/ledger and TV native/signed admission remain authorities.
This module only consumes independently verified observations and produces
precise delivery/blocked outcomes or a proposed existing-workflow dispatch.
"""
import re

SHA=re.compile(r'[0-9a-f]{40}\Z')
REPO='ocfproject-org/ocf-app'
APPLE_APP='6852250373'
PLAY_PACKAGE='org.ocfproject.ocf'
PLAY_TRACK='alpha'
PLAY_WORKFLOW='google-play-closed-alpha.yml'
TV_PROOF='apple-tvos-protected-candidate-proof.yml'
TV_STORE='apple-tvos-store-autonomous.yml'
STORE_SERIES='1.0'

def require(ok,msg):
    if not ok:raise ValueError(msg)

def candidate(c):
    require(type(c.get('build')) is int and 0<c['build']<=999999999 and
            c.get('tag')==f"v0.1.0-alpha.{c['build']}" and SHA.fullmatch(c.get('source',''))
            and type(c.get('origin_run')) is int and c['origin_run']>0 and
            type(c.get('release_id')) is int and c['release_id']>0,'Invalid exact ordinary release identity')
    return c

def outcome(c,store,state,**details):
    return dict(store=store,build=c['build'],source=c['source'],origin_run=c['origin_run'],state=state,**details)

def play_entry(entries,build,phase):
    value=entries.get((build,phase))
    if value is not None:
        require(value.get('build')==build and value.get('phase')==phase
                and value.get('track')==PLAY_TRACK and value.get('package')==PLAY_PACKAGE
                and SHA.fullmatch(value.get('source','')) and type(value.get('release_run_id')) is int
                and type(value.get('workflow_run_id')) is int,'Malformed already-attested Play ledger observation')
    return value

def classify_play(c,control,entries,baseline,*,verify_done,validate_prior,prove_not_sent,
                  active_writer,original_artifact_verified,prior_recovery_admitted=False,
                  verified_provider_max=None):
    """entries must come from actual existing ledger.refs() (attests all).

    Existing ledger high-watermark counts *all* intents, not only accepted
    completions. Provider max is optional independently-read safe deny-only
    evidence: its absence never authorizes a provider send. validate_prior and
    the existing Play provider preflight remain mandatory after routing.
    """
    c=candidate(c);n=c['build'];require(SHA.fullmatch(control) and type(baseline) is int and baseline>=0,'Invalid standing Play baseline/control')
    require(isinstance(entries,dict),'Missing existing Play ledger')
    require(verified_provider_max is None or type(verified_provider_max) is int and verified_provider_max>=0,'Invalid provider maximum')
    for key in entries:
        require(isinstance(key,tuple) and len(key)==2 and type(key[0]) is int and key[0]>0 and key[1] in ('intent','done'),'Malformed ledger key')
        play_entry(entries,*key)
        require(key[1]!='done' or (key[0],'intent') in entries,'Completion without immutable intent')
    exact=play_entry(entries,n,'intent')
    if exact:
        if exact['source']!=c['source'] or exact['release_run_id']!=c['origin_run']:
            return outcome(c,'PLAY_ALPHA','BLOCKED_BUILD_IDENTITY_COLLISION',consumed_build=n)
        done=play_entry(entries,n,'done')
        if done:
            require(verify_done(exact,done) is True,'Actual Play accepted delivery not verified')
            return outcome(c,'PLAY_ALPHA','ALREADY_DELIVERED',delivery_run=done['workflow_run_id'])
        try:never_sent=prove_not_sent(exact) is True
        except ValueError:never_sent=False
        return outcome(c,'PLAY_ALPHA','BURNED_NOT_SENT' if never_sent else 'BLOCKED_UNRESOLVED_CONSUMED',
                       consumed_build=n,delivery_run=exact['workflow_run_id'])

    higher=max((b for b,phase in entries if phase=='intent' and b>n),default=0)
    if higher:
        intent=play_entry(entries,higher,'intent');done=play_entry(entries,higher,'done')
        if done:
            require(verify_done(intent,done) is True,'Actual higher Play completion not verified')
            state='SUPERSEDED_BY_HIGHER_DELIVERED'
        else:
            try:never_sent=prove_not_sent(intent) is True
            except ValueError:never_sent=False
            state='SUPERSEDED_BY_HIGHER_BURNED' if never_sent else 'SUPERSEDED_BY_HIGHER_RESERVED_UNRESOLVED'
        return outcome(c,'PLAY_ALPHA',state,consumed_build=higher,delivery_run=intent['workflow_run_id'])
    if verified_provider_max is not None and verified_provider_max>=n:
        state='SUPERSEDED_BY_HIGHER_PROVIDER_CODE' if verified_provider_max>n else 'BLOCKED_PROVIDER_CODE_COLLISION'
        return outcome(c,'PLAY_ALPHA',state,provider_maximum=verified_provider_max)
    if baseline>=n:
        return outcome(c,'PLAY_ALPHA','SUPERSEDED_BY_VERIFIED_BASELINE',provider_baseline=baseline)
    try:
        # Actual existing ledger validate_history checks every earlier unresolved
        # intent including exact audited burned-not-sent proof and accepted run.
        validated=validate_prior(entries,n)
    except ValueError:
        return outcome(c,'PLAY_ALPHA','BLOCKED_PRIOR_IMMUTABLE_INTENT')
    require(type(validated) is int and validated<n,'Malformed actual ledger accepted baseline')
    if active_writer is not False:
        return outcome(c,'PLAY_ALPHA','WAITING_EXISTING_PLAY_WRITER' if active_writer is True else 'BLOCKED_PLAY_WRITER_OBSERVATION')
    if original_artifact_verified is not True:
        return outcome(c,'PLAY_ALPHA','BLOCKED_EXACT_ORIGINAL_AAB_EVIDENCE')
    if c['source']!=control and prior_recovery_admitted is not True:
        return outcome(c,'PLAY_ALPHA','BLOCKED_OLDER_SOURCE_RECOVERY_REVIEW')
    # Only the existing Play workflow; no new package/track/writer. For older
    # source the currently unadmitted ancestor recovery must be reviewed first.
    return outcome(c,'PLAY_ALPHA','READY_EXISTING_PLAY_DELIVERY',
                   request={'workflow':PLAY_WORKFLOW,'ref':'main','inputs':{'mode':'deliver','candidate_run_id':str(c['origin_run'])}})

def live_play_readonly(c,control,*,active_writer,original_artifact_verified,prior_recovery_admitted=False):
    """Adapter to existing Play authority; requires normal GH read context only.

    Not used from the active Play workflow; does not edit provider/ledger.
    The separate caller verifies exact original successful release and AAB
    artifact before setting original_artifact_verified.
    """
    # Imported only when called in actual reviewed packaging/play context.
    import ledger
    import admission
    cfg=admission.policy()
    entries=ledger.refs()
    def verified_done(intent,done):
        if {k:v for k,v in done.items() if k not in ledger.DONE and k!='phase'} != {k:v for k,v in intent.items() if k!='phase'}:
            return False
        run=ledger.current_identity(intent)
        return run.get('status')=='completed' and run.get('conclusion')=='success' and done.get('commit_accepted') is True
    def never_sent(intent):
        ledger.proven_burned_not_sent(intent);return True
    return classify_play(c,control,entries,cfg['maximum_baseline'],verify_done=verified_done,
                         validate_prior=ledger.validate_history,prove_not_sent=never_sent,
                         active_writer=active_writer,original_artifact_verified=original_artifact_verified,
                         prior_recovery_admitted=prior_recovery_admitted)

def classify_tvos(c,control,policy,*,route_active,proof_active,signed_active,upload_active,
                  verify_native,verify_signed,allocation_state='FRESH',native_proof_state='UNKNOWN',signed_proof_state='UNKNOWN'):
    """TV_OS is not a generic iOS build. Exact live proof gates are mandatory."""
    c=candidate(c);require(SHA.fullmatch(control),'Invalid TV control')
    n=c['build']
    require(native_proof_state in ('UNKNOWN','ABSENT','COMPLETE','FAILED') and signed_proof_state in ('UNKNOWN','ABSENT','COMPLETE','FAILED'),'Unknown actual TV proof observation')
    if n>9999:return outcome(c,'TV_OS','BLOCKED_APPLE_MARKETING_BUILD_RANGE')
    if allocation_state!='FRESH':
        require(allocation_state in ('ALREADY_DELIVERED','BLOCKED_UNRESOLVED_CONSUMED','SUPERSEDED_BY_HIGHER_CONSUMED'),'Unknown TV reservation state')
        return outcome(c,'TV_OS',allocation_state)
    if proof_active is True:
        return outcome(c,'TV_OS','WAITING_EXACT_NATIVE_TV_PROOF')
    current=policy.get('candidate')
    exact=(isinstance(current,dict) and current.get('source')==c['source'] and current.get('build')==str(n))
    if policy.get('admitted') is not True or not exact:
        # Existing credential-free native proof requires source == protected
        # control. Never label an unsigned reference as candidate parity.
        if native_proof_state=='COMPLETE':return outcome(c,'TV_OS','WAITING_FRESH_TV_POLICY_BIND_EXACT_NATIVE_PROOF')
        if native_proof_state=='FAILED':return outcome(c,'TV_OS','BLOCKED_ACTUAL_TV_NATIVE_PROOF_FAILURE')
        if c['source']==control and proof_active is False and native_proof_state=='ABSENT':
            return outcome(c,'TV_OS','WAITING_FRESH_TV_POLICY_NATIVE_PROOF',
                           proof_request={'workflow':TV_PROOF,'ref':'main','inputs':{'reviewed_product_sha':c['source']}})
        return outcome(c,'TV_OS','BLOCKED_FRESH_TV_POLICY_OR_EXACT_CONTROL')
    if verify_native(policy,c) is not True:
        return outcome(c,'TV_OS','BLOCKED_EXACT_TV_NATIVE_PROFILE_PRIVACY_EVIDENCE')
    if signed_active is True:
        return outcome(c,'TV_OS','WAITING_EXACT_SIGNED_TV_PROOF')
    if route_active is not True:
        return outcome(c,'TV_OS','BLOCKED_TV_STORE_ROUTE_NOT_ACTIVE')
    proof=policy.get('signed_proof')
    signed_exact=(isinstance(proof,dict) and proof.get('source')==c['source'] and proof.get('build')==str(n))
    args={'reviewed_workflow_sha':control,'reviewed_product_sha':c['source'],'build_number':str(n)}
    if not signed_exact or policy.get('upload_admitted') is not True:
        if signed_proof_state=='COMPLETE':return outcome(c,'TV_OS','WAITING_FRESH_TV_POLICY_BIND_EXACT_SIGNED_PROOF')
        if signed_proof_state=='FAILED':return outcome(c,'TV_OS','BLOCKED_ACTUAL_TV_SIGNED_PROOF_FAILURE')
        if signed_proof_state!='ABSENT' or signed_active is not False:return outcome(c,'TV_OS','BLOCKED_TV_SIGNED_PROOF_OBSERVATION')
        return outcome(c,'TV_OS','WAITING_FRESH_SIGNED_TV_PROOF',
                       proof_request={'workflow':TV_STORE,'ref':'main','inputs':dict(args,mode='proof')})
    if verify_signed(policy,c) is not True:
        return outcome(c,'TV_OS','BLOCKED_EXACT_SIGNED_TV_PROOF')
    if upload_active is not False:
        return outcome(c,'TV_OS','WAITING_EXISTING_TV_UPLOAD' if upload_active is True else 'BLOCKED_TV_UPLOAD_OBSERVATION')
    return outcome(c,'TV_OS','READY_EXISTING_TV_DELIVERY',
                   request={'workflow':TV_STORE,'ref':'main','inputs':dict(args,mode='upload')})

def next_store(store,rows):
    """An actual terminal accepted/superseded/burned outcome does not block
    later versions. Ambiguous/reserved outcomes hold only their own store.
    """
    terminal={'ALREADY_DELIVERED','BURNED_NOT_SENT','SUPERSEDED_BY_HIGHER_DELIVERED',
              'SUPERSEDED_BY_HIGHER_BURNED','SUPERSEDED_BY_HIGHER_RESERVED_UNRESOLVED',
              'SUPERSEDED_BY_HIGHER_PROVIDER_CODE','SUPERSEDED_BY_VERIFIED_BASELINE',
              'SUPERSEDED_BY_HIGHER_CONSUMED'}
    mine=[r for r in rows if r['store']==store]
    require(len({r['build'] for r in mine})==len(mine),'Duplicate store queue build')
    for row in sorted(mine,key=lambda r:r['build']):
        if row['state'] not in terminal:return row
    return None

def recover_missing_play_origin(tag,control,read,git,verify_origin):
    """Read-only exact original release-run recovery, not release-created.

    verify_origin must be the existing frozen notes/unique ordinary tag/
    original workflow-run verification (or the reviewed standing equivalent).
    No stale or expired AAB is admitted; actual signed-input verification
    remains the downstream existing Play writer's responsibility.
    """
    match=re.fullmatch(r'v0\.1\.0-alpha\.([1-9][0-9]{0,8})',tag)
    require(match is not None and SHA.fullmatch(control),'Invalid exact recovery tag/control')
    ref=read('git/ref/tags/'+tag)
    require(ref.get('ref')=='refs/tags/'+tag and ref.get('object',{}).get('type')=='commit'
            and SHA.fullmatch(ref['object'].get('sha','')),'Exact published lightweight tag changed')
    source=ref['object']['sha']
    require(source in git('rev-list','--first-parent',control).splitlines(),'Original product not protected first parent')
    data=read(f'actions/workflows/app-release-candidates.yml/runs?event=push&branch=main&head_sha={source}&status=success&per_page=100')
    rows=data.get('workflow_runs')
    require(isinstance(rows,list) and len(rows)==data.get('total_count'),'Incomplete original release workflow inventory')
    original=[r for r in rows if r.get('head_sha')==source and r.get('run_attempt')==1 and r.get('event')=='push'
              and r.get('head_branch')=='main' and r.get('conclusion')=='success']
    require(len(original)==1,'No unique original successful release run')
    run=original[0].get('id');require(type(run) is int and run>0,'Missing original workflow ID')
    c=candidate(verify_origin(run,control))
    require(c['origin_run']==run and c['source']==source and c['tag']==tag and c['build']==int(match[1]),'Verified original release changed')
    jobs=read(f'actions/runs/{run}/attempts/1/jobs?per_page=100');items=jobs.get('jobs')
    require(isinstance(items,list) and len(items)==jobs.get('total_count'),'Incomplete exact source AAB job inventory')
    aab=[j for j in items if j.get('name')=='Android unsigned aab signing input']
    require(len(aab)==1 and aab[0].get('run_id')==run and aab[0].get('head_sha')==source
            and aab[0].get('status')=='completed' and aab[0].get('conclusion')=='success' and aab[0].get('runner_name'),
            'Actual original unsigned AAB did not pass')
    artifacts=read(f'actions/runs/{run}/artifacts?per_page=100');items=artifacts.get('artifacts')
    require(isinstance(items,list) and len(items)==artifacts.get('total_count'),'Incomplete exact original artifact inventory')
    name=f'ocf-android-unsigned-aab-{source}-{run}-1'
    found=[a for a in items if a.get('name')==name]
    require(len(found)==1,'No unique exact original unsigned AAB artifact')
    a=found[0]
    require(type(a.get('id')) is int and a['id']>0 and a.get('expired') is False and
            isinstance(a.get('digest'),str) and re.fullmatch(r'sha256:[0-9a-f]{64}',a['digest'])
            and type(a.get('size_in_bytes')) is int and 0<a['size_in_bytes']<=300*1024*1024,'Original unsigned AAB missing/expired')
    meta=read(f'actions/artifacts/{a["id"]}')
    require(meta.get('name')==name and meta.get('digest')==a['digest'] and meta.get('expired') is False
            and meta.get('workflow_run',{}).get('id')==run and meta.get('workflow_run',{}).get('head_sha')==source,'Original AAB provenance changed')
    return dict(c,artifact_id=a['id'],artifact_sha256=a['digest'][7:])

def live_tvos_readonly(c,control,*,route_active,proof_active,signed_active,upload_active,allocation_state,native_proof_state,signed_proof_state):
    """Existing actual TV admission/read-only native+signed artifact checking."""
    import importlib.util
    from pathlib import Path
    p=Path(__file__).resolve().parent/'apple/tvos-release-draft/admission.py'
    spec=importlib.util.spec_from_file_location('actual_tvos_admission',p)
    tv=importlib.util.module_from_spec(spec);spec.loader.exec_module(tv)
    policy=tv.read_policy()
    def native(pol,item):
        try:
            exact=tv.check_policy(pol,upload=False)
            require(exact['source']==item['source'] and exact['build']==str(item['build']),'TV candidate changed')
            tv.metadata(pol,exact,{'GITHUB_SHA':control},upload=False)
            return True
        except (ValueError,OSError,TypeError,KeyError,AttributeError):return False
    def signed(pol,item):
        try:
            exact=tv.check_policy(pol,upload=True)
            require(exact['source']==item['source'] and exact['build']==str(item['build']),'TV signed candidate changed')
            tv.metadata(pol,exact,{'GITHUB_SHA':control},upload=True)
            return True
        except (ValueError,OSError,TypeError,KeyError,AttributeError):return False
    return classify_tvos(c,control,policy,route_active=route_active,proof_active=proof_active,
        signed_active=signed_active,upload_active=upload_active,verify_native=native,verify_signed=signed,
        allocation_state=allocation_state,native_proof_state=native_proof_state,signed_proof_state=signed_proof_state)
