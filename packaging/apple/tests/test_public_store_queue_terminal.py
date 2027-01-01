import importlib.util
from pathlib import Path
import unittest
p=Path(__file__).resolve().parents[1]/'public-store-queue-terminal.py';s=importlib.util.spec_from_file_location('terminal',p);m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
class TerminalTests(unittest.TestCase):
    def fixture(self):
        item={'platform':'IOS','source':'a'*40,'build':365}
        intent={'control':'b'*40};e={'item':item,'intent':intent,'dispatch':{'run_id':1}}
        provider={'platform':'IOS','version':'1.0','build':'365','eligible':True,'processing':'VALID','audience':'APP_STORE_ELIGIBLE','submission_authorized':False,'build_id':'actual-provider-id'}
        return provider,e
    def test_exact_actual_provider_receipt(self):
        p,e=self.fixture();v=m.receipt('IOS',p,'c'*64,e);self.assertEqual(v['package_sha256'],'c'*64);self.assertEqual(v['run_id'],1);self.assertEqual(v['event'],'VALID_ELIGIBLE');self.assertFalse(v['submission_authorized'])
    def test_wrong_provider_state_or_scope_never_terminal(self):
        for changes in ({'eligible':False},{'processing':'PROCESSING'},{'audience':'INTERNAL_ONLY'},{'build':'366'},{'platform':'MAC_OS'},{'submission_authorized':True}):
            with self.subTest(changes=changes):
                p,e=self.fixture();p.update(changes)
                with self.assertRaises(ValueError):m.receipt('IOS',p,'c'*64,e)
    def test_wrong_package_hash_rejected(self):
        p,e=self.fixture()
        with self.assertRaises(ValueError):m.receipt('IOS',p,'invalid',e)

    def test_actual_tv_receipt_is_not_an_iphone_receipt(self):
        p,e=self.fixture();p['platform']='TV_OS';e['item']['platform']='TV_OS'
        self.assertEqual(m.receipt('TV_OS',p,'d'*64,e)['platform'],'TV_OS')
        with self.assertRaises(ValueError):m.receipt('IOS',p,'d'*64,e)
