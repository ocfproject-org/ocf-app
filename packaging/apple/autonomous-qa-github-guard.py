#!/usr/bin/env python3
"""Strict read-only GitHub ledger protection/provenance verification helpers.

A future reviewed writer must use actual atomic ref creation, then independent
readback; this module does not create refs, rules or attestations. No credentials
are read outside the caller's normal GitHub CLI authentication.
"""
import json
import hashlib
import re
import subprocess
from pathlib import Path

REPO = 'ocfproject-org/ocf-app'
WORKFLOW = REPO + '/.github/workflows/apple-autonomous-qa.yml'
PATTERN = 'refs/tags/ocf-apple-ledger/v1/**'
ACTIONS_APP_ID = 15368


def require(value, message):
    if not value: raise ValueError(message)


def verify_rulesets(creation, immutable):
    for rule in (creation, immutable):
        require(isinstance(rule, dict) and rule.get('target') == 'tag' and rule.get('enforcement') == 'active', 'Ledger tag rule not active')
        conditions = rule.get('conditions', {})
        require(conditions == {'ref_name': {'include': [PATTERN], 'exclude': []}}, 'Ledger namespace not exactly protected')
        require(type(rule.get('id')) is int and rule['id'] > 0, 'Missing ruleset identity')
    require(creation['id'] != immutable['id'], 'Creation and mutation rules must be independent')
    require(creation.get('rules') == [{'type': 'creation'}], 'Unexpected ledger creation protection')
    require(creation.get('bypass_actors') == [{'actor_id': ACTIONS_APP_ID,'actor_type': 'Integration','bypass_mode': 'always'}], 'Creation bypass not limited to verified GitHub Actions app')
    rules = immutable.get('rules', [])
    require(isinstance(rules, list) and len(rules)==2 and {r.get('type') for r in rules} == {'update','deletion'}, 'No independent update/delete denial')
    require(all(set(r)=={'type'} or set(r)=={'type','parameters'} and r['type']=='update' and r['parameters']=={'update_allows_fetch_and_merge':False} for r in rules), 'Unexpected mutation permission')
    require(immutable.get('bypass_actors') == [], 'Ledger updates/deletions may be bypassed')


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
    result=run(['gh','api',f'repos/{REPO}/rulesets/{rule_id}'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Unable to verify actual remote ruleset; no ledger admission')
    obj=json.loads(result.stdout)
    require(isinstance(obj,dict) and obj.get('id')==rule_id,'Unexpected ruleset identity')
    return obj


def verify_remote_protection(creation_id, immutable_id, run=subprocess.run):
    verify_rulesets(fetch_rule(creation_id,run),fetch_rule(immutable_id,run))


def visible_rule_receipt(rule):
    """Stable, exact visible capability fields, including server update epoch."""
    stamp=rule.get('updated_at','')
    require(isinstance(stamp,str) and re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]+)?Z',stamp),'Missing actual ruleset update timestamp')
    fields={k:rule[k] for k in ('id','target','enforcement','conditions','rules','updated_at')}
    return hashlib.sha256(json.dumps(fields,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()).hexdigest()


def verify_pinned_public_rules(creation,immutable,baseline_creation,baseline_immutable):
    # Baseline full actor readback must have been independently admitted in
    # protected policy. Actual setup must separately prove actor edits update
    # server timestamp, otherwise this lower-privilege path is not admitted.
    verify_rulesets(baseline_creation,baseline_immutable)
    for actual,baseline in ((creation,baseline_creation),(immutable,baseline_immutable)):
        require(visible_rule_receipt(actual)==visible_rule_receipt(baseline),'Ruleset changed since approved actor readback')
        if 'bypass_actors' in actual:
            require(actual['bypass_actors']==baseline['bypass_actors'],'Ruleset bypass actors changed')


def verify_remote_pinned_protection(baseline_creation,baseline_immutable,run=subprocess.run):
    verify_pinned_public_rules(fetch_rule(baseline_creation['id'],run),fetch_rule(baseline_immutable['id'],run),baseline_creation,baseline_immutable)
