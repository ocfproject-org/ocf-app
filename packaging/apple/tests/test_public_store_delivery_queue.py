import copy
import hashlib
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

p=Path(__file__).resolve().parents[1]/'public-store-delivery-queue.py'
spec=importlib.util.spec_from_file_location('queue',p);q=importlib.util.module_from_spec(spec);spec.loader.exec_module(q)
S='a'*40;C='b'*40;D='d'*64

class Store:
    def __init__(self):self.data={};self.allocated=False
    def upload_floor_clear(self,platform,build):return not self.allocated
    def refs(self,prefix):return {k:'f'*40 for k in self.data if k.startswith(prefix)}
    def get(self,ref):return copy.deepcopy(self.data.get(ref))
    def create(self,ref,value):
        if ref in self.data:
            if self.data[ref]!=value:raise ValueError('conflict')
            return False
        self.data[ref]=copy.deepcopy(value);return True

class API:
    def __init__(self):self.data={};self.sent=[];self.fail=False
    def read(self,path):
        if path=='git/ref/heads/main':return {'ref':'refs/heads/main','object':{'type':'commit','sha':C}}
        if '/runs?event=workflow_dispatch' in path:
            rows=[r for k,r in self.data.items() if k.startswith('actions/runs/') and '/jobs' not in k
                  and r.get('event')=='workflow_dispatch' and r.get('head_sha')==C and r.get('path','').split('@')[0].endswith(path.split('/')[2])]
            return {'total_count':len(rows),'workflow_runs':rows}
        return copy.deepcopy(self.data[path])
    def terminal_receipt(self,run):return copy.deepcopy(self.data.get(f"terminal/{run}"))
    def dispatch(self,req):
        self.sent.append(req)
        if self.fail:raise ValueError('unknown response')
        return {'workflow_run_id':100+len(self.sent)}
    def actual(self,item,intent,run):
        return {'id':run,'head_sha':C,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,
                'path':'.github/workflows/'+q.plan.PLATFORMS[item['platform']], 'display_title':q.title(item,intent),
                'repository':{'id':q.plan.REPO_ID},'head_repository':{'id':q.plan.REPO_ID},
                'status':'completed','conclusion':'success','actor':{'login':'github-actions[bot]','type':'Bot'}}

class Lifecycle(unittest.TestCase):
    def setUp(self):
        self.store=Store();self.api=API()
        self.policy={p:{'admitted':True,'exclusive_uploader':True,'marketing':'1.0','first_eligible_build_verified':True,'minimum_build':370,'authority_receipt_sha256':D,
                        'product_parity':{'qualified_source':S,'minimum_build':370,'receipt_sha256':D}} for p in q.plan.PLATFORMS}
    def item(self,p='IOS',n=370):
        return q.queue_item({'platform':p,'build':n,'tag':f'v0.1.0-alpha.{n}','source':S,
                            'origin_run':n+100,'release_id':n+200},self.policy)
    def queued(self,*items):
        for item in items:self.store.create(q.record_ref(item,'queued'),item)
    def prepare(self,item,worker=10):
        return q.next_intent(self.store,self.api,item,C,worker)
    def dispatched(self,item,worker=10):
        intent=self.prepare(item,worker)
        run=100+len(self.api.sent)+1
        self.api.data[f'actions/runs/{run}']=self.api.actual(item,intent,run)
        return intent,q.send(self.store,self.api,item,intent,C,worker)
    def terminal(self,item,intent,receipt):
        run=receipt['run_id']
        step='Validate with Apple and upload the verified IPA' if item['platform']=='IOS' else 'Validate and upload only the exact verified package'
        self.api.data[f'actions/runs/{run}/jobs?filter=latest&per_page=100']={'total_count':1,'jobs':[{'name':'candidate','status':'completed','conclusion':'success','run_id':run,'head_sha':C,'steps':[{'name':step,'status':'completed','conclusion':'success'}]}]}
        proof={'schema':1,'event':'VALID_ELIGIBLE','queue_sha256':q.digest(item),'intent_sha256':q.digest(intent),'run_id':run,
               'source':item['source'],'platform':item['platform'],'marketing':'1.0','build':item['build'],'processing':'VALID',
               'audience':'APP_STORE_ELIGIBLE','eligible':True,'submission_authorized':False,'build_id':'actual-123','package_sha256':D}
        q.record_terminal(self.store,self.api,item,proof,lambda *args:True)
        return proof

    def test_duplicate_workflow_run_and_exact_returned_id(self):
        item=self.item()
        raw={k:item[k] for k in ('platform','build','tag','source','origin_run','release_id')}
        self.assertEqual(q.enqueue(self.store,[raw],self.policy),[True])
        self.assertEqual(q.enqueue(self.store,[raw],self.policy),[False])
        intent,receipt=self.dispatched(item)
        self.assertEqual(receipt['run_id'],101)
        self.assertEqual(q.verify_downstream(self.store,self.api,item,intent,101),receipt)
        self.assertIsNone(self.prepare(item,11))
        with self.assertRaises(ValueError):q.send(self.store,self.api,item,intent,C,10)
        self.assertEqual(len(self.api.sent),1)
        self.assertEqual(self.api.sent[0]['inputs']['origin_release_run_id'],str(item['origin_run']))
        self.assertEqual(self.api.sent[0]['inputs']['delivery_queue_intent_sha256'],q.digest(intent))

    def test_cancellation_before_send_recover_but_not_fake_no_send(self):
        item=self.item();self.queued(item);intent=self.prepare(item)
        self.api.data['actions/runs/10']={'id':10,'head_sha':C,'head_branch':'main','run_attempt':1,'status':'completed',
            'path':q.WORKFLOW,'event':'workflow_run','repository':{'id':q.plan.REPO_ID},'head_repository':{'id':q.plan.REPO_ID}}
        self.api.data['actions/runs/10/jobs?filter=latest&per_page=100']={'total_count':1,'jobs':[{'name':'Dispatch IOS Store build','id':77,'head_sha':C,'run_id':10,'status':'completed','steps':[{'name':'Send exact queued Store workflow once','status':'completed','conclusion':'skipped'}]}]}
        q.prove_no_send(self.store,self.api,item,intent)
        fresh=self.prepare(item,11)
        self.assertEqual(fresh['attempt'],2)
        self.assertEqual(len(self.api.sent),0)
        self.api.data['actions/runs/10/jobs?filter=latest&per_page=100']['jobs'][0]['steps'][0]['conclusion']='failure'
        with self.assertRaises(ValueError):self.prepare(item,12)

    def test_ambiguous_dispatch_reconcile_read_only_and_other_platform(self):
        ios=self.item();mac=self.item('MAC_OS');self.queued(ios,mac)
        intent=self.prepare(ios);self.api.fail=True
        def unconfirmed(*args):raise ValueError('no exact returned run')
        with patch.object(q,'await_dispatch_receipt',side_effect=unconfirmed):
            with self.assertRaises(ValueError):q.send(self.store,self.api,ios,intent,C,10)
        self.assertIsNone(q.reconcile_dispatch(self.store,self.api,ios,intent))
        self.assertIsNone(self.prepare(ios,11))
        with self.assertRaises(ValueError):q.prove_no_send(self.store,self.api,ios,intent)
        self.assertEqual(len(self.api.sent),1)
        self.api.fail=False
        self.api.data['actions/runs/101']=self.api.actual(ios,intent,101)
        self.assertEqual(q.reconcile_dispatch(self.store,self.api,ios,intent)['run_id'],101)
        self.assertEqual(len(self.api.sent),1)
        self.assertEqual(q.select(self.store,self.api,'MAC_OS',[ios,mac]),(mac,'READY'))
        self.assertEqual(q.select(self.store,self.api,'IOS',[ios,mac]),(ios,'RECONCILE'))

    def test_ambiguous_accepted_post_resolves_without_second_send(self):
        item=self.item();self.queued(item);intent=self.prepare(item);self.api.fail=True
        # Simulate a response error after GitHub accepted the exact POST.
        self.api.data['actions/runs/101']=self.api.actual(item,intent,101)
        receipt=q.send(self.store,self.api,item,intent,C,10)
        self.assertEqual(receipt['run_id'],101)
        self.assertEqual(len(self.api.sent),1)
        self.assertEqual(q.verify_downstream(self.store,self.api,item,intent,101),receipt)

    def failed_before_reserve(self,item,intent,receipt):
        run=receipt['run_id'];self.api.data[f'actions/runs/{run}']['conclusion']='failure'
        base={'status':'completed','run_id':run,'head_sha':C,'run_attempt':1}
        step='Stage exact published production content without signing credentials' if item['platform']=='IOS' else 'Stage exact reviewed production content without signing credentials'
        jobs=[dict(base,name='production-payload',id=11,conclusion='failure',steps=[{'name':step,'status':'completed','conclusion':'failure'}]),dict(base,name='reserve-once',id=12,conclusion='skipped',steps=[],runner_name=None),dict(base,name='candidate',id=13,conclusion='skipped',steps=[],runner_name=None)]
        if item['platform']=='IOS':jobs.append(dict(base,name='authorization',id=10,conclusion='success'))
        self.api.data[f'actions/runs/{run}/jobs?filter=latest&per_page=100']={'total_count':len(jobs),'jobs':jobs}
        return jobs

    def test_exact_pre_reservation_failure_allows_one_fresh_attempt(self):
        item=self.item();self.queued(item);intent,receipt=self.dispatched(item);self.failed_before_reserve(item,intent,receipt)
        self.assertEqual(q.recover_head(self.store,self.api,'IOS',[item])['state'],'RECOVERED_PRE_RESERVATION_FAILURE')
        self.assertEqual(self.prepare(item,11)['attempt'],2)
        self.assertEqual(q.select(self.store,self.api,'IOS',[item]),(item,'RECONCILE'))
        # A later legitimate allocation cannot invalidate the historical
        # witness, but it must prevent creating a new attempt.
        self.store.allocated=True
        self.assertEqual(q.select(self.store,self.api,'IOS',[item]),(item,'RECONCILE'))
        self.assertIsNone(self.prepare(item,12))
        with self.assertRaises(ValueError):q.send(self.store,self.api,item,self.store.get(q.record_ref(item,'intent',2)),C,11)
        self.assertEqual(len(self.api.sent),1)

    def test_pre_reservation_failure_rejects_allocation_and_ambiguous_jobs(self):
        item=self.item('MAC_OS');self.queued(item);intent,receipt=self.dispatched(item);jobs=self.failed_before_reserve(item,intent,receipt)
        self.store.allocated=True
        self.assertEqual(q.recover_head(self.store,self.api,'MAC_OS',[item])['state'],'WAITING_TERMINAL_PROVIDER_EVIDENCE')
        self.store.allocated=False;jobs[1]['conclusion']='failure'
        self.assertEqual(q.recover_head(self.store,self.api,'MAC_OS',[item])['state'],'WAITING_TERMINAL_PROVIDER_EVIDENCE')
        self.assertIsNone(self.prepare(item,12))
        self.assertEqual(len(self.api.sent),1)

    def test_three_release_overlap_replay_lost_b_and_terminal_progress(self):
        a=self.item(n=370);b=self.item(n=371)|{'source':'e'*40};c=self.item(n=372)|{'source':'f'*40}
        self.queued(a);intent,receipt=self.dispatched(a)
        # A is running. B's workflow_run was queued but canceled before its
        # enqueue job; C arrives and persists. Recovery sees all published
        # originals and reconstructs B, rather than relying on GH concurrency.
        self.queued(c)
        # Actual production frozen-note marker, actual source/ref and exact
        # successful original workflow_run metadata for the missing B.
        from release_plan_receipt import PREFIX
        old=a['source'];source=b['source'];tag=b['tag']
        normal=f'# OCF App {tag[1:]}\n\n- B ordinary verified release\nSource: {source}\nPrevious release source: {old}\n'
        notes=hashlib.sha256(normal.encode()).hexdigest()
        body=normal+q.plan.history.ownership_marker(source)+'\n'+f'{PREFIX} {tag} {source} {old} {notes} {D} -->\n'
        self.api.data['releases?per_page=100&page=1']=[
            {'tag_name':x['tag'],'draft':False,'prerelease':True,'published_at':'yes'} for x in (a,b,c)]
        self.api.data['git/ref/tags/'+tag]={'ref':'refs/tags/'+tag,'object':{'type':'commit','sha':source}}
        origin=b['origin_run']
        run={'id':origin,'head_sha':source,'run_attempt':1,'event':'push','head_branch':'main','conclusion':'success',
             'status':'completed','path':q.plan.ORIGIN,'repository':{'id':q.plan.REPO_ID},'head_repository':{'id':q.plan.REPO_ID}}
        self.api.data[f'actions/workflows/app-release-candidates.yml/runs?event=push&branch=main&head_sha={source}&status=completed&per_page=100']={'total_count':1,'workflow_runs':[run]}
        self.api.data[f'actions/runs/{origin}']=run
        self.api.data[f'actions/runs/{origin}/attempts/1/jobs?per_page=100']={'total_count':len(q.plan.ORIGIN_REQUIRED_JOBS),'jobs':[
             {'name':name,'status':'completed','conclusion':'success','run_id':origin,'run_attempt':1,'head_sha':source}
             for name in q.plan.ORIGIN_REQUIRED_JOBS]}
        self.api.data['releases/tags/'+tag]={'id':b['release_id'],'tag_name':tag,'draft':False,'prerelease':True,'published_at':'yes','body':body}
        def git(*args):
            if args[0]=='rev-list':return (source+'\n'+old) if args[-1]==source else C+'\n'+c['source']+'\n'+source+'\n'+old
            if args[0]=='tag':return tag
            if args[0]=='cat-file' and args[-1]=='refs/tags/v0.1.0-alpha.370':return 'commit'
            if args[0]=='rev-parse' and args[-1]=='refs/tags/v0.1.0-alpha.370':return old
            raise AssertionError(args)
        result=q.catch_up(self.store,self.api,C,self.policy,{'IOS':True,'MAC_OS':False},git)
        self.assertEqual(result,[{'platform':'IOS','build':371,'state':'QUEUED'}])
        self.assertEqual(q.catch_up(self.store,self.api,C,self.policy,{'IOS':True,'MAC_OS':False},git),[])
        items=q.inventory(self.store,'IOS')
        self.assertEqual(q.select(self.store,self.api,'IOS',items),(a,'RECONCILE'))
        self.terminal(a,intent,receipt)
        self.assertEqual(q.select(self.store,self.api,'IOS',items,lambda *args:True),(b,'READY'))
        intent2,receipt2=self.dispatched(b,22)
        self.assertEqual(q.select(self.store,self.api,'IOS',items,lambda *args:True),(b,'RECONCILE'))
        self.terminal(b,intent2,receipt2)
        self.assertEqual(q.select(self.store,self.api,'IOS',items,lambda *args:True),(c,'READY'))
        self.assertEqual(len(self.api.sent),2)
        # The same terminal blob cannot advance anything without attestation.
        with self.assertRaises(ValueError):q.select(self.store,self.api,'IOS',items,lambda *args:False)

    def test_recovery_records_only_actual_attested_terminal(self):
        item=self.item();self.queued(item);intent,receipt=self.dispatched(item)
        self.assertEqual(q.recover_head(self.store,self.api,'IOS',[item])['state'],'WAITING_TERMINAL_PROVIDER_EVIDENCE')
        proof=self.terminal(item,intent,receipt)
        del self.store.data[q.record_ref(item,'terminal')]
        self.api.data['terminal/101']=proof
        with self.assertRaises(ValueError):q.recover_head(self.store,self.api,'IOS',[item],lambda *args:False)
        self.assertIsNone(self.store.get(q.record_ref(item,'terminal')))
        self.assertEqual(q.recover_head(self.store,self.api,'IOS',[item],lambda *args:True)['state'],'VALID_ELIGIBLE')
        self.assertEqual(q.recover_head(self.store,self.api,'IOS',[item],lambda *args:True)['state'],'EMPTY')

    def test_conflicting_platform_enqueue_does_not_block_other(self):
        ios=self.item();mac=self.item('MAC_OS')
        self.store.create(q.record_ref(ios,'queued'),ios|{'source':'c'*40})
        keys=('platform','build','tag','source','origin_run','release_id')
        result=q.enqueue_independent(self.store,[{k:item[k] for k in keys} for item in (ios,mac)],self.policy)
        self.assertEqual([r['state'] for r in result],['BLOCKED_IMMUTABLE_QUEUE','QUEUED'])
        self.assertEqual(self.store.get(q.record_ref(mac,'queued')),mac)

    def test_disabled_policy_and_context_reject(self):
        p=q.policy_file();self.assertEqual(set(p),{'IOS','MAC_OS','TV_OS'})
        item={'build':365,'source':S,'tag':'v0.1.0-alpha.365','origin_run':1,'release_id':2}
        self.assertEqual(q.plan.queued(item,p,{k:False for k in p},lambda *_:self.fail('disabled parity must not read ancestry')),[])
        self.assertEqual(q.plan.queued({**item,'build':364},p,{k:True for k in p},lambda *_:self.fail('held parity must not read ancestry')),[])
        self.assertTrue(all(v['first_eligible_build_verified'] and v['minimum_build']==365 for v in p.values()))
        # Activated and future reviewed anchors are separate from the upload
        # authority floor; the explicitly held TV route remains independent.
        self.assertIsNone(q.plan.parity_floor(p['TV_OS']))
        self.assertTrue(all(q.plan.parity_floor(p[k])==389 for k in ('IOS','MAC_OS')))
        self.assertEqual(q.plan.queued({**item,'build':379},p,{k:True for k in p},lambda *_:self.fail('deficient parity must not read ancestry')),[])
        with self.assertRaises(ValueError):q.context({'GITHUB_ACTIONS':'true'})

    def test_held_and_pre_parity_release_never_poison_later_eligible_queue(self):
        production=q.policy_file()
        # The explicitly held policy fixture cannot even read historical release inventory.
        held=copy.deepcopy(production)
        for row in held.values():row['product_parity']={k:None for k in row['product_parity']}
        self.assertEqual(q.catch_up(self.store,self.api,C,held,{k:True for k in held},
                                   lambda *_:self.fail('held parity must not read ancestry')),[])
        # Once the one-time real product parity anchor is reviewed, the old
        # deficient 379 origin lacks history proof but is below the floor. It
        # must never be read or block the independently eligible 380 build.
        policy=copy.deepcopy(self.policy)
        for p in policy.values():p['product_parity']={k:None for k in p['product_parity']}
        policy['IOS']['product_parity']={'qualified_source':S,'minimum_build':380,'receipt_sha256':D}
        self.api.data['releases?per_page=100&page=1']=[{'tag_name':f'v0.1.0-alpha.{i}','draft':False,'prerelease':True,'published_at':'yes'} for i in (379,380)]
        tag='v0.1.0-alpha.380';origin=380
        from release_plan_receipt import PREFIX
        old='e'*40
        normal=f'# OCF App {tag[1:]}\n\n- Qualified product\nSource: {S}\nPrevious release source: {old}\n'
        notes=hashlib.sha256(normal.encode()).hexdigest()
        body=normal+q.plan.history.ownership_marker(S)+'\n'+f'{PREFIX} {tag} {S} {old} {notes} {D} -->\n'
        self.api.data['git/ref/tags/'+tag]={'ref':'refs/tags/'+tag,'object':{'type':'commit','sha':S}}
        run={'id':origin,'head_sha':S,'run_attempt':1,'event':'push','head_branch':'main','status':'completed','conclusion':'failure',
             'path':q.plan.ORIGIN,'repository':{'id':q.plan.REPO_ID},'head_repository':{'id':q.plan.REPO_ID}}
        self.api.data[f'actions/runs/{origin}']=run
        self.api.data[f'actions/workflows/app-release-candidates.yml/runs?event=push&branch=main&head_sha={S}&status=completed&per_page=100']={'total_count':1,'workflow_runs':[run]}
        self.api.data[f'actions/runs/{origin}/attempts/1/jobs?per_page=100']={'total_count':len(q.plan.ORIGIN_REQUIRED_JOBS),'jobs':[{'name':name,'status':'completed','conclusion':'success','run_id':origin,'run_attempt':1,'head_sha':S} for name in q.plan.ORIGIN_REQUIRED_JOBS]}
        self.api.data['releases/tags/'+tag]={'id':22,'tag_name':tag,'draft':False,'prerelease':True,'published_at':'yes','body':body}
        def git(*args):
            if args[0]=='rev-list':return S+'\n'+old if args[-1]==S else C+'\n'+S+'\n'+old
            if args[0]=='tag':return tag
            if args[0]=='cat-file' and args[-1]=='refs/tags/v0.1.0-alpha.380':return 'commit'
            if args[0]=='rev-parse' and args[-1]=='refs/tags/v0.1.0-alpha.380':return S
            raise AssertionError(args)
        result=q.catch_up(self.store,self.api,C,policy,{k:True for k in policy},git)
        self.assertEqual(result,[{'platform':'IOS','build':380,'state':'QUEUED'}])
        self.assertEqual([item['build'] for item in q.inventory(self.store,'IOS')],[380])
        self.assertFalse(q.inventory(self.store,'MAC_OS'))
        self.assertFalse(q.inventory(self.store,'TV_OS'))
        self.assertFalse(self.api.sent)
