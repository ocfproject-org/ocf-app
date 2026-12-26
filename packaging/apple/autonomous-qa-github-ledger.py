#!/usr/bin/env python3
"""Review-only GitHub immutable tag adapter. No CLI/active workflow entrypoint.

Future caller must provide reviewed policy and actual protected rule IDs. Writer
runs in an isolated no-Apple-secret job with only GitHub contents/attestations
write. Every record is a canonical attested JSON message in an annotated tag
pointing to its exact protected workflow commit, not a public signed artifact.
"""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time

P = Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('github_guard',P/'autonomous-qa-github-guard.py')
guard=importlib.util.module_from_spec(spec);spec.loader.exec_module(guard)
PREFIX='refs/tags/ocf-apple-ledger/v1/'
URL='https://github.com/ocfproject-org/ocf-app.git'


def require(value, message):
    if not value: raise ValueError(message)


def canonical(row):
    return json.dumps(row,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()


def digest(row):return hashlib.sha256(canonical(row)).hexdigest()


def parse_refs(raw, prefix):
    refs={}
    for line in raw.decode().splitlines():
        cols=line.split('\t'); require(len(cols)==2,'Malformed Git remote ledger ref')
        obj,ref=cols
        require(re.fullmatch(r'[0-9a-f]{40}',obj) and ref.startswith(prefix),'Unexpected ledger ref/object')
        # ls-remote --refs excludes peeled rows and pseudorefs.
        require(re.fullmatch(re.escape(prefix)+r'[0-9]{12}',ref) and ref not in refs,'Noncanonical ledger slot')
        refs[ref]=obj
    ordered=sorted(refs.items())
    require(all(ref==f'{prefix}{i:012d}' for i,(ref,_) in enumerate(ordered,1)),'Missing immutable ledger sequence slot')
    return ordered


def parse_tag(raw, ref):
    header, sep, body=raw.partition(b'\n\n')
    require(sep and body.endswith(b'\n'),'Malformed ledger annotated tag')
    lines=header.decode().splitlines()
    require(len(lines)==4 and lines[0].startswith('object ') and lines[1]=='type commit' and lines[2]=='tag '+ref.removeprefix('refs/tags/') and lines[3].startswith('tagger OCF Release Ledger <ledger@ocfproject.org> '),'Unexpected ledger tag metadata')
    row=json.loads(body[:-1]); require(isinstance(row,dict) and canonical(row)==body[:-1],'Noncanonical ledger tag message')
    require(re.fullmatch(r'[0-9a-f]{40}',row.get('writer_workflow','')) and lines[0]=='object '+row['writer_workflow'],'Ledger tag does not bind exact workflow commit')
    return row


class GitHubLedger:
    def __init__(self, root, train, *, creation_rule, immutable_rule, pinned_rules=None, run=subprocess.run, env=None):
        self.root=Path(root).resolve();self.run=run;self.env=dict(os.environ if env is None else env)
        require(re.fullmatch(r'[0-9a-f]{64}',train),'Invalid ledger train')
        self.prefix=PREFIX+train+'/';self.creation_rule=creation_rule;self.immutable_rule=immutable_rule;self.pinned_rules=pinned_rules

    def git(self,*args,data=None,check=True):
        result=self.run(['git','--no-replace-objects','-C',str(self.root),*args],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
        if check:require(result.returncode==0,'Git ledger read or metadata command failed')
        return result

    def verify_context(self):
        e=self.env
        require(e.get('GITHUB_ACTIONS')=='true' and e.get('GITHUB_REPOSITORY')==guard.REPO and e.get('GITHUB_REF')=='refs/heads/main' and e.get('GITHUB_REF_PROTECTED')=='true' and e.get('GITHUB_EVENT_NAME')=='workflow_dispatch' and e.get('GITHUB_RUN_ATTEMPT')=='1','Untrusted ledger writer context')
        require(e.get('GITHUB_WORKFLOW_REF')==guard.WORKFLOW+'@refs/heads/main','Unexpected ledger writer workflow')
        require(re.fullmatch(r'[0-9a-f]{40}',e.get('GITHUB_SHA','')) and re.fullmatch(r'[1-9][0-9]*',e.get('GITHUB_RUN_ID','')),'Missing exact protected run identity')
        require(self.git('rev-parse','HEAD').stdout.decode().strip()==e['GITHUB_SHA'],'Ledger writer checkout changed')
        require(self.git('remote','get-url','origin').stdout.decode().strip()in (URL,URL.removesuffix('.git')),'Noncanonical ledger remote')

    def verified_capabilities(self):
        self.verify_context()
        if self.pinned_rules is None:
            guard.verify_remote_protection(self.creation_rule,self.immutable_rule,self.run)
        else:
            require(isinstance(self.pinned_rules,dict) and set(self.pinned_rules)=={'creation','immutable','actor_edit_timestamp_proof'} and re.fullmatch(r'[0-9a-f]{64}', self.pinned_rules['actor_edit_timestamp_proof']),'No separately tested pinned rule baseline')
            creation,immutable=self.pinned_rules['creation'],self.pinned_rules['immutable']
            require(creation['id']==self.creation_rule and immutable['id']==self.immutable_rule,'Pinned ruleset identity changed')
            guard.verify_remote_pinned_protection(creation,immutable,self.run)
        return True

    def rows(self):
        self.verified_capabilities()
        refs=parse_refs(self.git('ls-remote','--refs','origin',self.prefix+'*').stdout,self.prefix)
        rows=[]
        for ref,obj in refs:
            self.git('fetch','--no-tags','origin',ref)
            raw=self.git('cat-file','tag',obj).stdout
            row=parse_tag(raw,ref)
            with tempfile.TemporaryDirectory() as directory:
                record=Path(directory)/'ledger.json';record.write_bytes(canonical(row))
                guard.verify_attestation(record,row['writer_workflow'],self.run)
            rows.append(row)
        return rows

    def head_digest(self):
        rows=self.rows()
        return digest(rows[-1]) if rows else None

    def create_if_absent(self,expected,row):
        # The canonical record must already have a genuine exact main-workflow
        # attestation before remote creation. No signer/Apple secrets here.
        self.verified_capabilities()
        require(row.get('writer_workflow')==self.env['GITHUB_SHA'] and row.get('writer_run')==int(self.env['GITHUB_RUN_ID']) and row.get('attempt')==1,'Record not bound to writer run')
        rows=self.rows()
        if (digest(rows[-1]) if rows else None)!=expected:return False
        require(row.get('prior')==expected,'Record prior hash changed')
        with tempfile.TemporaryDirectory() as directory:
            record=Path(directory)/'ledger.json';record.write_bytes(canonical(row))
            guard.verify_attestation(record,row['writer_workflow'],self.run)
        ref=f'{self.prefix}{len(rows)+1:012d}'
        # Never force or update. A successful push must explicitly report a new
        # ref; an up-to-date response (including same object) is not a CAS win.
        payload=(f"object {row['writer_workflow']}\ntype commit\ntag {ref.removeprefix('refs/tags/')}\ntagger OCF Release Ledger <ledger@ocfproject.org> {int(time.time())} +0000\n\n").encode()+canonical(row)+b'\n'
        obj=self.git('mktag',data=payload).stdout.decode().strip()
        require(re.fullmatch(r'[0-9a-f]{40}',obj),'Invalid annotated tag object')
        result=self.git('push','--porcelain','origin',obj+':'+ref,check=False)
        if result.returncode!=0:return False
        line=[s for s in result.stdout.decode().splitlines() if s.startswith('*\t') and ('\t[new tag]' in s or '\t[new reference]' in s)]
        require(len(line)==1 and line[0].split('\t')[1].endswith(':'+ref),'Git did not confirm new immutable ref creation')
        require(self.head_digest()==digest(row),'Independent immutable record readback failed')
        return True
