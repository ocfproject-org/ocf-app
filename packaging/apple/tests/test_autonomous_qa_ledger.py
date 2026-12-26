import importlib.util
from pathlib import Path
import sys
import threading
import unittest

spec=importlib.util.spec_from_file_location('autonomous_qa_ledger', Path(__file__).resolve().parents[1]/'autonomous-qa-ledger.py')
ledger=importlib.util.module_from_spec(spec);sys.modules[spec.name]=ledger;spec.loader.exec_module(ledger)
D='a'*64;S='a'*40

class Store:
    def __init__(self,verified=True): self.lock=threading.Lock();self.last=None;self.verified=verified
    def verified_capabilities(self): return self.verified
    def head_digest(self): return self.last
    def create_if_absent(self,expected,row):
        with self.lock:
            if self.last!=expected:return False
            self.last=ledger.digest(row);return True

class LedgerTests(unittest.TestCase):
    def setUp(self):
        self.policy=ledger.Policy(ledger.Train('123','org.ocfproject.ocf','B4N594FPL6','IOS','0.1.0'),D,285,D,(),True,True,True)
        self.args=dict(source=S,workflow=S,run=1,build=286,audience='INTERNAL_ONLY',release_receipt=D,ci_receipt=D,known_server_builds=[],pending_state='BOTH_EXACT_SCOPE_MISMATCHES')
    def reserve(self,rows=None,**change):return ledger.prepare_reservation(self.policy, rows or [], **(self.args|change))
    def test_queue_delay_has_no_clock_but_requires_active_policy(self):
        self.assertEqual(self.reserve()['build'],286)
        from dataclasses import replace
        for field in ('exclusive','standing_active','storage_verified'):
            with self.assertRaises(ValueError):ledger.prepare_reservation(replace(self.policy,**{field:False}),[],**self.args)
    def test_duplicate_and_external_build_fail(self):
        for change in ({'build':285},{'known_server_builds':[286]},{'known_server_builds':[284]},{'known_server_builds':[285]},{'audience':'APP_STORE_ELIGIBLE'},{'pending_state':'HTTP500'}):
            with self.assertRaises(ValueError):self.reserve(**change)
    def test_intent_unknown_blocks_train_and_no_number_reuse(self):
        a=self.reserve();b=ledger.transition(self.policy,[a],'UPLOAD_INTENT');c=ledger.transition(self.policy,[a,b],'UNKNOWN',witness=D)
        with self.assertRaises(ValueError):self.reserve([a,b,c],build=287)
        d=ledger.transition(self.policy,[a,b,c],'BURNED_NOT_SENT',witness=D)
        with self.assertRaises(ValueError):self.reserve([a,b,c,d])
        self.assertEqual(self.reserve([a,b,c,d],build=287,run=2)['build'],287)
    def test_accepted_processing_blocks_next_and_does_not_reupload(self):
        a=self.reserve(); b=ledger.transition(self.policy,[a],'UPLOAD_INTENT'); c=ledger.transition(self.policy,[a,b],'ACCEPTED_PROCESSING',package=D,witness=D)
        with self.assertRaises(ValueError):self.reserve([a,b,c],build=287)
        with self.assertRaises(ValueError):ledger.transition(self.policy,[a,b,c],'PROCESSED',package='b'*64,witness=D)
        d=ledger.transition(self.policy,[a,b,c],'PROCESSED',package=D,witness=D,writer_workflow='b'*40,writer_run=2)
        self.assertEqual(self.reserve([a,b,c,d],build=287,run=3,known_server_builds=[286])['build'],287)
    def test_processed_requires_package_and_server_match(self):
        a=self.reserve();b=ledger.transition(self.policy,[a],'UPLOAD_INTENT')
        with self.assertRaises(ValueError):ledger.transition(self.policy,[a,b],'PROCESSED',witness=D)
        c=ledger.transition(self.policy,[a,b],'PROCESSED',package=D,witness=D)
        self.assertEqual(self.reserve([a,b,c],build=287,run=2,known_server_builds=[286])['build'],287)
        with self.assertRaises(ValueError):self.reserve([a,b,c],build=288,known_server_builds=[287])
    def test_mutation_missing_chain_rerun_and_wrong_train(self):
        a=self.reserve();b=ledger.transition(self.policy,[a],'BURNED_NOT_SENT',witness=D)
        for rows in ([dict(a,attempt=2)],[dict(a,train='b'*64)],[b],[a,dict(b,source='b'*40)],[dict(a,run=2),b]):
            with self.assertRaises(ValueError):ledger.validate_history(self.policy,rows)
    def test_actual_local_git_cas_and_no_rewrite(self):
        import importlib.util, subprocess, tempfile
        spec=importlib.util.spec_from_file_location('gitfixture',Path(__file__).resolve().parents[1]/'autonomous-qa-git-fixture.py')
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as directory:
            subprocess.run(['git','init','--bare',directory],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
            row=self.reserve();barrier=threading.Barrier(2);results=[]
            def worker(run):
                store=module.LocalGitFixture(directory,self.policy.train.key())
                barrier.wait()
                try:ledger.compare_and_append(store,None,dict(row,run=run,writer_run=run));results.append('won')
                except ValueError:results.append('lost')
            threads=[threading.Thread(target=worker,args=(i,)) for i in (1,2)]
            for thread in threads:thread.start()
            for thread in threads:thread.join()
            self.assertCountEqual(results,['won','lost'])
            store=module.LocalGitFixture(directory,self.policy.train.key());records=store.rows();self.assertEqual(len(records),1)
            self.assertFalse(store.create_if_absent(None,dict(row,run=3)))
            nextrow=ledger.transition(self.policy,records,'BURNED_NOT_SENT',witness=D)
            ledger.compare_and_append(store,store.head_digest(),nextrow)
            self.assertEqual(len(store.rows()),2)
            ledger.validate_history(self.policy,store.rows())

    def test_atomic_single_winner(self):
        store=Store();row=self.reserve();results=[];barrier=threading.Barrier(2)
        def worker():
            barrier.wait()
            try:ledger.compare_and_append(store,None,row);results.append('won')
            except ValueError:results.append('lost')
        workers=[threading.Thread(target=worker) for _ in range(2)]
        for t in workers:t.start()
        for t in workers:t.join()
        self.assertCountEqual(results,['won','lost'])
        with self.assertRaises(ValueError):ledger.compare_and_append(Store(False),None,row)

if __name__=='__main__':unittest.main()
