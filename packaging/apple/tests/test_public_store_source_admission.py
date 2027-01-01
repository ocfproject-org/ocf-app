"""No real git remote, provider, or credential needed for source-binding fixtures."""
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch
p=Path(__file__).resolve().parents[1]/'public-store-source-admission.py'
s=importlib.util.spec_from_file_location('store_source',p);m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
P='a'*40;C='b'*40;N='362';REF='refs/tags/v0.1.0-alpha.'+N
ENV={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch',
     'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
     'OCF_APPLE_VERSION':'1.0','OCF_APPLE_PUBLIC_STORE_VERSION':'1.0','GITHUB_SHA':C,
     'OCF_APPROVED_WORKFLOW_SHA':C,'OCF_REVIEWED_SHA':P,'OCF_APPLE_BUILD_NUMBER':N,'GITHUB_RUN_ID':'1',
     'GITHUB_WORKFLOW_REF':m.REPO+'/.github/workflows/apple-testflight.yml@refs/heads/main'}


def data():return {('rev-parse','HEAD'):C,('status','--porcelain','--untracked-files=no'):'',
    ('remote','get-url','origin'):'https://github.com/'+m.REPO+'.git',('cat-file','-t',REF):'commit',
    ('rev-parse',REF):P,('rev-list','--first-parent',C):C+'\n'+P,
    ('diff','--no-renames','--name-status',P,C):'M\tpackaging/apple/release.py\nA\tpackaging/apple/public-store-source-admission.py\nM\tpackaging/apple/store-required-metadata.py'}

class SourceAdmission(unittest.TestCase):
    def test_current_main_control_can_bind_existing_tag_ancestor(self):
        self.assertEqual(m.admission(ENV,git=lambda *args:data()[args]),(C,P,N))
    def test_context_ref_flags_and_series_are_exact(self):
        for k in ENV:
            with self.subTest(k=k),self.assertRaises(ValueError):m.context(dict(ENV,**{k:'bad'}))
    def test_standard_workflows_stage_the_published_product_and_recheck_control_before_secrets(self):
        root=p.parents[2]
        for name in ('apple-testflight.yml','apple-mac-app-store.yml'):
            body=(root/'.github/workflows'/name).read_text()
            self.assertIn('reviewed_control_sha:',body)
            self.assertIn('inputs.reviewed_control_sha == github.sha',body)
            self.assertNotIn('inputs.reviewed_sha == github.sha',body)
            self.assertIn('public-store-stage.sh',body)
            self.assertIn('public-store-source-admission.py',body)
            self.assertLess(body.index('public-store-source-admission.py'),body.index('secrets.APPLE_DISTRIBUTION'))
            self.assertIn('public-store-delivery-admission.py',body)
            self.assertLess(body.index('public-store-delivery-admission.py'),body.index('secrets.APPLE_DISTRIBUTION'))
        stage=(root/'packaging/apple/public-store-stage.sh').read_text()
        self.assertIn('git worktree add --detach "$product" "$1"',stage)
        self.assertIn('cd "$product"',stage)
        self.assertIn('bash packaging/apple/stage-production.sh',stage)
        self.assertIn('helper="$control/packaging/apple/release.py"',(root/'packaging/apple/signing.sh').read_text())

    def test_tag_identity_history_control_drift_or_product_change_rejected(self):
        for key,value in ((('rev-parse',REF),C),(('cat-file','-t',REF),'tag'),
            (('rev-list','--first-parent',C),C),(('status','--porcelain','--untracked-files=no'),' M lib/main.dart'),
            (('diff','--no-renames','--name-status',P,C),'M\tlib/main.dart'),
            (('diff','--no-renames','--name-status',P,C),'D\tpackaging/apple/release.py'),
            (('diff','--no-renames','--name-status',P,C),'M\tpubspec.lock')):
            table=data();table[key]=value
            with self.subTest(key=key,value=value),self.assertRaises(ValueError):m.admission(ENV,git=lambda *args:table[args])

    def test_standing_origin_binds_exact_product_ancestor_without_manual_drift_override(self):
        table=data();table[('diff','--no-renames','--name-status',P,C)]='M\tlib/main.dart'
        evidence={'item':{'source':P,'build':int(N)},'intent':{'control':C},'dispatch':{'run_id':1}}
        with self.assertRaises(ValueError):m.admission(ENV,git=lambda *args:table[args])
        with patch.object(m,'queue_evidence',return_value=evidence):
            self.assertEqual(m.admission(ENV,git=lambda *args:table[args]),(C,P,N))
            table[('rev-list','--first-parent',C)]=C
            with self.assertRaises(ValueError):m.admission(ENV,git=lambda *args:table[args])
    def test_half_queue_inputs_cannot_select_standing_path(self):
        for change in ({'OCF_ORIGIN_RELEASE_RUN_ID':'123'},{'OCF_DELIVERY_QUEUE_INTENT_SHA256':'d'*64},{'OCF_ORIGIN_RELEASE_RUN_ID':'123','OCF_DELIVERY_QUEUE_INTENT_SHA256':'bad'}):
            with self.assertRaises(ValueError):m.queue_evidence(dict(ENV,**change))
