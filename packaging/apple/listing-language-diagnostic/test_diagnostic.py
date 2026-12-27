import copy
import importlib.util
from pathlib import Path
import unittest

spec=importlib.util.spec_from_file_location('diagnostic',Path(__file__).with_name('diagnostic.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)


def obs(status='success',ms=8,choice='english',error=None):
    return {'status':status,'elapsed_ms':ms,'choice':choice,'error_class':error}


def good():
    return {'schema':1,'diagnostic_only':True,'store_upload_allowed':False,'capture_count':0,
            'expected':'english','initial_selected':'english','initial_locale':'en','route_locale':'en',
            'initial_language_error':False,'initial_language_read_failed':False,'initial_ui_elapsed_ms':12,
            'initial_load':obs(),'final_load':obs(),'independent_persisted':obs(),
            'warning_visible':False,'modal_visible':False,'strict_initial_witness_passed':True,
            'production_locale_marker_verified':True}


def failure():
    t=good();t.update(initial_selected='device',initial_language_error=True,
                     initial_language_read_failed=True,strict_initial_witness_passed=False,
                     initial_ui_elapsed_ms=2001)
    return t


class DiagnosticTest(unittest.TestCase):
    def test_success_and_same_english_locale_fallback_are_distinct(self):
        self.assertEqual(m.classify(good()),'strict_witness_passed')
        t=failure();t['initial_load']=obs('pending',2001,None);t['final_load']=obs(ms=3040)
        self.assertEqual(m.classify(t),'read_completed_after_existing_two_second_deadline')
        t['strict_initial_witness_passed']=True
        with self.assertRaisesRegex(ValueError,'Strict witness result'):m.classify(t)

    def test_actual_exception_type_only_and_pending_are_not_success(self):
        t=failure();t['initial_load']=t['final_load']=obs('error',20,None,'FileSystemException')
        self.assertEqual(m.classify(t),'original_read_exception_observed')
        t['initial_load']=t['final_load']=obs('error',20,None,'FileSystemException /private/path')
        with self.assertRaisesRegex(ValueError,'Only bounded'):m.classify(t)
        t['initial_load']=obs('pending',2000,None);t['final_load']=obs('pending',12000,None)
        self.assertEqual(m.classify(t),'original_read_still_pending_after_bounded_observation')

    def test_inconsistent_original_read_cannot_be_reclassified(self):
        t=failure();t['final_load']=obs(ms=1)
        with self.assertRaisesRegex(ValueError,'backwards'):m.classify(t)
        t=failure();t['final_load']=obs(ms=99)
        with self.assertRaisesRegex(ValueError,'Terminal'):m.classify(t)

    def test_route_locale_and_diagnostic_only_scope_required(self):
        t=good();t['route_locale']='es'
        with self.assertRaisesRegex(ValueError,'Strict witness result'):m.classify(t)
        t=good();t['store_upload_allowed']=True
        with self.assertRaisesRegex(ValueError,'Invalid store_upload_allowed'):m.classify(t)
        t=good();t['capture_count']=1
        with self.assertRaisesRegex(ValueError,'Invalid capture_count'):m.classify(t)
        t=good();t['unexpected_contents']='private'
        with self.assertRaisesRegex(ValueError,'Unexpected observation fields'):m.classify(t)

    def test_protected_main_context_and_pinned_source(self):
        env={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.gate.REPOSITORY,'GITHUB_EVENT_NAME':'workflow_dispatch',
             'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_WORKFLOW_REF':f'{m.gate.REPOSITORY}/{m.WORKFLOW}@refs/heads/main',
             'RUNNER_OS':'macOS','SOURCE':m.gate.SOURCE,'BUILD':m.gate.BUILD,'SLOT':'ipad-13','GITHUB_SHA':'1'*40,'GITHUB_WORKFLOW_SHA':'1'*40}
        self.assertEqual(m.context(env,'native'),'1'*40)
        for key,value in [('GITHUB_REF','refs/heads/untrusted'),('SOURCE','2'*40),('SLOT','iphone-medium'),('GITHUB_REF_PROTECTED','false')]:
            with self.subTest(key=key),self.assertRaisesRegex(ValueError,key):m.context(dict(env,**{key:value}),'native')

if __name__=='__main__':unittest.main()
