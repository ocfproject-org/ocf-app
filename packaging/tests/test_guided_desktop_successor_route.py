import copy
import importlib.util
from pathlib import Path
import unittest

_spec = importlib.util.spec_from_file_location('desktop_successor', Path(__file__).resolve().parents[1] / 'route-guided-desktop-successor.py')
M = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(M)
SHA = 'a' * 40

def event(platform='linux-app'):
    return {'action':'edited', 'number':601, 'repository':{'full_name':M.R.REPO},
            'changes':{'body':{'from':'No prior marker'}},
            'pull_request':{'number':601,'draft':True,'state':'open',
               'body':f'<!-- {M.R.MARKER} {platform}:{SHA} -->',
               'head':{'repo':{'full_name':M.R.REPO},'ref':M.R.BRANCH,'sha':SHA},
               'base':{'repo':{'full_name':M.R.REPO},'ref':'main'}}}

class DesktopSuccessor(unittest.TestCase):
    def test_exact_current_draft_only(self):
        for platform in M.PLATFORMS:
            e = event(platform)
            proof = M.select(e, '1')
            self.assertEqual(proof['platform'], platform)
            self.assertTrue(M.R.live_matches(e['pull_request'], proof))
            self.assertIsNone(M.select(e,'2'))
            e['pull_request']['draft'] = False
            self.assertIsNone(M.select(e,'1'))
        for platform in ('android','android-tv','ios','macos','android-migration-full','android-splits'):
            self.assertIsNone(M.select(event(platform),'1'))
        e=event(); e['number']=591; e['pull_request']['number']=591
        self.assertIsNone(M.select(e,'1'))
        e=event(); e['pull_request']['head']['ref']='supervisor/guided-visual-main-sanitized'
        self.assertIsNone(M.select(e,'1'))
    def test_separate_ordinary_review_draft_routes_package_only(self):
        for platform in ('linux-package',):
            e=event(platform);e['number']=634;e['pull_request']['number']=634;e['pull_request']['head']['ref']=M.Q.BRANCH
            selected=M.select(e,'1');self.assertEqual(selected['review_scope'],'ordinary-candidate-634');self.assertTrue(M.Q.live_matches(e['pull_request'],selected))
            self.assertFalse(M.R.live_matches(e['pull_request'],selected))
            self.assertIsNone(M.select(e,'2'))
            for key,value in [('draft',False),('state','closed')]:
                bad=copy.deepcopy(e);bad['pull_request'][key]=value;self.assertIsNone(M.select(bad,'1'))
            bad=copy.deepcopy(e);bad['pull_request']['head']['ref']=M.R.BRANCH;self.assertIsNone(M.select(bad,'1'))
            bad=copy.deepcopy(e);bad['pull_request']['head']['sha']='b'*40;self.assertIsNone(M.select(bad,'1'))
            bad=copy.deepcopy(e);bad['pull_request']['head']['repo']['full_name']='fork/x';self.assertIsNone(M.select(bad,'1'))
            bad=copy.deepcopy(e);bad['changes']['body']['from']=bad['pull_request']['body'];self.assertIsNone(M.select(bad,'1'))
        for p in ('windows-package','windows-sdk','linux-app','android','ios'):
            e=event(p);e['number']=634;e['pull_request']['number']=634;e['pull_request']['head']['ref']=M.Q.BRANCH;self.assertIsNone(M.select(e,'1'))

    def test_marker_revocation_and_duplicate(self):
        e=event(); selected=M.select(e,'1'); live=copy.deepcopy(e['pull_request']);live['body']='revoked'
        self.assertFalse(M.R.live_matches(live,selected))
        e['pull_request']['body']+='\n<!-- ocf-guided-native-proof: linux:'+SHA+' -->'
        self.assertIsNone(M.select(e,'1'))
    def test_workflow_exact_and_token_only_metadata(self):
        data=(Path(__file__).resolve().parents[2]/'.github/workflows/guided-desktop-native-proof.yml').read_text()
        self.assertIn('github.event.pull_request.number == 601',data)
        self.assertIn(M.R.BRANCH,data)
        self.assertIn('github.event.pull_request.number == 634',data)
        self.assertIn(M.Q.BRANCH,data)
        self.assertIn("needs.route.outputs.review_scope == 'ordinary-candidate-634'",data)
        self.assertIn('verify-held-ordinary-linux-review.py',data)
        self.assertIn('pull-requests: read',data)
        self.assertEqual(data.count('OCF_HELD_PR_READ_TOKEN: ${{ github.token }}'),8)
        for section in data.split('      - name: ')[1:]:
            if 'OCF_HELD_PR_READ_TOKEN:' in section:
                self.assertIn('route-guided-desktop-successor.py',section)
                self.assertNotIn('flutter build',section)
                self.assertNotIn('unshare --net',section)
                self.assertNotIn('verify-guided-webview2-sdk-signature.py',section)
        self.assertNotIn('contents: write',data)
        self.assertNotIn('pull_request_target',data)

    def test_token_exact_context_and_removed(self):
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':M.R.REPO,'GITHUB_EVENT_NAME':'pull_request',M.R.JOB_PR_TOKEN_ENV:'fake-token'}
        self.assertEqual(M.metadata_token(env),'fake-token'); self.assertNotIn(M.R.JOB_PR_TOKEN_ENV,env)
        for bad in ({},dict(env,GITHUB_REPOSITORY='fork/x'),dict(env,GITHUB_EVENT_NAME='push')):
            bad[M.R.JOB_PR_TOKEN_ENV]='fake-token'
            with self.assertRaises(SystemExit): M.metadata_token(bad)
if __name__=='__main__': unittest.main()
