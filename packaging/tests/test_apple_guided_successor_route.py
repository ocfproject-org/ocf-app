#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import copy
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('apple_successor', ROOT/'packaging/route-guided-apple-successor.py')
route = importlib.util.module_from_spec(spec)
spec.loader.exec_module(route)

class AppleSuccessorRoute(unittest.TestCase):
    def fixture(self, platform='ios'):
        r = route.R
        sha = 'a'*40
        body = f'<!-- ocf-guided-native-proof: {platform}:{sha} -->'
        return {'action':'edited','number':812,'repository':{'full_name':r.REPO},'changes':{'body':{'from':''}},'pull_request':{'number':812,'draft':True,'state':'open','body':body,'head':{'sha':sha,'ref':r.BRANCH,'repo':{'full_name':r.REPO}},'base':{'ref':r.BASE,'repo':{'full_name':r.REPO}}}}

    def test_disabled_until_bound(self):
        with patch.object(route.R,'PR',0):
            self.assertIsNone(route.select(self.fixture(),'1'))

    def test_two_exact_platforms_and_no_cross_lane(self):
        with patch.object(route.R,'PR',812):
            for platform in ('ios','macos'):
                self.assertEqual(route.select(self.fixture(platform),'1')['platform'],platform)
            for platform in ('linux','windows','android','tvos'):
                self.assertIsNone(route.select(self.fixture(platform),'1'))

    def test_stale_repeated_revoked_or_wrong_identity(self):
        with patch.object(route.R,'PR',812):
            e=self.fixture(); self.assertIsNone(route.select(e,'2'))
            for mutation in ('head','draft','branch','marker','repeat','multi','base'):
                m=copy.deepcopy(e); pr=m['pull_request']
                if mutation=='head': pr['head']['sha']='b'*40
                if mutation=='draft': pr['draft']=False
                if mutation=='branch': pr['head']['ref']='wrong'
                if mutation=='marker': pr['body']=''
                if mutation=='repeat': m['changes']['body']['from']=pr['body']
                if mutation=='multi': pr['body']+='\n'+pr['body']
                if mutation=='base': pr['base']['ref']='wrong'
                self.assertIsNone(route.select(m,'1'),mutation)
            self.assertTrue(route.R.live_matches(e['pull_request'],route.select(e,'1')))
            e['pull_request']['body']=''; self.assertFalse(route.R.live_matches(e['pull_request'],{'source':'a'*40,'platform':'ios'}))

    def test_job_token_consumed_and_scope_required(self):
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':route.R.REPO,'GITHUB_EVENT_NAME':'pull_request',route.R.JOB_PR_TOKEN_ENV:'test-token'}
        self.assertEqual(route.metadata_token(env),'test-token')
        self.assertNotIn(route.R.JOB_PR_TOKEN_ENV,env)
        with self.assertRaises(SystemExit): route.metadata_token(env)
        with self.assertRaises(SystemExit): route.metadata_token({route.R.JOB_PR_TOKEN_ENV:'test-token'})

if __name__=='__main__': unittest.main()
