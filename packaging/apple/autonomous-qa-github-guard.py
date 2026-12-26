#!/usr/bin/env python3
"""Strict read-only GitHub ledger protection/provenance verification helpers.

A future reviewed writer must use actual atomic ref creation, then independent
readback; this module does not create refs, rules or attestations. No credentials
are read outside the caller's normal GitHub CLI authentication.
"""
import json
import hashlib
import datetime as dt
import time
import re
import subprocess
from pathlib import Path

REPO = 'ocfproject-org/ocf-app'
WORKFLOW = REPO + '/.github/workflows/apple-autonomous-qa.yml'
PATTERN = 'refs/tags/ocf-apple-ledger/v1/**'
ACTIONS_APP_ID = 15368


def require(value, message):
    if not value: raise ValueError(message)


def verify_immutable_rule(immutable):
    # Actual GitHub rejects github-actions as a creation-only bypass actor for
    # this repository. Raw repo writers can create tags, but only exact
    # workload-attested canonical rows ever authorize allocation. Untrusted raw
    # tags fail closed. Actual independent no-update/no-delete is mandatory.
    require(isinstance(immutable,dict) and immutable.get('target')=='tag' and immutable.get('enforcement')=='active','Ledger immutable rule not active')
    require(immutable.get('conditions')=={'ref_name':{'include':[PATTERN],'exclude':[]}},'Ledger namespace not exactly protected')
    require(type(immutable.get('id')) is int and immutable['id']>0,'Missing ruleset identity')
    rules=immutable.get('rules',[])
    require(isinstance(rules,list) and len(rules)==2 and {r.get('type') for r in rules}=={'update','deletion'},'No independent update/delete denial')
    require(all(set(r)=={'type'} or set(r)=={'type','parameters'} and r['type']=='update' and r['parameters']=={'update_allows_fetch_and_merge':False} for r in rules),'Unexpected mutation permission')
    require(immutable.get('bypass_actors')==[],'Ledger updates/deletions may be bypassed')


def canonical_record(path, expected_workflow):
    require(re.fullmatch(r'[0-9a-f]{40}',expected_workflow), 'Invalid expected workflow digest')
    require(path.is_file() and not path.is_symlink(), 'Invalid ledger record')
    content=path.read_bytes()
    row=json.loads(content)
    require(isinstance(row,dict) and row.get('writer_workflow')==expected_workflow, 'Record/workflow mismatch')
    require(content==json.dumps(row,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode(), 'Noncanonical ledger bytes')
    return row


def verify_attestation(path, expected_workflow, run=subprocess.run):
    canonical_record(path,expected_workflow)
    # Exact protected canonical source and signer workflow, not arbitrary
    # attestations from a branch or another Actions job with write permission.
    args=['gh','attestation','verify',str(path),'--repo',REPO,'--signer-workflow',WORKFLOW,
          '--source-ref','refs/heads/main','--source-digest',expected_workflow,'--signer-digest',expected_workflow,
          '--deny-self-hosted-runners','--predicate-type','https://slsa.dev/provenance/v1','--format','json']
    result=run(args,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Exact protected workflow record attestation did not verify')
    receipt=json.loads(result.stdout)
    require(isinstance(receipt,list) and bool(receipt),'No actual verified provenance receipt')


def fetch_rule(rule_id, run=subprocess.run):
    require(type(rule_id) is int and rule_id>0,'Invalid configured ruleset ID')
    result=run(['gh','api','-H','Cache-Control: no-cache, no-store','-H','Pragma: no-cache',f'repos/{REPO}/rulesets/{rule_id}?ocf_probe={time.time_ns()}'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Unable to verify actual remote ruleset; no ledger admission')
    obj=json.loads(result.stdout)
    require(isinstance(obj,dict) and obj.get('id')==rule_id,'Unexpected ruleset identity')
    return obj


def visible_rule_receipt(rule):
    stamp=rule.get('updated_at','')
    require(isinstance(stamp,str) and re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]+)?(?:Z|[+-][0-9]{2}:[0-9]{2})',stamp),'Missing actual ruleset update timestamp')
    instant=dt.datetime.fromisoformat(stamp.replace('Z','+00:00')).astimezone(dt.timezone.utc).isoformat()
    fields={k:rule[k] for k in ('id','target','enforcement','conditions','rules')};fields['updated_at']=instant
    # Normalize API ordering and explicit false update parameter (server may
    # omit the default); semantic permissions must still be strictly checked.
    fields['rules']=sorted([{'type':r['type']} if r.get('type')=='update' and r.get('parameters',{}).get('update_allows_fetch_and_merge',False) is False else r for r in fields['rules']],key=lambda r:r['type'])
    return hashlib.sha256(json.dumps(fields,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()).hexdigest()


def verify_pinned_public_rule(actual,baseline):
    # Synthetic hosted proof established actor edits change uncached public
    # server timestamps; cache-busting/no-cache required on every lookup.
    verify_immutable_rule(baseline)
    require(visible_rule_receipt(actual)==visible_rule_receipt(baseline),'Ruleset changed since approved full actor readback')
    if 'bypass_actors' in actual:require(actual['bypass_actors']==baseline['bypass_actors'],'Ruleset bypass actors changed')


def verify_remote_pinned_protection(baseline,run=subprocess.run):
    verify_pinned_public_rule(fetch_rule(baseline['id'],run),baseline)
