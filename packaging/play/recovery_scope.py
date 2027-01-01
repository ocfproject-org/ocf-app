#!/usr/bin/env python3
"""Disabled exact-origin ordinary Play catch-up schema/continuity seam.

Existing ordinary (source == writer), bootstrap 289 and schema2 bytes must
remain unchanged. A future reviewed integration must independently verify the
immutable queue dispatch intent and use the *existing* original-run/frozen
release/AAB/CI verifier and existing provider reservation/writer.
"""
import hashlib
import json
from pathlib import Path
import re

SHA=re.compile(r'[0-9a-f]{40}\Z')
HEX=re.compile(r'[0-9a-f]{64}\Z')
SCOPE='ordinary-catchup-v1'
PACKAGE='org.ocfproject.ocf'
TRACK='alpha'
FIELDS={'schema','phase','package','track','build','source','release_run_id','workflow_run_id',
        'candidate_sha256','preflight_sha256','writer_source','delivery_scope'}
NEW={'origin_tag','origin_release_id','origin_artifact_sha256','recovery_intent_sha256'}
DONE={'signed_sha256','provider_receipt_sha256','commit_accepted'}

def require(ok,msg):
    if not ok:raise ValueError(msg)

def canonical(x):
    return json.dumps(x,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()

def digest(x):return hashlib.sha256(canonical(x)).hexdigest()

def policy(path=Path(__file__).with_name('recovery-scope-policy.json')):
    p=json.loads(path.read_text());require(policy_valid(p),'Reviewed exact-origin Play recovery not admitted');return p

def policy_valid(p):
    return (isinstance(p,dict) and set(p)=={'schema','admitted','package','track','scope','exclusive_release_operator',
        'authority_receipt_sha256','migration_receipt_sha256','historical_workflow_blobs','active_workflow_blob'}
        and p['schema']==1 and p['admitted'] is True and p['package']==PACKAGE and p['track']==TRACK
        and p['scope']==SCOPE and p['exclusive_release_operator'] is True
        and all(isinstance(p[k],str) and HEX.fullmatch(p[k]) for k in ('authority_receipt_sha256','migration_receipt_sha256'))
        and isinstance(p['historical_workflow_blobs'],list) and bool(p['historical_workflow_blobs'])
        and all(isinstance(x,str) and SHA.fullmatch(x) for x in p['historical_workflow_blobs'])
        and len(set(p['historical_workflow_blobs']))==len(p['historical_workflow_blobs'])
        and isinstance(p['active_workflow_blob'],str) and SHA.fullmatch(p['active_workflow_blob']) is not None)

def workflow_continuity(historical,active,p):
    require(policy_valid(p),'Play recovery continuity migration not admitted')
    return active==p['active_workflow_blob'] and (historical==active or historical in p['historical_workflow_blobs'])

def candidate_fields(c):
    require(isinstance(c,dict) and SHA.fullmatch(c.get('source','')) and SHA.fullmatch(c.get('control_source',''))
            and type(c.get('build')) is int and 0<c['build']<=999999999
            and c.get('version')==f"0.1.0-alpha.{c['build']}" and c.get('tag')=='v'+c['version']
            and type(c.get('run_id')) is int and c['run_id']>0
            and type(c.get('release_id')) is int and c['release_id']>0
            and type(c.get('artifact_id')) is int and c['artifact_id']>0
            and all(isinstance(c.get(k),str) and HEX.fullmatch(c[k]) for k in ('artifact_sha256','public_notes_sha256','bundled_notes_sha256')),
            'Exact original candidate evidence incomplete')
    return c

def admit_recovery(p,verified_candidate,verified_intent,writer,run,entries,*,ancestor,origin_verifier,verify_queue,history_verifier):
    """Callbacks are mandatory actual existing proof seams, not owner flags.

    verify_queue independently checks canonical immutable queue/dispatch
    receipt and actual target workflow run. origin_verifier repeats the exact
    existing frozen release, original run, same-run AAB+CI verification and
    returns the same candidate. history_verifier is actual Play ledger history.
    """
    require(policy_valid(p) and SHA.fullmatch(writer) and type(run) is int and run>0,'No standing Play recovery authority')
    c=candidate_fields(verified_candidate);source=c['source'];n=c['build']
    require(source!=writer and c['control_source']==writer and c.get('delivery_scope')==SCOPE
            and ancestor(source,writer) is True,'Recovery must be exact earlier first-parent source and current reviewed writer')
    intent={'scope':SCOPE,'package':PACKAGE,'track':TRACK,'source':source,'tag':c['tag'],'build':n,
            'origin_run':c['run_id'],'release_id':c['release_id'],'writer':writer,'delivery_run':run,
            'authority_receipt_sha256':p['authority_receipt_sha256']}
    require(verified_intent==intent and verify_queue(intent) is True,'No actual exact immutable recovery dispatch ownership')
    require(origin_verifier(c['run_id'])==c,'Original successful release or artifact changed')
    require(isinstance(entries,dict) and all(type(k[0]) is int and k[0]<n for k in entries),'Equal or higher Play reservation prevents recovery')
    accepted=history_verifier(entries,n)
    require(type(accepted) is int and accepted<n,'Earlier immutable Play delivery unresolved')
    return dict(c,recovery_intent_sha256=digest(intent))

def recovery_record(c,run,preflight):
    candidate_fields(c)
    require(c.get('delivery_scope')==SCOPE and HEX.fullmatch(c.get('recovery_intent_sha256',''))
            and type(run) is int and run>0 and type(preflight.get('maximum_code')) is int
            and preflight['maximum_code']<c['build'],'Missing exact fresh recovery provider receipt')
    row={'schema':3,'phase':'intent','package':PACKAGE,'track':TRACK,'build':c['build'],'source':c['source'],
         'release_run_id':c['run_id'],'workflow_run_id':run,'candidate_sha256':digest(c),
         'preflight_sha256':digest(preflight),'writer_source':c['control_source'],'delivery_scope':SCOPE,
         'origin_tag':c['tag'],'origin_release_id':c['release_id'],'origin_artifact_sha256':c['artifact_sha256'],
         'recovery_intent_sha256':c['recovery_intent_sha256']}
    return validate_record(row,lambda _:None)

def validate_record(row,legacy_validator):
    """Never reinterpret ordinary schema2 or relax its source==writer check."""
    if row.get('schema')!=3:return legacy_validator(row)
    require(row.get('phase') in ('intent','done') and set(row)==FIELDS|NEW|(DONE if row.get('phase')=='done' else set())
            and row.get('package')==PACKAGE and row.get('track')==TRACK and row.get('delivery_scope')==SCOPE
            and SHA.fullmatch(row.get('source','')) and SHA.fullmatch(row.get('writer_source',''))
            and row['source']!=row['writer_source'] and type(row.get('build')) is int and 0<row['build']<=999999999
            and row['origin_tag']==f"v0.1.0-alpha.{row['build']}"
            and all(type(row.get(k)) is int and row[k]>0 for k in ('release_run_id','workflow_run_id','origin_release_id'))
            and all(isinstance(row.get(k),str) and HEX.fullmatch(row[k]) for k in ('candidate_sha256','preflight_sha256','origin_artifact_sha256','recovery_intent_sha256')),
            'Malformed exact Play recovery schema3 record')
    if row['phase']=='done':
        require(row['commit_accepted'] is True and all(isinstance(row.get(k),str) and HEX.fullmatch(row[k]) for k in ('signed_sha256','provider_receipt_sha256')),
                'Malformed recovery completion')
    return row
