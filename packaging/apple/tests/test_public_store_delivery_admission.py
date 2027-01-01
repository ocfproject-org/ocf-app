# SPDX-License-Identifier: Apache-2.0
import copy,importlib.util,pathlib,unittest
P=pathlib.Path(__file__).resolve().parents[1]
s=importlib.util.spec_from_file_location('proof',P/'public-store-delivery-admission.py');m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
class DirectDelivery(unittest.TestCase):
    def context(self,platform='macos'):
        return {'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','OCF_APPLE_VERSION':'1.0','OCF_APPLE_PUBLIC_STORE_VERSION':'1.0','GITHUB_WORKFLOW_REF':m.REPO+'/.github/workflows/'+m.WORKFLOWS[platform]+'@refs/heads/main','OCF_APPROVED_WORKFLOW_SHA':'a'*40,'GITHUB_SHA':'a'*40,'OCF_REVIEWED_SHA':m.SOURCE,'OCF_APPLE_BUILD_NUMBER':m.BUILD,'GITHUB_RUN_ID':'1','OCF_PUBLIC_UPLOAD_REQUESTED':'true','OCF_PUBLIC_UPLOAD_ENABLED':'true','OCF_PUBLIC_COMPETING_UPLOAD_ENABLED':'false'}
    def test_exact_delivery_context_and_no_competing_or_private_upload(self):
        e=self.context();self.assertEqual(m.context('macos',e),'a'*40)
        for key,value in [('OCF_PUBLIC_UPLOAD_REQUESTED','false'),('OCF_PUBLIC_UPLOAD_REQUESTED',''),('OCF_PUBLIC_UPLOAD_ENABLED','false'),('OCF_PUBLIC_COMPETING_UPLOAD_ENABLED','true'),('OCF_APPLE_BUILD_NUMBER','363'),('GITHUB_RUN_ATTEMPT','2'),('GITHUB_REF_PROTECTED','false')]:
            with self.subTest(key=key,value=value),self.assertRaises(ValueError):m.context('macos',{**e,key:value})
        with self.assertRaises(ValueError):m.context('ios',e)
    def test_pending_proof_and_false_runtime(self):
        if m.MEDIA['ios'][1] is None:
            with self.assertRaisesRegex(ValueError,'pending'):m.evidence('ios',lambda p:self.fail('must not read absent evidence'))
        v={'schema':1,'source':m.SOURCE,'build':int(m.BUILD),'platform':'macos','run':str(m.MEDIA_RUN),'workflow_head':m.MEDIA_HEAD,'distributionAuthorized':False,'phases':{}}
        for phase in ('initial','cold'):
            v['phases'][phase]={'schema':1,'phase':phase,'platform':'macos',**{k:True for k in ('nativeDataRoot','sameBytes','independentLibraryReopen','nativePlaybackClock','completed')},'managedImport':phase=='initial','coldProcessReopen':phase=='cold','systemPicker':False,'recording':False,'physical':False}
        m.media_check(v,'macos')
        for key,val in [('nativePlaybackClock',False),('coldProcessReopen',False),('recording',True)]:
            x=copy.deepcopy(v);x['phases']['cold'][key]=val
            with self.assertRaises(ValueError):m.media_check(x,'macos')
    def test_public_gate_intact(self):
        root=P.parents[1]
        for f in ('production-readiness.py','mac-app-store-readiness.py'):
            self.assertIn('parser.exit(1,', (P/f).read_text())
        for workflow in m.WORKFLOWS.values():
            text=(root/'.github/workflows'/workflow).read_text()
            self.assertIn('public-store-delivery-admission.py',text)
            self.assertNotIn('public-store-signed-proof-admission.py',text)
            self.assertIn('public-store-upload-reservation.py reserve',text)
            self.assertNotIn('submit-for-review',text)
if __name__=='__main__':unittest.main()
