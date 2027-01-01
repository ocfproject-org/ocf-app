import importlib.util
from pathlib import Path
import unittest
p=Path(__file__).resolve().parents[1]/'ordinary-store-delivery-seams.py'
s=importlib.util.spec_from_file_location('r',p);m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
S='a'*40;C='b'*40
def c(n=370):return {'build':n,'source':S,'tag':f'v0.1.0-alpha.{n}','origin_run':100+n,'release_id':200+n}
def r(n,phase='intent'):return {'build':n,'phase':phase,'source':S,'release_run_id':100+n,'workflow_run_id':1000+n,'package':m.PLAY_PACKAGE,'track':'alpha'}
def args(**kw):return dict(verify_done=lambda *a:True,validate_prior=lambda *a:369,prove_not_sent=lambda _:False,
                           active_writer=False,original_artifact_verified=True)|kw
class Seam(unittest.TestCase):
    def test_play_existing_completed_and_same_reservation_never_repeat(self):
        entries={(370,'intent'):r(370),(370,'done'):r(370,'done')}
        self.assertEqual(m.classify_play(c(),S,entries,285,**args())['state'],'ALREADY_DELIVERED')
        entries.pop((370,'done'))
        self.assertEqual(m.classify_play(c(),S,entries,285,**args())['state'],'BLOCKED_UNRESOLVED_CONSUMED')
        self.assertEqual(m.classify_play(c(),S,entries,285,**args(prove_not_sent=lambda _:True))['state'],'BURNED_NOT_SENT')
        entries[(370,'intent')]['source']=C
        self.assertEqual(m.classify_play(c(),S,entries,285,**args())['state'],'BLOCKED_BUILD_IDENTITY_COLLISION')
    def test_play_overlap_higher_consumed_never_dispatch_lower(self):
        later={(372,'intent'):r(372)}
        result=m.classify_play(c(371),C,later,285,**args(prior_recovery_admitted=True))
        self.assertEqual(result['state'],'SUPERSEDED_BY_HIGHER_RESERVED_UNRESOLVED');self.assertEqual(result['consumed_build'],372)
        self.assertNotIn('request',result)
        result=m.classify_play(c(371),C,later,285,**args(prove_not_sent=lambda _:True))
        self.assertEqual(result['state'],'SUPERSEDED_BY_HIGHER_BURNED')
        later[(372,'done')]=r(372,'done')
        self.assertEqual(m.classify_play(c(371),C,later,285,**args())['state'],'SUPERSEDED_BY_HIGHER_DELIVERED')
        self.assertEqual(m.classify_play(c(371),C,{},285,**args(verified_provider_max=372))['state'],'SUPERSEDED_BY_HIGHER_PROVIDER_CODE')
    def test_play_exact_recovery_existing_writer_only(self):
        self.assertEqual(m.classify_play(c(),C,{},285,**args())['state'],'BLOCKED_OLDER_SOURCE_RECOVERY_REVIEW')
        self.assertEqual(m.classify_play(c(),C,{},285,**args(prior_recovery_admitted=True,original_artifact_verified=False))['state'],'BLOCKED_EXACT_ORIGINAL_AAB_EVIDENCE')
        self.assertEqual(m.classify_play(c(),S,{},285,**args(active_writer=True))['state'],'WAITING_EXISTING_PLAY_WRITER')
        out=m.classify_play(c(),C,{},285,**args(prior_recovery_admitted=True))
        self.assertEqual(out['request'],{'workflow':m.PLAY_WORKFLOW,'ref':'main','inputs':{'mode':'deliver','candidate_run_id':str(c()['origin_run'])}})
        def unresolved(*a):raise ValueError()
        self.assertEqual(m.classify_play(c(),S,{},285,**args(validate_prior=unresolved))['state'],'BLOCKED_PRIOR_IMMUTABLE_INTENT')
    def test_tv_fresh_actual_native_then_signed_only_not_eligible(self):
        d=dict(route_active=True,proof_active=False,signed_active=False,upload_active=False,
               verify_native=lambda *a:True,verify_signed=lambda *a:True,native_proof_state='ABSENT',signed_proof_state='ABSENT')
        p={'admitted':False}
        x=m.classify_tvos(c(),S,p,**d);self.assertEqual(x['state'],'WAITING_FRESH_TV_POLICY_NATIVE_PROOF');self.assertEqual(x['proof_request']['workflow'],m.TV_PROOF)
        self.assertEqual(m.classify_tvos(c(),C,p,**d)['state'],'BLOCKED_FRESH_TV_POLICY_OR_EXACT_CONTROL')
        for observed in ('UNKNOWN','COMPLETE','FAILED'):
            self.assertNotIn('proof_request',m.classify_tvos(c(),S,p,**(d|{'native_proof_state':observed})))
        p={'admitted':True,'candidate':{'source':S,'build':'370'}}
        self.assertEqual(m.classify_tvos(c(),S,p,**(d|{'verify_native':lambda *a:False}))['state'],'BLOCKED_EXACT_TV_NATIVE_PROFILE_PRIVACY_EVIDENCE')
        x=m.classify_tvos(c(),S,p,**d);self.assertEqual(x['proof_request']['inputs']['mode'],'proof')
        for observed in ('UNKNOWN','COMPLETE','FAILED'):
            self.assertNotIn('proof_request',m.classify_tvos(c(),S,p,**(d|{'signed_proof_state':observed})))
        p.update(upload_admitted=True,signed_proof={'source':S,'build':'370'})
        self.assertEqual(m.classify_tvos(c(),S,p,**(d|{'verify_signed':lambda *a:False}))['state'],'BLOCKED_EXACT_SIGNED_TV_PROOF')
        x=m.classify_tvos(c(),S,p,**d);self.assertEqual(x['request']['inputs']['mode'],'upload')
        self.assertNotIn('request',m.classify_tvos(c(371),S,p,**d))
        self.assertEqual(m.classify_tvos(c(),S,p,**(d|{'allocation_state':'BLOCKED_UNRESOLVED_CONSUMED'}))['state'],'BLOCKED_UNRESOLVED_CONSUMED')
    def test_original_release_aab_recovery_and_expiration(self):
        item=c();run=item['origin_run'];tag=item['tag'];name=f'ocf-android-unsigned-aab-{S}-{run}-1'
        jobs={'total_count':1,'jobs':[{'name':'Android unsigned aab signing input','run_id':run,'head_sha':S,'status':'completed','conclusion':'success','runner_name':'GitHub Actions'}]}
        artifact={'name':name,'id':999,'expired':False,'digest':'sha256:'+'d'*64,'size_in_bytes':100}
        data={'git/ref/tags/'+tag:{'ref':'refs/tags/'+tag,'object':{'type':'commit','sha':S}},
              f'actions/workflows/app-release-candidates.yml/runs?event=push&branch=main&head_sha={S}&status=success&per_page=100':
                {'total_count':1,'workflow_runs':[{'id':run,'head_sha':S,'run_attempt':1,'event':'push','head_branch':'main','conclusion':'success'}]},
              f'actions/runs/{run}/attempts/1/jobs?per_page=100':jobs,
              f'actions/runs/{run}/artifacts?per_page=100':{'total_count':1,'artifacts':[artifact]},
              'actions/artifacts/999':artifact|{'workflow_run':{'id':run,'head_sha':S}}}
        git=lambda *a:C+'\n'+S
        read=lambda path:data[path]
        result=m.recover_missing_play_origin(tag,C,read,git,lambda origin,control:item)
        self.assertEqual((result['artifact_id'],result['origin_run']),(999,run))
        artifact['expired']=True
        with self.assertRaises(ValueError):m.recover_missing_play_origin(tag,C,read,git,lambda origin,control:item)
        artifact['expired']=False;artifact['size_in_bytes']=300*1024*1024+1
        with self.assertRaises(ValueError):m.recover_missing_play_origin(tag,C,read,git,lambda origin,control:item)

    def test_platform_independence(self):
        rows=[{'store':'PLAY_ALPHA','build':370,'state':'BLOCKED_UNRESOLVED_CONSUMED'},
              {'store':'TV_OS','build':370,'state':'READY_EXISTING_TV_DELIVERY'}]
        self.assertEqual(m.next_store('TV_OS',rows)['state'],'READY_EXISTING_TV_DELIVERY')
