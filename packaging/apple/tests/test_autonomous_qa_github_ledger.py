import importlib.util
import json
from pathlib import Path
from types import SimpleNamespace
import unittest

spec=importlib.util.spec_from_file_location('adapter',Path(__file__).resolve().parents[1]/'autonomous-qa-github-ledger.py');adapter=importlib.util.module_from_spec(spec);spec.loader.exec_module(adapter)
S='a'*40; T='a'*64; P=adapter.PREFIX+T+'-'; R=P+'000000000001'

class AdapterTest(unittest.TestCase):
    def test_parse_refs_rejects_gap_peel_duplicate_wrong_namespace(self):
        self.assertEqual(adapter.parse_refs(f'{S}\t{R}\n'.encode(),P),[(R,S)])
        for raw in (f'{S}\t{P}000000000002\n',f'{S}\t{R}^{{}}\n',f'{S}\t{R}\n{S}\t{R}\n',f'{S}\trefs/tags/else\n'):
            with self.assertRaises(ValueError):adapter.parse_refs(raw.encode(),P)
    def test_tag_exact_workflow_object_and_bytes(self):
        row={'writer_workflow':S}; raw=f'object {S}\ntype commit\ntag {R.removeprefix("refs/tags/")}\ntagger OCF Release Ledger <ledger@ocfproject.org> 1 +0000\n\n'.encode()+adapter.canonical(row)+b'\n'
        self.assertEqual(adapter.parse_tag(raw,R),row)
        for bad in (raw.replace(b'type commit',b'type blob'),raw.replace(S.encode(),b'b'*40,1),raw.replace(b'ledger@ocfproject.org',b'fake@example.org'),raw.replace(b':',b': ')):
            with self.assertRaises(ValueError):adapter.parse_tag(bad,R)
    def test_context_denies_non_main_rerun_wrong_remote_and_workflow(self):
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':adapter.guard.REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':adapter.guard.WORKFLOW+'@refs/heads/main','GITHUB_SHA':S,'GITHUB_RUN_ID':'1'}
        def run(args,**kwargs):return SimpleNamespace(returncode=0,stdout=(S if 'HEAD' in args else adapter.URL).encode()+b'\n')
        adapter.GitHubLedger('.',T,immutable_rule=2,pinned_rules=None,run=run,env=env).verify_context()
        for patch in ({'GITHUB_REF':'refs/heads/other'},{'GITHUB_REF_PROTECTED':'false'},{'GITHUB_RUN_ATTEMPT':'2'},{'GITHUB_WORKFLOW_REF':'other'},{'GITHUB_SHA':'b'*40}):
            with self.assertRaises(ValueError):adapter.GitHubLedger('.',T,immutable_rule=2,pinned_rules=None,run=run,env=env|patch).verify_context()
        def bad(args,**kwargs):return SimpleNamespace(returncode=0,stdout=(S if 'HEAD' in args else 'https://example.org/else').encode()+b'\n')
        with self.assertRaises(ValueError):adapter.GitHubLedger('.',T,immutable_rule=2,pinned_rules=None,run=bad,env=env).verify_context()

if __name__=='__main__':unittest.main()
