#!/usr/bin/env python3
"""Credential-free local Git CAS rehearsal; explicitly refuses network paths.

This proves Git's atomic ref creation in a synthetic bare repository, not
remote GitHub ruleset enforcement or workflow writer identity. It must not be
used as a production ledger adapter.
"""
import hashlib
import json
from pathlib import Path
import re
import subprocess


def git(repo, *args, data=None, check=True):
    return subprocess.run(['git','--git-dir',str(repo),*args],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=check)


class LocalGitFixture:
    def __init__(self, repo, train):
        self.repo = Path(repo).resolve()
        if not self.repo.is_dir() or not re.fullmatch(r'[0-9a-f]{64}',train):
            raise ValueError('Invalid local test ledger')
        if git(self.repo,'rev-parse','--is-bare-repository').stdout.strip()!=b'true':
            raise ValueError('Expected synthetic bare repository')
        self.prefix=f'refs/tags/ocf-apple-ledger-fixture/{train}/'

    def verified_capabilities(self):
        # Local fixture only; no production trust assertion.
        return True

    def rows(self):
        refs=git(self.repo,'for-each-ref','--format=%(refname) %(objectname)',self.prefix).stdout.decode().splitlines()
        rows=[]
        for i, entry in enumerate(refs,1):
            ref,obj=entry.split()
            if ref!=f'{self.prefix}{i:012d}':raise ValueError('Missing/noncanonical ledger slot')
            raw=git(self.repo,'cat-file','blob',obj).stdout
            row=json.loads(raw)
            canonical=json.dumps(row,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()
            if raw!=canonical:raise ValueError('Unexpected ledger blob representation')
            rows.append(row)
        return rows

    def head_digest(self):
        rows=self.rows()
        if not rows:return None
        return hashlib.sha256(json.dumps(rows[-1],sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()).hexdigest()

    def create_if_absent(self, expected, row):
        rows=self.rows()
        current=hashlib.sha256(json.dumps(rows[-1],sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()).hexdigest() if rows else None
        if current!=expected:return False
        raw=json.dumps(row,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()
        obj=git(self.repo,'hash-object','-w','--stdin',data=raw).stdout.decode().strip()
        # Expected-old all zero enforces actual atomic create-if-absent; never
        # update another allocation. This is only a local synthetic rehearsal.
        fmt=git(self.repo,'rev-parse','--show-object-format').stdout.decode().strip()
        zeros='0'*(64 if fmt=='sha256' else 40)
        result=git(self.repo,'update-ref',f'{self.prefix}{len(rows)+1:012d}',obj,zeros,check=False)
        return result.returncode==0
