import hashlib
import importlib.util
from pathlib import Path
import unittest

p=Path(__file__).resolve().parents[1]/'public-store-delivery-plan.py'
s=importlib.util.spec_from_file_location('planner',p);m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
S='a'*40;C='b'*40;O='c'*40;D='d'*64
T='v0.1.0-alpha.370';RUN=123

def eligible(floor=365,anchor=S,parity_min=370):
    return {'admitted':True,'exclusive_uploader':True,'marketing':'1.0','first_eligible_build_verified':True,
            'minimum_build':floor,'authority_receipt_sha256':D,
            'product_parity':{'qualified_source':anchor,'minimum_build':parity_min,'receipt_sha256':D}}

class Plan(unittest.TestCase):
    def fixture(self):
        normal='# OCF App 0.1.0-alpha.370\n\n- Exact ordinary build\nSource: '+S+'\nPrevious release source: '+O+'\n'
        sha=hashlib.sha256(normal.encode()).hexdigest()
        # Use actual production marker helpers, not fabricated acceptance seam.
        marker=m.history.ownership_marker(S)
        from release_plan_receipt import PREFIX
        proof=f'{PREFIX} {T} {S} {O} {sha} {D} -->'
        body=normal+marker+'\n'+proof+'\n'
        run={'id':RUN,'path':m.ORIGIN,'repository':{'id':m.REPO_ID},'head_repository':{'id':m.REPO_ID},
             'head_branch':'main','event':'push','status':'completed','conclusion':'success','run_attempt':1,'head_sha':S}
        jobs=[{'name':name,'status':'completed','conclusion':'success','run_id':RUN,'run_attempt':1,'head_sha':S}
              for name in m.ORIGIN_REQUIRED_JOBS]
        data={f'actions/runs/{RUN}':run,f'actions/runs/{RUN}/attempts/1/jobs?per_page=100':{'total_count':len(jobs),'jobs':jobs},
              'git/ref/tags/'+T:{'ref':'refs/tags/'+T,'object':{'type':'commit','sha':S}},
              'releases/tags/'+T:{'id':22,'tag_name':T,'draft':False,'prerelease':True,'published_at':'yes','body':body}}
        def read(p):return data[p]
        def git(*a):
            if a[0]=='rev-list':return (S+'\n'+O) if a[-1]==S else C+'\n'+S+'\n'+O
            if a[0]=='tag':return T
            if a[0]=='cat-file' and a[-1] in ('refs/tags/v0.1.0-alpha.369','refs/tags/'+T):return 'commit'
            if a[0]=='rev-parse' and a[-1]=='refs/tags/v0.1.0-alpha.369':return O
            if a[0]=='rev-parse' and a[-1]=='refs/tags/'+T:return S
            raise AssertionError(a)
        return data,read,git
    def test_actual_origin_and_held_independent_platform(self):
        data,read,git=self.fixture()
        c=m.verified_origin(RUN,C,read,git)
        self.assertEqual(c,{'origin_run':RUN,'source':S,'tag':T,'build':370,'release_id':22})
        p={'IOS':eligible(floor=369),'MAC_OS':{'admitted':False}}
        rows=m.queued(c,p,{'IOS':True,'MAC_OS':True},git)
        self.assertEqual(len(rows),1);self.assertEqual(rows[0]['platform'],'IOS')
        self.assertEqual(m.dispatch_inputs('IOS',rows[0],C)['inputs']['origin_release_run_id'],str(RUN))
    def test_reject_fork_rerun_draft_tag_mismatch_and_bad_job(self):
        for path,changes in [(f'actions/runs/{RUN}',{'run_attempt':2}),(f'actions/runs/{RUN}',{'head_repository':{'id':999}}),
          ('releases/tags/'+T,{'draft':True}),('git/ref/tags/'+T,{'object':{'type':'commit','sha':O}}),
          (f'actions/runs/{RUN}/attempts/1/jobs?per_page=100',{'total_count':0})]:
            data,read,git=self.fixture();data[path].update(changes)
            with self.assertRaises(ValueError):m.verified_origin(RUN,C,read,git)
    def test_metadata_only_noop_and_queue_no_leapfrog(self):
        data,read,git=self.fixture()
        data[f'actions/runs/{RUN}/attempts/1/jobs?per_page=100']['jobs'][-1]['conclusion']='skipped'
        def metadata(*a):return '' if a[0]=='tag' else git(*a)
        self.assertIsNone(m.verified_origin(RUN,C,read,metadata))
        records=[{'platform':'IOS','build':370,'state':'UNKNOWN'},{'platform':'IOS','build':371,'state':'QUEUED'},
                 {'platform':'MAC_OS','build':371,'state':'QUEUED'}]
        self.assertIsNone(m.next_delivery('IOS',records));self.assertEqual(m.next_delivery('MAC_OS',records)['build'],371)
        records[0]['state']='BURNED_NOT_SENT';self.assertEqual(m.next_delivery('IOS',records)['build'],371)

    def test_three_independent_platforms_and_tv_input_contract(self):
        _,read,git=self.fixture();candidate=m.verified_origin(RUN,C,read,git)
        p={x:eligible() for x in m.PLATFORMS};rows=m.queued(candidate,p,{x:True for x in p},git)
        self.assertEqual({r['platform'] for r in rows},{'IOS','MAC_OS','TV_OS'})
        tv=next(r for r in rows if r['platform']=='TV_OS');dispatch=m.dispatch_inputs('TV_OS',tv,C)
        self.assertEqual(dispatch,{'workflow':'apple-tvos-store-autonomous.yml','ref':'main','inputs':{'reviewed_product_sha':S,'reviewed_workflow_sha':C,'build_number':'370','origin_release_run_id':str(RUN),'mode':'upload'}})
        self.assertIsNone(m.next_delivery('TV_OS',[{'platform':'TV_OS','build':370,'state':'UNKNOWN'}]))
        self.assertEqual(m.next_delivery('IOS',[{'platform':'IOS','build':370,'state':'QUEUED'}])['build'],370)

    def test_required_publication_chain_not_overall_unrelated_candidate_status(self):
        path=f'actions/runs/{RUN}/attempts/1/jobs?per_page=100'
        data,read,git=self.fixture()
        data[f'actions/runs/{RUN}']['conclusion']='failure'
        data[path]['jobs'].append({'name':'Android unsigned preview-armv7 signing input',
                                   'status':'completed','conclusion':'failure','run_id':RUN,'run_attempt':1,'head_sha':S})
        data[path]['total_count']+=1
        c=m.verified_origin(RUN,C,read,git)
        self.assertEqual(c['source'],S)
        # A failed/skipped/foreign or missing *required* job may never be
        # rescued by successful desktop release or other platform metadata.
        for name in m.ORIGIN_REQUIRED_JOBS:
            for changed in ({'conclusion':'skipped'},{'conclusion':'failure'},
                            {'status':'in_progress'},{'head_sha':O},{'run_attempt':2}):
                data,read,git=self.fixture()
                row=next(j for j in data[path]['jobs'] if j['name']==name)
                row.update(changed)
                with self.assertRaises(ValueError):m.verified_origin(RUN,C,read,git)
            data,read,git=self.fixture()
            data[path]['jobs']=[j for j in data[path]['jobs'] if j['name']!=name]
            data[path]['total_count']-=1
            with self.assertRaises(ValueError):m.verified_origin(RUN,C,read,git)
        data,read,git=self.fixture()
        data[f'actions/runs/{RUN}']['conclusion']='cancelled'
        with self.assertRaises(ValueError):m.verified_origin(RUN,C,read,git)

    def test_parity_hold_and_exact_independent_anchor(self):
        data,read,git=self.fixture();candidate=m.verified_origin(RUN,C,read,git)
        held=eligible();held['product_parity']={k:None for k in held['product_parity']}
        future=eligible(parity_min=371)
        unrelated=eligible(anchor='e'*40)
        p={'IOS':held,'MAC_OS':future,'TV_OS':unrelated}
        self.assertEqual(m.queued(candidate,p,{k:True for k in p},git),[])
        p['MAC_OS']=eligible(anchor=O,parity_min=369)
        self.assertEqual([r['platform'] for r in m.queued(candidate,p,{k:True for k in p},git)],['MAC_OS'])
        # Later protected release on the same real lineage: no per-build
        # activation or new review is needed.
        later={**candidate,'build':371}
        self.assertTrue(m.standing_eligible('MAC_OS',later,p,{'MAC_OS':True},git))
        self.assertFalse(m.standing_eligible('IOS',later,p,{'IOS':True},git))
        p['IOS']['product_parity']['qualified_source']=S
        with self.assertRaises(ValueError):m.standing_eligible('IOS',later,p,{'IOS':True},git)

    def test_actual_379_history_skip_regression(self):
        # Reproduce the real skipped-history conclusion from 53193046959
        # with a deliberately synthetic frozen-notes fixture. Actual live
        # replay independently rejected cc9e718b's published .379 origin.
        data,read,git=self.fixture()
        jobs=data[f'actions/runs/{RUN}/attempts/1/jobs?per_page=100']['jobs']
        next(j for j in jobs if j['name']==m.ORIGIN_REQUIRED_JOBS[-1])['conclusion']='skipped'
        with self.assertRaisesRegex(ValueError,'Confirm complete immutable published history'):
            m.verified_origin(RUN,C,read,git)
