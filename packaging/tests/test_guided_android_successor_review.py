# SPDX-License-Identifier: Apache-2.0
"""Exact scoped successor controls; no provider mutation or signing."""
import copy,io,json,tempfile,unittest,sys
from zipfile import ZipFile
from pathlib import Path
from unittest.mock import patch
from test_guided_android_release_policy import P,raw,write,commit
import test_guided_android_alpha_pending_policy as pending

class SuccessorReview(unittest.TestCase):
    def setup_fixture(self, root):
        _,base,abi=pending.PendingPolicy().fixture(root)
        for name in P.SUCCESSOR_PRODUCT_PATHS:write(root,name,b'exact reviewed patch\n')
        product=commit(root,'reviewed TV focus product source')
        for name in P.SUCCESSOR_CONTROL_PATHS:write(root,name,b'exact review control\n')
        control=commit(root,'source-only controls')
        r={'schema':1,'scope':P.sequence.SCOPE,'base':base,'reviewed_product':product,'product_changes':P.changed_bytes(root,base,product),'control_changes':P.changed_bytes(root,product,control),'ci':{'ui':101,'docs':102}}
        write(root,P.SUCCESSOR,raw(r));source=commit(root,'exact successor review')
        return base,product,source,abi,r

    def test_exact_successor_retains_pending_and_original_receipts(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);base,product,source,abi,r=self.setup_fixture(root)
            with patch.dict(sys.modules,{'android_release_abi':abi}):
                mode,marker,records=P.selected(root,source)
                self.assertEqual(mode,P.PENDING);self.assertEqual(marker,P.blob(root,base,P.MARKER));self.assertEqual(records['successor'],r)
                self.assertRaises(ValueError,P.selected,root,product)
                self.assertNotIn('play_runtime',records)
                write(root,'lib/unreviewed.dart',b'new code');bad=commit(root,'unreviewed source');self.assertRaises(ValueError,P.selected,root,bad)

    def test_changed_product_or_control_review_refused(self):
        for field in ('product_changes','control_changes'):
            with tempfile.TemporaryDirectory() as d:
                root=Path(d);base,product,source,abi,r=self.setup_fixture(root)
                r[field][next(iter(r[field]))]['after']='0'*64;write(root,P.SUCCESSOR,raw(r));bad=commit(root,'wrong hash')
                with patch.dict(sys.modules,{'android_release_abi':abi}):self.assertRaises(ValueError,P.selected,root,bad)

    def test_live_exact_ci_requires_both_completed_successful_jobs(self):
        source='a'*40;r={'successor':{'reviewed_product':source,'ci':{'ui':101,'docs':102}}}; rows={}
        for run,path,names in [(101,'.github/workflows/app-ui-regression.yml',['Flutter analysis and Linux widget regression','Measured Visualizer regressions']),(102,'.github/workflows/app-feature-docs.yml',['Check feature documentation and screenshot links'])]:
            prefix=f'actions/runs/{run}/attempts/1'; rows[prefix]={'id':run,'run_attempt':1,'path':path,'event':'push','head_branch':'main','head_sha':source,'status':'completed','conclusion':'success','repository':{'full_name':P.REPO},'head_repository':{'full_name':P.REPO}}
            rows[prefix+'/jobs?per_page=100']={'total_count':len(names),'jobs':[{'name':n,'run_id':run,'run_attempt':1,'head_sha':source,'status':'completed','conclusion':'success'} for n in names]}
        P.verify_successor_ci(r,lambda k:rows[k]);P.verify_successor_ci({},lambda k: self.fail('historical proof should not fetch successor CI'))
        for change in ('in_progress','wrong_sha','incomplete_jobs','failed_job'):
            bad=copy.deepcopy(rows);prefix='actions/runs/101/attempts/1';jobs=bad[prefix+'/jobs?per_page=100']
            if change=='in_progress':bad[prefix]['status']='in_progress'
            if change=='wrong_sha':bad[prefix]['head_sha']='b'*40
            if change=='incomplete_jobs':jobs['jobs'].pop()
            if change=='failed_job':jobs['jobs'][0]['conclusion']='failure'
            self.assertRaises(ValueError,P.verify_successor_ci,r,lambda k:bad[k])

class RollingReview(unittest.TestCase):
    def setup_rolling(self,root):
        _,_,base,abi,_=SuccessorReview().setup_fixture(root)
        write(root,'lib/guided_tv_remote.dart',b'exact TV product fix')
        product=commit(root,'normal reviewed TV fix')
        proof={'kind':'android-tv-emulator','pr':612,'source':'a'*40,'path':P.ROLLING_RUNTIME_PREFIX+'612.json'}
        witness={'source':proof['source'],'apk_sha256':'b'*64,'target':'disposable isolated x86_64 Android TV emulator, not physical hardware','observed':['actual test '+str(x) for x in range(6)],'screenshot_sha256':{str(x):'c'*64 for x in range(6)},'at':'2027-01-01T19:00:00+00:00'}
        evidence=raw(witness);proof['sha256']=P.sha(evidence)
        write(root,proof['path'],evidence)
        write(root,P.ROLLING_POLICY,b'scoped implementation')
        write(root,P.ROLLING_TEST,b'scoped tests')
        control=commit(root,'exact review control')
        r={'schema':2,'scope':P.sequence.SCOPE,'base':base,'reviewed_product':product,
           'product_changes':P.changed_bytes(root,base,product),'control_changes':P.changed_bytes(root,product,control),
           'ci':{'ui':201,'docs':202},'runtime':proof}
        write(root,P.ROLLING,raw(r));anchor=commit(root,'rolling receipt')
        return base,product,anchor,abi,r

    def test_rolling_preserves_prior_activation_and_admits_only_scoped_routine_descendant(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);base,product,anchor,abi,r=self.setup_rolling(root)
            with patch.dict(sys.modules,{'android_release_abi':abi}):
                mode,marker,records=P.selected(root,anchor)
                self.assertEqual(mode,P.PENDING);self.assertEqual(marker,P.blob(root,base,P.MARKER))
                self.assertIn('successor',records);self.assertEqual(records['rolling_reviews'],[r])
                write(root,'CHANGELOG.md',b'editorial');routine=commit(root,'routine protected editorial')
                self.assertEqual(P.selected(root,routine)[2]['rolling_current'],routine)
                write(root,'lib/unreviewed.dart',b'ordinary feature');ordinary=commit(root,'ordinary application change')
                self.assertEqual(P.selected(root,ordinary)[2]['rolling_native'],ordinary)
                write(root,'CHANGELOG.md',b'new editorial');docs=commit(root,'editorial after native')
                self.assertEqual(P.selected(root,docs)[2]['rolling_native'],ordinary)
                write(root,'lib/focus_journey.dart',b'held change');bad=commit(root,'unreviewed held application change')
                self.assertRaisesRegex(ValueError,'independently reviewed',P.selected,root,bad)

    def test_rolling_wrong_runtime_digest_and_unreviewed_control_rejected(self):
        for case in ('runtime','control','product'):
            with tempfile.TemporaryDirectory() as d:
                root=Path(d);base,product,anchor,abi,r=self.setup_rolling(root)
                if case=='runtime':r['runtime']['sha256']='d'*64
                elif case=='control':r['control_changes'][next(iter(r['control_changes']))]['after']='d'*64
                else:r['product_changes'][next(iter(r['product_changes']))]['after']='d'*64
                write(root,P.ROLLING,raw(r));bad=commit(root,'tampered receipt')
                with patch.dict(sys.modules,{'android_release_abi':abi}):
                    self.assertRaises(ValueError,P.selected,root,bad)

    def test_rolling_automatic_exact_main_ci_live_inventory(self):
        source='a'*40;rows={}
        for i,(kind,(path,names)) in enumerate(P.SUCCESSOR_WORKFLOWS.items(),301):
            prefix=f'actions/runs/{i}/attempts/1'
            row={'id':i,'run_attempt':1,'path':path,'event':'push','head_branch':'main','head_sha':source,'status':'completed','conclusion':'success','repository':{'full_name':P.REPO},'head_repository':{'full_name':P.REPO}}
            rows[prefix]=row
            rows[prefix+'/jobs?per_page=100']={'total_count':len(names),'jobs':[{'name':n,'run_id':i,'run_attempt':1,'head_sha':source,'status':'completed','conclusion':'success'} for n in names]}
            rows[f'actions/workflows/{Path(path).name}/runs?branch=main&event=push&head_sha={source}&per_page=100']={'total_count':1,'workflow_runs':[row]}
        self.assertEqual(P.observe_rolling_ci(source,lambda k:rows[k]),{'ui':301,'docs':302})
        key=f'actions/workflows/app-ui-regression.yml/runs?branch=main&event=push&head_sha={source}&per_page=100'
        bad=copy.deepcopy(rows);bad[key]['workflow_runs'][0]['head_sha']='b'*40
        self.assertRaises(ValueError,P.observe_rolling_ci,source,lambda k:bad[k])
        bad=copy.deepcopy(rows);bad[key]['workflow_runs'][0].update(status='in_progress',conclusion=None)
        self.assertIsNone(P.observe_rolling_ci(source,lambda k:bad[k]))
        bad=copy.deepcopy(rows);bad[key]['total_count']=2
        self.assertRaises(ValueError,P.observe_rolling_ci,source,lambda k:bad[k])

    def test_normal_native_actual_archive_and_exact_source(self):
        source='a'*40
        stream=io.BytesIO()
        with ZipFile(stream,'w') as z:
            z.writestr('package-receipt.txt','Exact source '+source+'\n')
            z.writestr('runtime-receipt.txt','Actual installed disposable API35 x64 Android. Native WebView phase pixel delta 2.000. Self-paced visual phase binding and synthetic three-lane shared audio clock tested; fixture only.')
        binary=stream.getvalue()
        metadata={'id':302,'size_in_bytes':len(binary),'digest':'sha256:'+P.sha(binary)}
        P.verify_normal_native_archive(source,metadata,lambda _:binary)
        self.assertRaises(ValueError,P.verify_normal_native_archive,'b'*40,metadata,lambda _:binary)
        self.assertRaises(ValueError,P.verify_normal_native_archive,source,metadata,lambda _:binary+b'changed')

    def test_ordinary_native_requires_exact_successful_hosted_job(self):
        source='a'*40
        route=f'actions/workflows/guided-android-runtime-qualification.yml/runs?branch=main&event=push&head_sha={source}&per_page=100'
        info={'id':301,'run_attempt':1,'path':P.HOST_WORKFLOW,'event':'push','head_branch':'main','head_sha':source,'status':'completed','conclusion':'success','repository':{'full_name':P.REPO},'head_repository':{'full_name':P.REPO}}
        job={'name':'runtime-qa','run_id':301,'run_attempt':1,'head_sha':source,'status':'completed','conclusion':'success'}
        artifact={'id':302,'name':P.HOST_ARTIFACT,'expired':False,'workflow_run':{'id':301,'head_sha':source},'digest':'sha256:'+'b'*64,'size_in_bytes':123}
        inventory={'total_count':1,'artifacts':[artifact]}
        rows={route:{'total_count':1,'workflow_runs':[info]},'actions/runs/301/attempts/1/jobs?per_page=100':{'total_count':1,'jobs':[job]},'actions/runs/301/artifacts?per_page=100':inventory,'actions/artifacts/302':artifact}
        self.assertEqual(P.observe_normal_native(source,lambda k:rows[k]),artifact)
        for key,value in [('head_sha','c'*40),('conclusion','skipped')]:
            bad=copy.deepcopy(rows);bad['actions/runs/301/attempts/1/jobs?per_page=100']['jobs'][0][key]=value
            self.assertRaises(ValueError,P.observe_normal_native,source,lambda k:bad[k])
        self.assertRaisesRegex(ValueError,'incomplete',P.verify_successor_ci,{'rolling_native':source},lambda k:{'total_count':0,'workflow_runs':[]})

class SourcesReview(unittest.TestCase):
    def fixture(self,root):
        _,_,base,abi,_=RollingReview().setup_rolling(root)
        write(root,'lib/audio_sources/browse_session.dart',b'reviewed source integration')
        product=commit(root,'reviewed Sources feature')
        receipt={'schema':1,'scope':'guided-android-ordinary-sources-candidate','base':base,'pr':623,'reviewed_feature':product,'expected_platforms':['github-preview:arm64'],'changes_sha256':P.sources_change_digest(P.changed_bytes(root,base,product))}
        write(root,P.SOURCES_BOOTSTRAP,raw(receipt))
        anchor=commit(root,'exact Sources bootstrap')
        return anchor,abi,receipt
    def test_normal_sources_requires_exact_gate_and_keeps_original(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);anchor,abi,r=self.fixture(root)
            with patch.dict(sys.modules,{'android_release_abi':abi}):
                mode,_,records=P.selected(root,anchor)
                self.assertEqual(mode,P.PENDING)
                self.assertEqual(records['rolling_native'],anchor)
                self.assertEqual(records['sources_review']['anchor'],anchor)
                self.assertIn('rolling_reviews',records)
                write(root,'lib/audio_sources/provider.dart',b'ordinary source fix')
                changed=commit(root,'ordinary Sources change')
                self.assertEqual(P.selected(root,changed)[2]['rolling_native'],changed)
                write(root,'CHANGELOG.md',b'notes')
                docs=commit(root,'normal docs')
                self.assertEqual(P.selected(root,docs)[2]['rolling_native'],changed)
                write(root,'packaging/audio-sources/build-mega-android-arm64.sh',b'unreviewed build route')
                bad=commit(root,'unreviewed SDK control')
                self.assertRaises(ValueError,P.selected,root,bad)
    def test_exact_multi_abi_successor_preserves_original_arm64_review(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);anchor,abi,r=self.fixture(root)
            write(root,'lib/audio_sources/provider.dart',b'new reviewed ABI set')
            feature=commit(root,'reviewed Sources ABI feature')
            next_receipt={'schema':1,'scope':r['scope'],'base':anchor,'pr':624,
                'reviewed_feature':feature,'expected_platforms':P.SOURCES_ALL,
                'changes_sha256':P.sources_change_digest(P.changed_bytes(root,anchor,feature))}
            write(root,P.SOURCES_BOOTSTRAP,raw(next_receipt))
            successor=commit(root,'reviewed exact all-ABI Sources successor')
            with patch.dict(sys.modules,{'android_release_abi':abi}):
                mode,_,records=P.selected(root,successor)
                self.assertEqual(mode,P.PENDING)
                self.assertEqual([v['pr'] for v in records['sources_reviews']],[623,624])
                self.assertEqual(records['sources_review']['expected_platforms'],P.SOURCES_ALL)
                self.assertEqual(records['sources_review']['anchor'],successor)
            next_receipt['expected_platforms']=['github-preview:arm64','play:x64']
            write(root,P.SOURCES_BOOTSTRAP,raw(next_receipt))
            bad=commit(root,'partial ABI promotion')
            with patch.dict(sys.modules,{'android_release_abi':abi}):
                self.assertRaises(ValueError,P.selected,root,bad)

    def test_only_exact_byte_identical_source_set_moves_in_reviewed_abi_successor(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);anchor,abi,r=self.fixture(root)
            src,dst=next(iter(P.SOURCES_RELOCATIONS.items()))
            write(root,src,b'existing Sources channel')
            old=commit(root,'synthetic Sources channel')
            write(root,dst,b'existing Sources channel');(root/src).unlink()
            moved=commit(root,'exact source set relocation')
            self.assertRaises(ValueError,P.changed_bytes,root,old,moved)
            changes=P.changed_bytes(root,old,moved,allow_sources_relocations=True)
            self.assertEqual(changes[src],{'before':P.sha(b'existing Sources channel'),'after':None})
            self.assertEqual(changes[dst],{'before':None,'after':P.sha(b'existing Sources channel')})
            write(root,dst,b'changed source');bad=commit(root,'different destination bytes')
            self.assertRaises(ValueError,P.changed_bytes,root,old,bad,allow_sources_relocations=True)
            write(root,dst,b'existing Sources channel');write(root,'unrelated',b'keep me')
            base2=commit(root,'unrelated file exists');(root/'unrelated').unlink();bad2=commit(root,'unrelated deletion')
            self.assertRaises(ValueError,P.changed_bytes,root,base2,bad2,allow_sources_relocations=True)

    def test_multi_abi_package_requires_exact_all_sdk_members(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);apk=root/'candidate.apk'
            with ZipFile(apk,'w') as z:
                z.writestr('lib/arm64-v8a/libmega.so','fixture')
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,P.SOURCES_ALL,'github-preview','x64')
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,P.SOURCES_ALL,'play',None)
            with ZipFile(apk,'w') as z:
                z.writestr('base/lib/arm64-v8a/libmega.so','fixture')
                z.writestr('base/lib/x86_64/libmega.so','fixture')
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,P.SOURCES_ALL,'play',None)

    def test_tampered_sources_review_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);anchor,abi,r=self.fixture(root)
            r['changes_sha256']='0'*64;write(root,P.SOURCES_BOOTSTRAP,raw(r))
            bad=commit(root,'tampered exact Sources bootstrap')
            with patch.dict(sys.modules,{'android_release_abi':abi}):self.assertRaises(ValueError,P.selected,root,bad)
    def test_actual_ordinary_merge_topology_provider_readback(self):
        # GitHub may use a merge commit or squash; actual merge first parent and
        # actual reviewed head tree, not a pre-authored merged SHA, are authority.
        base='a'*40;old='b'*40;head='c'*40;anchor='d'*40;tree='e'*40
        r={'pr':623,'anchor':anchor,'base':base,'tree':tree,'reviewed_feature':old}
        repo={'full_name':P.REPO}
        rows={'pulls/623':{'merged':True,'merge_commit_sha':anchor,'base':{'ref':'main','repo':repo},'head':{'repo':repo,'sha':head}},
            f'git/commits/{head}':{'sha':head,'tree':{'sha':tree}},
            f'git/commits/{anchor}':{'sha':anchor,'tree':{'sha':tree},'parents':[{'sha':base},{'sha':head}]},
            f'compare/{old}...{head}':{'status':'ahead','merge_base_commit':{'sha':old}}}
        P.verify_sources_merge(r,lambda key:rows[key])
        rows[f'git/commits/{anchor}']['parents']=[{'sha':base}]
        P.verify_sources_merge(r,lambda key:rows[key])
        for key,field,value in [(f'git/commits/{anchor}','parents',[{'sha':old}]),(f'git/commits/{head}','tree',{'sha':old}),(f'compare/{old}...{head}','status','diverged'),('pulls/623','merge_commit_sha',old)]:
            tampered=copy.deepcopy(rows);tampered[key][field]=value
            self.assertRaises(ValueError,P.verify_sources_merge,r,lambda k:tampered[k])
    def test_required_sources_package_and_unsupported_abi(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);apk=root/'candidate.apk'
            with ZipFile(apk,'w') as z:z.writestr('lib/arm64-v8a/libocf_engine.so','fixture')
            self.assertIsNone(P.verify_sources_package(root,apk,True,'github-preview','armv7'))
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,True,'github-preview','arm64')
            with ZipFile(apk,'a') as z:z.writestr('lib/arm64-v8a/libmega.so','unverified fixture')
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,True,'github-preview','x64')
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,True,'play',None)
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,True,'github-preview','arm64')

class ExactSdkRepairReview(unittest.TestCase):
    """Synthetic future control/repair topology; no active receipt or provider mutation."""
    def setUp(self):
        self.control='a'*40;self.head='b'*40;self.anchor='c'*40;self.tree='d'*40
        self.control_delta={p:{'before':'a'*64,'after':'b'*64} for p in P.REPAIR_CONTROL_PATHS}
        self.r={'schema':1,'scope':P.REPAIR_SCOPE,'prior_anchor':P.REPAIR_PRIOR,
                'apple_control_merge':P.REPAIR_APPLE,'repair_pr':P.REPAIR_PR,
                'reviewed_feature':P.REPAIR_FEATURE,'expected_platforms':list(P.SOURCES_ALL),
                'apple_delta_sha256':P.REPAIR_APPLE_DELTA,'repair_delta_sha256':P.REPAIR_FEATURE_DELTA,
                'reviewed_control':self.control,'control_delta_sha256':P.sources_change_digest(self.control_delta)}
        self.old={'sources_review':{'anchor':P.REPAIR_PRIOR,'expected_platforms':list(P.SOURCES_ALL)},
                  'sources_reviews':[{'prior':'untouched'}],'old_proof':'retained'}

    def test_actual_known_graph_and_inactive_control_still_refused(self):
        # The normal checkout includes the exact already reviewed historical
        # Git objects. An unmerged feature without its new receipt stays held.
        P.verify_repair_known_graph(P.ROOT)
        old=P.selected(P.ROOT,P.REPAIR_PRIOR)[2]
        self.assertEqual(old['sources_review']['expected_platforms'],P.SOURCES_ALL)
        self.assertIsNone(P.blob(P.ROOT,P.REPAIR_FEATURE,P.SOURCES_REPAIR))
        self.assertRaisesRegex(ValueError,'independently reviewed',P.selected,P.ROOT,P.REPAIR_FEATURE)

    def test_known_graph_rejects_altered_historical_or_sdk_bytes(self):
        original=P.changed_bytes
        for target in (P.REPAIR_PRIOR,P.REPAIR_APPLE):
            def tampered(repo,base,head):
                d=original(repo,base,head)
                if base==target:d[next(iter(d))]['after']='f'*64
                return d
            with self.subTest(target=target),patch.object(P,'changed_bytes',tampered):
                self.assertRaises(ValueError,P.verify_repair_known_graph,P.ROOT)

    def test_wrong_pr_anchor_scope_feature_or_digest_rejected(self):
        self.assertEqual(P.repair_receipt(raw(self.r)),self.r)
        for field,value in (('repair_pr',636),('prior_anchor','0'*40),
            ('apple_control_merge','0'*40),('reviewed_feature','1'*40),
            ('scope','ordinary'),('expected_platforms',P.SOURCES_ARM64),
            ('expected_platforms',P.SOURCES_ALL+['other:arm64']),
            ('apple_delta_sha256','1'*64),('repair_delta_sha256','2'*64),
            ('reviewed_control','invalid'),('control_delta_sha256','0'*64)):
            with self.subTest(field=field):
                bad=copy.deepcopy(self.r);bad[field]=value
                self.assertRaises(ValueError,P.repair_receipt,raw(bad))

    def inspect(self,r=None,parents=None,trees=None,control_delta=None,receipt_delta=None,blobs=None):
        r=self.r if r is None else r; data=raw(r)
        parents=parents or {self.anchor:[P.REPAIR_APPLE,self.head],self.control:[P.REPAIR_FEATURE],
                            self.head:[self.control]}
        trees=trees or {self.anchor:self.tree,self.head:self.tree}
        control_delta=self.control_delta if control_delta is None else control_delta
        receipt_delta={P.SOURCES_REPAIR:{'before':None,'after':P.sha(data)}} if receipt_delta is None else receipt_delta
        changes={(P.REPAIR_FEATURE,self.control):control_delta,(self.control,self.head):receipt_delta}
        # These are deliberately synthetic future source fixtures, not a
        # fabricated production approval. The real PR still has no receipt.
        def blob(_repo,src,path):
            if path==P.SOURCES_REPAIR:
                return data
            return b'identical original proof'
        with patch.object(P,'verify_repair_known_graph'),patch.object(P,'repair_parents',
                side_effect=lambda _repo,src:parents[src]),patch.object(P,'repair_tree',
                side_effect=lambda _repo,src:trees[src]),patch.object(P,'command',return_value=self.anchor.encode()), \
             patch.object(P,'changed_bytes',side_effect=lambda _repo,x,y:changes[(x,y)]), \
             patch.object(P,'blob',side_effect=blob if blobs is None else blobs), \
             patch.object(P,'requirement_set',return_value={'old-proof'}),patch.object(P,'parse_marker'), \
             patch.object(P,'selected',return_value=(P.PENDING,b'original marker',copy.deepcopy(self.old))):
            return P.selected_sources_repair(P.ROOT,self.anchor,data,0)

    def test_future_exact_graph_keeps_old_proofs_and_demands_new_native(self):
        mode,marker,records=self.inspect()
        self.assertEqual(mode,P.PENDING);self.assertEqual(marker,b'original marker')
        self.assertEqual(records['sources_review'],self.old['sources_review'])
        self.assertEqual(records['sources_reviews'],self.old['sources_reviews'])
        self.assertEqual(records['old_proof'],'retained')
        self.assertEqual(records['rolling_native'],self.anchor)
        self.assertEqual(records['rolling_current'],self.anchor)
        self.assertEqual(records['sources_repair_review']['head'],self.head)
        self.assertFalse(P.sources_delta(P.REPAIR_SCRIPT_PATHS))

    def test_future_wrong_parent_tree_receipt_or_control_bytes_refused(self):
        parents={self.anchor:[P.REPAIR_APPLE,self.head],self.control:[P.REPAIR_FEATURE],self.head:[self.control]}
        for key in parents:
            bad=copy.deepcopy(parents);bad[key][0]='f'*40
            with self.subTest(key=key):self.assertRaises(ValueError,self.inspect,parents=bad)
        bad=copy.deepcopy(parents);bad[self.anchor].append('e'*40)
        self.assertRaises(ValueError,self.inspect,parents=bad)
        self.assertRaises(ValueError,self.inspect,trees={self.anchor:self.tree,self.head:'f'*40})
        self.assertRaises(ValueError,self.inspect,blobs=lambda *_:None)
        bad=copy.deepcopy(self.control_delta);bad[next(iter(bad))]['after']='f'*64
        self.assertRaises(ValueError,self.inspect,control_delta=bad)
        bad=copy.deepcopy(self.control_delta);bad['packaging/audio-sources/verify-mega-android.py']={'before':'a'*64,'after':'b'*64}
        r=copy.deepcopy(self.r);r['control_delta_sha256']=P.sources_change_digest(bad)
        self.assertRaises(ValueError,self.inspect,r=r,control_delta=bad)
        extra={P.SOURCES_REPAIR:{'before':None,'after':P.sha(raw(self.r))},
               'packaging/android_release_abi.py':{'before':'b'*64,'after':'c'*64}}
        self.assertRaises(ValueError,self.inspect,receipt_delta=extra)

    def provider(self,number,base,head,anchor,tree):
        repo={'full_name':P.REPO}
        return {f'pulls/{number}':{'number':number,'merged':True,'draft':False,'state':'closed',
                    'merge_commit_sha':anchor,'base':{'sha':base,'ref':'main','repo':repo},
                    'head':{'sha':head,'repo':repo}},
                f'git/commits/{anchor}':{'sha':anchor,'tree':{'sha':tree},
                    'parents':[{'sha':base,'url':'fixture'},{'sha':head,'url':'fixture'}]},
                f'git/commits/{head}':{'sha':head,'tree':{'sha':tree}}}

    def repair_provider(self):
        rows=self.provider(630,P.REPAIR_PRIOR,P.REPAIR_APPLE_HEAD,P.REPAIR_APPLE,P.REPAIR_APPLE_TREE)
        rows.update(self.provider(P.REPAIR_PR,P.REPAIR_APPLE,self.head,self.anchor,self.tree))
        return rows

    def test_actual_pr_tree_model_wrong_identity_or_draft_refused(self):
        r=self.inspect()[2]['sources_repair_review'];rows=self.repair_provider()
        P.verify_sources_repair_review(r,lambda k:rows[k])
        for key,field,value in (('pulls/630','number',635),('pulls/630','merged',False),
            ('pulls/635','draft',True),('pulls/635','merged',False),
            ('pulls/635','merge_commit_sha',P.REPAIR_FEATURE),
            ('git/commits/'+self.anchor,'parents',[{'sha':P.REPAIR_FEATURE},{'sha':self.head}]),
            ('git/commits/'+P.REPAIR_APPLE_HEAD,'tree',{'sha':P.REPAIR_FEATURE_TREE}),
            ('git/commits/'+self.head,'tree',{'sha':P.REPAIR_FEATURE_TREE})):
            bad=copy.deepcopy(rows);bad[key][field]=value
            with self.subTest(key=key,field=field):
                self.assertRaises(ValueError,P.verify_sources_repair_review,r,lambda k:bad[k])

    def test_new_merge_review_cannot_substitute_for_native_current_ci(self):
        r=self.inspect()[2]['sources_repair_review'];rows=self.repair_provider()
        records={'sources_repair_review':r,'sources_review':copy.deepcopy(self.old['sources_review']),
                 'rolling_native':self.anchor,'rolling_current':self.anchor}
        wrong=copy.deepcopy(records);wrong['sources_review']['expected_platforms']=P.SOURCES_ARM64
        self.assertRaisesRegex(ValueError,'prior all-six',P.verify_successor_ci,wrong,lambda k:rows[k])
        for field in ('rolling_native','rolling_current'):
            bad=copy.deepcopy(records);bad.pop(field)
            self.assertRaisesRegex(ValueError,'current protected repair',P.verify_successor_ci,bad,lambda k:rows[k])
        # Exact actual provider proof is still required; neither a review nor
        # a synthetic fixture can make the normal native or UI/docs check pass.
        with patch.object(P,'observe_normal_native',return_value=None):
            self.assertRaisesRegex(ValueError,'installed Android QA incomplete',
                P.verify_successor_ci,records,lambda k:rows[k])
        with patch.object(P,'observe_normal_native',return_value={'synthetic':True}), \
             patch.object(P,'verify_normal_native_archive'),patch.object(P,'observe_rolling_ci',return_value=None):
            self.assertRaisesRegex(ValueError,'current protected main CI incomplete',
                P.verify_successor_ci,records,lambda k:rows[k])

    def test_archive_requires_exact_repair_receipt_and_both_sdk_scripts(self):
        with tempfile.TemporaryDirectory() as d:
            product=Path(d);receipt=raw(self.r); scripts={p:b'exact script' for p in P.REPAIR_SCRIPT_PATHS}
            write(product,P.SOURCES_REPAIR,receipt)
            for p,data in scripts.items():write(product,p,data)
            def blob(_repo,_src,path):
                return receipt if path==P.SOURCES_REPAIR else scripts.get(path)
            with patch.object(P,'blob',side_effect=blob):
                P.archive_binding(P.ROOT,self.anchor,product,P.ORDINARY,None)
                for p in scripts:
                    write(product,p,b'altered');
                    self.assertRaisesRegex(ValueError,'reviewed SDK build script differs',
                        P.archive_binding,P.ROOT,self.anchor,product,P.ORDINARY,None)
                    write(product,p,scripts[p])
                write(product,P.SOURCES_REPAIR,b'altered')
                self.assertRaisesRegex(ValueError,'repair review differs',P.archive_binding,
                    P.ROOT,self.anchor,product,P.ORDINARY,None)

    def test_same_all_six_scope_retains_existing_package_checks(self):
        records=self.inspect()[2]
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);apk=root/'candidate.apk'
            with ZipFile(apk,'w') as z:z.writestr('lib/arm64-v8a/libmega.so','fixture')
            platforms=records['sources_review']['expected_platforms']
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,platforms,'github-preview','x64')
            self.assertRaises(ValueError,P.verify_sources_package,root,apk,platforms,'play',None)


class ExactPlayHistoryControl(unittest.TestCase):
    """Actual known objects plus synthetic future topology; no active receipt."""
    def setUp(self):
        self.control,self.head,self.anchor,self.tree=('1'*40,'2'*40,'3'*40,'4'*40)
        self.parents={self.control:[P.HISTORY_UNION],self.head:[self.control],self.anchor:[P.HISTORY_BASE,self.head]}
        self.tree_map={self.control:'5'*40,self.head:self.tree,self.anchor:self.tree}
        self.objects={};self.modes={}
        self.data={p:b'synthetic reviewed '+p.encode() for p in P.HISTORY_CONTROL_PATHS}
        self.old=P.blob(P.ROOT,P.HISTORY_BASE,P.SOURCES_REPAIR)
        self.r={'schema':1,'scope':P.HISTORY_SCOPE,'base':P.HISTORY_BASE,'union':P.HISTORY_UNION,
                'union_tree':P.HISTORY_UNION_TREE,'union_delta_sha256':P.HISTORY_UNION_DELTA,
                'prior_repair_sha256':P.HISTORY_PRIOR_RECEIPT,'pr':P.HISTORY_PR,'platforms':P.SOURCES_ALL,
                'reviewed_control':self.control,'control_delta_sha256':P.sources_change_digest({
                    p:{'before':P.sha(P.blob(P.ROOT,P.HISTORY_UNION,p)),'after':P.sha(v)} for p,v in self.data.items()})}
        self.paths={(P.HISTORY_UNION,self.control):set(self.data),(self.control,self.head):{P.HISTORY_RECEIPT}}
        self.anchor_old=self.old

    def git(self,*args):
        action=args[0]
        if action=='rev-list' and args[-1] in self.parents:
            rev=args[-1];return (' '.join([rev,*self.parents[rev]])+'\n').encode()
        if action=='rev-parse' and args[1].removesuffix('^{tree}') in self.tree_map:
            return self.tree_map[args[1].removesuffix('^{tree}')].encode()
        if action=='diff' and tuple(args[-2:]) in self.paths:
            return ('\0'.join(sorted(self.paths[tuple(args[-2:])]))+'\0').encode()
        if action=='show' and args[-1]==self.anchor+':'+P.HISTORY_RECEIPT:return raw(self.r)
        if action=='ls-tree' and args[2] in self.parents:
            _,_,rev,_,path=args
            if path==P.HISTORY_RECEIPT:value=None if rev==self.control else raw(self.r)
            elif path==P.SOURCES_REPAIR:value=self.anchor_old if rev==self.anchor else self.old
            else:value=self.data.get(path,b'synthetic extra control')
            if value is None:return b''
            obj=P.sha(value)[:40];self.objects[obj]=value
            return (self.modes.get((rev,path),'100644')+' blob '+obj+'\t'+path+'\0').encode()
        if action=='cat-file' and args[-1] in self.objects:return self.objects[args[-1]]
        return P.command(P.ROOT,*args)

    def graph(self):
        return P.history_control_graph(self.git,self.anchor,raw(self.r))

    def test_exact_known_union_and_synthetic_future_graph(self):
        self.assertEqual(self.graph()['anchor'],self.anchor)
        self.assertEqual(self.graph()['head'],self.head)
        self.assertEqual(P.selected(P.ROOT,P.HISTORY_BASE)[2]['rolling_native'],P.HISTORY_BASE)
        self.assertRaisesRegex(ValueError,'independently reviewed',P.selected,P.ROOT,P.HISTORY_UNION)
        import importlib
        classifier=importlib.import_module('sync-repository-changelog')
        self.assertTrue(classifier.is_exact_reviewed_play_history_control(self.git,P.HISTORY_BASE,self.anchor))
        self.assertFalse(classifier.is_exact_reviewed_play_history_control(self.git,P.HISTORY_UNION,self.anchor))
        self.assertFalse(classifier.is_exact_reviewed_play_history_control(self.git,P.HISTORY_BASE,P.HISTORY_UNION))

    def test_extra_path_wrong_mode_digest_prior_repair_and_merge_rejected(self):
        self.paths[(P.HISTORY_UNION,self.control)].add('lib/unreviewed.dart')
        self.assertRaises(ValueError,self.graph)
        self.paths[(P.HISTORY_UNION,self.control)].remove('lib/unreviewed.dart')
        path=next(iter(self.data))
        self.modes[(self.control,path)]='100755'
        self.assertRaises(ValueError,self.graph)
        self.modes.clear()
        original=self.data[path];self.data[path]=b'wrong bytes'
        self.assertRaises(ValueError,self.graph)
        self.data[path]=original
        self.anchor_old=b'altered repair'
        self.assertRaises(ValueError,self.graph)
        self.anchor_old=self.old
        self.parents[self.anchor]=[P.HISTORY_UNION,self.head]
        self.assertRaises(ValueError,self.graph)
        self.parents[self.anchor]=[P.HISTORY_BASE,self.head]
        self.paths[(self.control,self.head)].add('lib/unreviewed.dart')
        self.assertRaises(ValueError,self.graph)
        self.paths[(self.control,self.head)].remove('lib/unreviewed.dart')
        self.r['pr']=634
        self.assertRaises(ValueError,self.graph)

    def test_source_preserves_previous_native_but_future_product_requires_original_gate(self):
        prior_mode,prior_marker,prior_records=P.selected(P.ROOT,P.HISTORY_BASE)
        prior_blobs={k:P.blob(P.ROOT,P.HISTORY_BASE,k) for k in (
            P.MARKER,P.SUCCESSOR,P.ROLLING,P.SOURCES_BOOTSTRAP,P.SOURCES_REPAIR,
            'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
            *[P.EVIDENCE+k+'.json' for k in P.requirement_set(P.parse_marker(prior_marker))],P.PLAY_LOG_SNAPSHOT)}
        def inspect(source):
            graph=self.graph()
            with patch.object(P,'command',return_value=self.anchor.encode()),patch.object(P,'ancestor',return_value=True), \
                 patch.object(P,'history_control_graph',return_value=graph),patch.object(P,'selected',return_value=(prior_mode,prior_marker,copy.deepcopy(prior_records))), \
                 patch.object(P,'blob',side_effect=lambda *a: prior_blobs[a[-1]]):
                return P.selected_history_control(P.ROOT,source,raw(self.r),0)
        result=inspect(self.anchor)[2]
        self.assertEqual(result['rolling_native'],P.HISTORY_BASE)
        self.assertEqual(result['rolling_current'],self.anchor)
        self.assertRaisesRegex(ValueError,'not a product release candidate',P.require_product_candidate,self.anchor,result)
        P.require_product_candidate('9'*40,result)
        self.assertEqual(result['sources_repair_review'],prior_records['sources_repair_review'])
        next_product='9'*40
        with patch.object(P,'latest_native_source',return_value=next_product) as original:
            self.assertEqual(inspect(next_product)[2]['rolling_native'],next_product)
            original.assert_called_once_with(P.ROOT,self.anchor,next_product,P.sources_delta)
        with patch.object(P,'latest_native_source',side_effect=ValueError('independently reviewed')):
            self.assertRaisesRegex(ValueError,'independently reviewed',inspect,next_product)
        self.assertFalse(P.sources_delta({'android/app/build.gradle'}))

    def test_actual_pr_and_each_prior_current_proof_required(self):
        review=self.graph()
        provider=ExactSdkRepairReview().provider(P.HISTORY_PR,P.HISTORY_BASE,self.head,self.anchor,self.tree)
        P.verify_repair_merge(provider.__getitem__,P.HISTORY_PR,P.HISTORY_BASE,self.head,self.anchor,self.tree)
        for key,field,value in (('pulls/633','draft',True),('pulls/633','number',632),
                                ('git/commits/'+self.anchor,'parents',[{'sha':self.head}]),('git/commits/'+self.head,'tree',{'sha':'9'*40})):
            bad=copy.deepcopy(provider);bad[key][field]=value
            self.assertRaises(ValueError,P.verify_repair_merge,bad.__getitem__,P.HISTORY_PR,P.HISTORY_BASE,self.head,self.anchor,self.tree)
        records={'history_control_review':review,'sources_repair_review':{'anchor':P.HISTORY_BASE},
                 'sources_review':{'anchor':P.REPAIR_PRIOR,'expected_platforms':P.SOURCES_ALL},
                 'rolling_native':P.HISTORY_BASE,'rolling_current':self.anchor}
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',return_value=None):
            self.assertRaisesRegex(ValueError,'Prior exact history CI incomplete',P.verify_successor_ci,records,provider.__getitem__)
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',return_value={'synthetic':1}),patch.object(P,'observe_normal_native',return_value=None):
            self.assertRaisesRegex(ValueError,'installed Android QA incomplete',P.verify_successor_ci,records,provider.__getitem__)
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',side_effect=lambda source,_: {'synthetic':1} if source==P.HISTORY_BASE else None),patch.object(P,'observe_normal_native',return_value={'synthetic':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'current protected main CI incomplete',P.verify_successor_ci,records,provider.__getitem__)
        records['rolling_native']='9'*40
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',return_value={'synthetic':1}),patch.object(P,'observe_normal_native',return_value=None):
            self.assertRaisesRegex(ValueError,'Prior exact history installed native QA incomplete',P.verify_successor_ci,records,provider.__getitem__)


    def test_exact_merged_history_pr_opening_base_metadata(self):
        args=(P.HISTORY_PR,P.HISTORY_BASE,P.HISTORY_MERGED_HEAD,P.HISTORY_MERGED,P.HISTORY_MERGED_TREE)
        provider=ExactSdkRepairReview().provider(*args)
        provider['pulls/633']['base']['sha']=P.HISTORY_OPEN_BASE
        provider['git/commits/'+P.HISTORY_BASE]={'sha':P.HISTORY_BASE,'tree':{'sha':P.HISTORY_BASE_TREE},
            'parents':[{'sha':P.HISTORY_OPEN_BASE},{'sha':P.HISTORY_BASE_SECOND_PARENT}]}
        P.verify_repair_merge(provider.__getitem__,*args)
        for key,field,value in (
                ('pulls/633','number',632),('pulls/633','draft',True),('pulls/633','merged',False),
                ('pulls/633','state','open'),('pulls/633','merge_commit_sha','9'*40),
                ('git/commits/'+P.HISTORY_MERGED,'parents',[{'sha':P.HISTORY_OPEN_BASE},{'sha':P.HISTORY_MERGED_HEAD}]),
                ('git/commits/'+P.HISTORY_MERGED_HEAD,'tree',{'sha':'9'*40}),
                ('git/commits/'+P.HISTORY_BASE,'parents',[{'sha':'9'*40},{'sha':P.HISTORY_BASE_SECOND_PARENT}]),
                ('git/commits/'+P.HISTORY_BASE,'tree',{'sha':'9'*40})):
            bad=copy.deepcopy(provider);bad[key][field]=value
            self.assertRaises(ValueError,P.verify_repair_merge,bad.__getitem__,*args)
        for field,value in (('sha','9'*40),('ref','not-main'),('repo',{'full_name':'other/repo'})):
            bad=copy.deepcopy(provider);bad['pulls/633']['base'][field]=value
            self.assertRaises(ValueError,P.verify_repair_merge,bad.__getitem__,*args)
        for field,value in (('sha','9'*40),('repo',{'full_name':'other/repo'})):
            bad=copy.deepcopy(provider);bad['pulls/633']['head'][field]=value
            self.assertRaises(ValueError,P.verify_repair_merge,bad.__getitem__,*args)
        synthetic=(P.HISTORY_PR,P.HISTORY_BASE,self.head,self.anchor,self.tree)
        bad=ExactSdkRepairReview().provider(*synthetic);bad['pulls/633']['base']['sha']=P.HISTORY_OPEN_BASE
        self.assertRaises(ValueError,P.verify_repair_merge,bad.__getitem__,*synthetic)
        normal=copy.deepcopy(provider);normal['pulls/633']['base']['sha']=P.HISTORY_BASE
        P.verify_repair_merge(normal.__getitem__,*args)

    def test_archive_history_receipt_and_future_current_policy_remain_exact(self):
        with tempfile.TemporaryDirectory() as d:
            product=Path(d);receipt=raw(self.r)
            def blob(_repo,_src,path):return receipt if path==P.HISTORY_RECEIPT else None
            with patch.object(P,'blob',side_effect=blob):
                self.assertRaisesRegex(ValueError,'history control review differs',P.archive_binding,P.ROOT,self.anchor,product,P.ORDINARY,None)
                write(product,P.HISTORY_RECEIPT,receipt)
                P.archive_binding(P.ROOT,self.anchor,product,P.ORDINARY,None)
                write(product,P.HISTORY_RECEIPT,b'altered')
                self.assertRaisesRegex(ValueError,'history control review differs',P.archive_binding,P.ROOT,self.anchor,product,P.ORDINARY,None)
        import importlib
        checker=importlib.import_module('sync-repository-changelog')
        self.paths[(P.HISTORY_UNION,self.control)].add('lib/unreviewed.dart')
        self.assertFalse(checker.is_exact_reviewed_play_history_control(self.git,P.HISTORY_BASE,self.anchor))


    def test_recovery_uses_normal_fresh_native_route_and_not_no_release(self):
        self.r['scope']=P.HISTORY_RECOVERY_SCOPE
        review=self.graph()
        prior_mode,marker,prior=P.selected(P.ROOT,P.HISTORY_BASE)
        prior_blobs={k:P.blob(P.ROOT,P.HISTORY_BASE,k) for k in (
            P.MARKER,P.SUCCESSOR,P.ROLLING,P.SOURCES_BOOTSTRAP,P.SOURCES_REPAIR,
            'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
            *[P.EVIDENCE+k+'.json' for k in P.requirement_set(P.parse_marker(marker))],P.PLAY_LOG_SNAPSHOT)}
        with patch.object(P,'command',return_value=self.anchor.encode()),patch.object(P,'ancestor',return_value=True), \
             patch.object(P,'history_control_graph',return_value=review),patch.object(P,'selected',return_value=(prior_mode,marker,copy.deepcopy(prior))), \
             patch.object(P,'blob',side_effect=lambda *a:prior_blobs[a[-1]]):
            records=P.selected_history_control(P.ROOT,self.anchor,raw(self.r),0)[2]
        self.assertEqual(records['rolling_native'],self.anchor)
        self.assertEqual(records['rolling_current'],self.anchor)
        P.require_product_candidate(self.anchor,records)
        wrong=copy.deepcopy(records);wrong['rolling_native']=P.HISTORY_BASE
        self.assertRaises(ValueError,P.require_product_candidate,self.anchor,wrong)
        import importlib
        classifier=importlib.import_module('sync-repository-changelog')
        self.assertFalse(classifier.is_exact_reviewed_play_history_control(self.git,P.HISTORY_BASE,self.anchor))

    def recovery_provider(self):
        prefix=f'actions/runs/{P.HISTORY_RECOVERY_RUN}/attempts/1';repo={'full_name':P.REPO}
        jobs=[{'id':i,'run_id':P.HISTORY_RECOVERY_RUN,'run_attempt':1,'head_sha':P.HISTORY_BASE,
               'status':'completed','name':name,'conclusion':result} for i,(name,result) in P.HISTORY_RECOVERY_JOBS.items()]
        return {prefix:{'id':P.HISTORY_RECOVERY_RUN,'run_attempt':1,'path':'.github/workflows/app-release-candidates.yml',
                        'event':'push','head_branch':'main','head_sha':P.HISTORY_BASE,'status':'completed',
                        'conclusion':'failure','repository':repo,'head_repository':repo},
                prefix+'/jobs?per_page=100':{'total_count':len(jobs),'jobs':jobs},
                f'actions/runs/{P.HISTORY_RECOVERY_RUN}/artifacts?per_page=100':{'total_count':0,'artifacts':[]},
                'git/ref/tags/'+P.HISTORY_RECOVERY_TAG:{'ref':'refs/tags/'+P.HISTORY_RECOVERY_TAG,
                    'object':{'sha':P.HISTORY_BASE,'type':'commit'}}}

    def test_recovery_requires_actual_exact_failed_freeze_and_untouched_tag(self):
        provider=self.recovery_provider();P.verify_history_recovery(provider.__getitem__)
        prefix=f'actions/runs/{P.HISTORY_RECOVERY_RUN}/attempts/1'
        for key,field,value in ((prefix,'conclusion','success'),(prefix,'head_sha','9'*40),
                 (prefix+'/jobs?per_page=100','total_count',1),
                 (f'actions/runs/{P.HISTORY_RECOVERY_RUN}/artifacts?per_page=100','artifacts',[{'id':9}]),
                 ('git/ref/tags/'+P.HISTORY_RECOVERY_TAG,'object',{'sha':'9'*40,'type':'commit'})):
            bad=copy.deepcopy(provider);bad[key][field]=value
            self.assertRaises(ValueError,P.verify_history_recovery,bad.__getitem__)
        bad=copy.deepcopy(provider);jobs=bad[prefix+'/jobs?per_page=100']['jobs']
        next(j for j in jobs if j['id']==164813540387)['conclusion']='success'
        self.assertRaises(ValueError,P.verify_history_recovery,bad.__getitem__)
        bad=copy.deepcopy(provider);jobs=bad[prefix+'/jobs?per_page=100']['jobs']
        next(j for j in jobs if j['id']==164813719560)['conclusion']='success'
        self.assertRaises(ValueError,P.verify_history_recovery,bad.__getitem__)

    def test_recovery_cannot_reuse_prior_native_or_omit_actual_new_native_and_ci(self):
        self.r['scope']=P.HISTORY_RECOVERY_SCOPE;review=self.graph()
        provider=self.recovery_provider()
        provider.update(ExactSdkRepairReview().provider(P.HISTORY_PR,P.HISTORY_BASE,self.head,self.anchor,self.tree))
        records={'history_control_review':review,'sources_repair_review':{'anchor':P.HISTORY_BASE},
                 'sources_review':{'anchor':P.REPAIR_PRIOR,'expected_platforms':P.SOURCES_ALL},
                 'rolling_native':P.HISTORY_BASE,'rolling_current':self.anchor}
        with patch.object(P,'verify_sources_repair_review'):
            self.assertRaisesRegex(ValueError,'Fresh recovery requires new exact-source native QA',
                                   P.verify_successor_ci,records,provider.__getitem__)
        records['rolling_native']=self.anchor
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',return_value={'synthetic':1}), \
             patch.object(P,'observe_normal_native',side_effect=lambda source,_:{'synthetic':1} if source==P.HISTORY_BASE else None), \
             patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'installed Android QA incomplete',P.verify_successor_ci,records,provider.__getitem__)
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',side_effect=lambda source,_:{'synthetic':1} if source==P.HISTORY_BASE else None), \
             patch.object(P,'observe_normal_native',return_value={'synthetic':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'current protected main CI incomplete',P.verify_successor_ci,records,provider.__getitem__)


class ExactHistoryMetadataCorrection(unittest.TestCase):
    def setUp(self):
        self.control,self.head,self.anchor,self.tree='1'*40,'2'*40,'3'*40,'4'*40
        self.parents={P.HISTORY_MERGED:[P.HISTORY_BASE,P.HISTORY_MERGED_HEAD],self.control:[P.HISTORY_MERGED],
                      self.head:[self.control],self.anchor:[P.HISTORY_MERGED,self.head]}
        self.trees={P.HISTORY_MERGED:P.HISTORY_MERGED_TREE,self.anchor:self.tree,self.head:self.tree,self.control:'5'*40}
        self.changes={p:{'before':None if p==P.HISTORY_METADATA_NOTE else 'a'*64,'after':'b'*64} for p in P.HISTORY_METADATA_PATHS}
        self.r={'schema':1,'scope':P.HISTORY_METADATA_SCOPE,'base':P.HISTORY_MERGED,'pr':636,
                'reviewed_control':self.control,'control_delta_sha256':P.sources_change_digest(self.changes)}
        self.extra_receipt_path=False;self.unsafe=False

    def graph(self):
        receipt=raw(self.r)
        tail={P.HISTORY_METADATA_RECEIPT:{'before':None,'after':P.sha(receipt)}}
        if self.extra_receipt_path:tail['lib/unreviewed.dart']={'before':None,'after':'c'*64}
        with patch.object(P,'repair_parents',side_effect=lambda repo,source:self.parents[source]), \
             patch.object(P,'repair_tree',side_effect=lambda repo,source:self.trees[source]), \
             patch.object(P,'changed_bytes',side_effect=lambda repo,before,after:self.changes if after==self.control else tail), \
             patch.object(P,'command',return_value=b'100755 blob ' if self.unsafe else b'100644 blob '), \
             patch.object(P,'blob',return_value=receipt):
            return P.history_metadata_graph(P.ROOT,self.anchor,receipt)

    def test_metadata_correction_graph_rejects_tampered_receipt_or_source(self):
        self.assertEqual(self.graph()['head'],self.head)
        self.assertEqual(self.graph()['anchor'],self.anchor)
        for field,value in (('base',P.HISTORY_BASE),('pr',633),('scope',P.HISTORY_SCOPE),('control_delta_sha256','9'*64)):
            prior=self.r[field];self.r[field]=value
            self.assertRaises(ValueError,self.graph);self.r[field]=prior
        self.parents[self.anchor]=[P.HISTORY_BASE,self.head]
        self.assertRaises(ValueError,self.graph);self.parents[self.anchor]=[P.HISTORY_MERGED,self.head]
        self.parents[self.head]=[P.HISTORY_BASE]
        self.assertRaises(ValueError,self.graph);self.parents[self.head]=[self.control]
        self.trees[self.anchor]='9'*40
        self.assertRaises(ValueError,self.graph);self.trees[self.anchor]=self.tree
        self.changes['lib/unreviewed.dart']={'before':'b'*64,'after':'c'*64}
        self.assertRaises(ValueError,self.graph);del self.changes['lib/unreviewed.dart']
        self.unsafe=True;self.assertRaises(ValueError,self.graph);self.unsafe=False
        self.extra_receipt_path=True;self.assertRaises(ValueError,self.graph)

    def test_metadata_correction_selects_fresh_native_and_preserves_original_history(self):
        mode,marker,prior=P.selected(P.ROOT,P.HISTORY_MERGED)
        self.assertEqual(prior['rolling_native'],P.HISTORY_MERGED)
        self.assertEqual(prior['history_control_review']['anchor'],P.HISTORY_MERGED)
        blobs={k:P.blob(P.ROOT,P.HISTORY_MERGED,k) for k in (
             P.MARKER,P.SUCCESSOR,P.ROLLING,P.SOURCES_BOOTSTRAP,P.SOURCES_REPAIR,P.HISTORY_RECEIPT,
             'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
             *[P.EVIDENCE+k+'.json' for k in P.requirement_set(P.parse_marker(marker))],P.PLAY_LOG_SNAPSHOT)}
        def inspect(source):
            review=self.graph()
            with patch.object(P,'command',return_value=self.anchor.encode()),patch.object(P,'ancestor',return_value=True), \
                 patch.object(P,'history_metadata_graph',return_value=review),patch.object(P,'selected',return_value=(mode,marker,copy.deepcopy(prior))), \
                 patch.object(P,'blob',side_effect=lambda *a:blobs[a[-1]]):
                return P.selected_history_metadata(P.ROOT,source,raw(self.r),0)[2]
        result=inspect(self.anchor)
        self.assertEqual(result['rolling_native'],self.anchor);self.assertEqual(result['rolling_current'],self.anchor)
        self.assertEqual(result['history_control_review'],prior['history_control_review'])
        P.require_product_candidate(self.anchor,result)
        result['rolling_native']=P.HISTORY_MERGED
        self.assertRaises(ValueError,P.require_product_candidate,self.anchor,result)
        successor='9'*40
        with patch.object(P,'latest_native_source',return_value=successor) as native:
            self.assertEqual(inspect(successor)['rolling_native'],successor)
            native.assert_called_once_with(P.ROOT,self.anchor,successor,P.sources_delta)
        with patch.object(P,'latest_native_source',side_effect=ValueError('held source')):
            self.assertRaisesRegex(ValueError,'held source',inspect,successor)

    def failure_provider(self):
        prefix=f'actions/runs/{P.HISTORY_METADATA_FAILED_RUN}/attempts/1';repo={'full_name':P.REPO}
        return {prefix:{'id':P.HISTORY_METADATA_FAILED_RUN,'run_attempt':1,'path':'.github/workflows/app-release-candidates.yml',
                        'event':'push','head_branch':'main','head_sha':P.HISTORY_MERGED,'status':'completed','conclusion':'failure',
                        'repository':repo,'head_repository':repo},
                prefix+'/jobs?per_page=100':{'total_count':len(P.HISTORY_METADATA_FAILED_JOBS),
                    'jobs':[{'id':i,'run_id':P.HISTORY_METADATA_FAILED_RUN,'run_attempt':1,'head_sha':P.HISTORY_MERGED,
                             'status':'completed','name':name,'conclusion':result} for i,(name,result) in P.HISTORY_METADATA_FAILED_JOBS.items()]},
                f'actions/runs/{P.HISTORY_METADATA_FAILED_RUN}/artifacts?per_page=100':{'total_count':0,'artifacts':[]}}

    def test_metadata_correction_requires_exact_failed_plan_skipped_tag_no_artifacts(self):
        provider=self.failure_provider();P.verify_history_metadata_failure(provider.__getitem__)
        prefix=f'actions/runs/{P.HISTORY_METADATA_FAILED_RUN}/attempts/1'
        for key,field,value in ((prefix,'run_attempt',2),(prefix,'head_sha','9'*40),(prefix,'conclusion','success'),
                 (prefix+'/jobs?per_page=100','total_count',0),
                 (f'actions/runs/{P.HISTORY_METADATA_FAILED_RUN}/artifacts?per_page=100','artifacts',[{'id':3}])):
            bad=copy.deepcopy(provider);bad[key][field]=value;self.assertRaises(ValueError,P.verify_history_metadata_failure,bad.__getitem__)
        bad=copy.deepcopy(provider);next(j for j in bad[prefix+'/jobs?per_page=100']['jobs'] if j['name']=='tag')['conclusion']='success'
        self.assertRaises(ValueError,P.verify_history_metadata_failure,bad.__getitem__)

    def test_new_actual_pr_and_current_native_ci_still_required(self):
        metadata=self.graph();history={'head':P.HISTORY_MERGED_HEAD,'anchor':P.HISTORY_MERGED,'tree':P.HISTORY_MERGED_TREE,'scope':P.HISTORY_RECOVERY_SCOPE}
        provider=self.failure_provider();provider.update(ExactSdkRepairReview().provider(metadata['pr'],P.HISTORY_MERGED,self.head,self.anchor,self.tree))
        records={'history_metadata_review':metadata,'history_control_review':history,'sources_repair_review':{'anchor':P.HISTORY_BASE},
                'sources_review':{'anchor':P.REPAIR_PRIOR,'expected_platforms':P.SOURCES_ALL},
                'rolling_native':P.HISTORY_MERGED,'rolling_current':self.anchor}
        with patch.object(P,'verify_sources_repair_review'):
            self.assertRaisesRegex(ValueError,'metadata-corrected native',P.verify_successor_ci,records,provider.__getitem__)
        records['rolling_native']=self.anchor
        provider.update(ExactSdkRepairReview().provider(P.HISTORY_PR,P.HISTORY_BASE,P.HISTORY_MERGED_HEAD,P.HISTORY_MERGED,P.HISTORY_MERGED_TREE))
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'verify_history_recovery'), \
             patch.object(P,'observe_rolling_ci',return_value={'synthetic':1}),patch.object(P,'observe_normal_native',side_effect=lambda source,_: {'synthetic':1} if source==P.HISTORY_BASE else None), \
             patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'Normal exact-source installed Android QA incomplete',P.verify_successor_ci,records,provider.__getitem__)
        with patch.object(P,'verify_sources_repair_review'),patch.object(P,'verify_history_recovery'), \
             patch.object(P,'observe_rolling_ci',side_effect=lambda source,_: {'synthetic':1} if source!=self.anchor else None), \
             patch.object(P,'observe_normal_native',return_value={'synthetic':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'Exact current protected main CI incomplete',P.verify_successor_ci,records,provider.__getitem__)

class ExactDesktopCandidate(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # The local unbound draft tests against the known corrected product as
        # a temporary mock binding, never as active policy. Once final constants
        # are independently filled, these tests exercise the actual final bytes.
        if P.DESKTOP_PRODUCT is None:
            bind=patch.multiple(P,DESKTOP_PRODUCT=P.DESKTOP_CORRECTED,
                DESKTOP_PRODUCT_TREE=P.DESKTOP_CORRECTED_TREE,
                DESKTOP_PRODUCT_DELTA=P.DESKTOP_CORRECTED_DELTA,
                DESKTOP_PRODUCT_PARENT=P.DESKTOP_COMBINED,DESKTOP_PRODUCT_COUNT=121)
            bind.start();cls.addClassCleanup(bind.stop)
        cls.prior=P.selected(P.ROOT,P.DESKTOP_BASE)
        cls.held=P.changed_bytes(P.ROOT,P.DESKTOP_BASE,P.DESKTOP_HELD)
        cls.activated=P.changed_bytes(P.ROOT,P.DESKTOP_BASE,P.DESKTOP_ACTIVATED)
        cls.activation=P.changed_bytes(P.ROOT,P.DESKTOP_HELD,P.DESKTOP_ACTIVATED)
        cls.combined=P.changed_bytes(P.ROOT,P.DESKTOP_BASE,P.DESKTOP_COMBINED)
        cls.corrected=P.changed_bytes(P.ROOT,P.DESKTOP_BASE,P.DESKTOP_CORRECTED)
        cls.product=P.changed_bytes(P.ROOT,P.DESKTOP_BASE,P.DESKTOP_PRODUCT)
        cls.parents={x:P.repair_parents(P.ROOT,x) for x in (P.DESKTOP_BASE,P.DESKTOP_HELD,
            P.DESKTOP_ACTIVATED,P.DESKTOP_COMBINED,P.DESKTOP_CORRECTED,P.DESKTOP_PRODUCT)}
        cls.trees={x:P.repair_tree(P.ROOT,x) for x in cls.parents}
        cls.gates={x:P.blob(P.ROOT,P.DESKTOP_PRODUCT,x) for x in P.DESKTOP_GATES}

    def setUp(self):
        self.control,self.head,self.anchor,self.tree='1'*40,'2'*40,'3'*40,'4'*40
        self.parents_fixture={**self.parents,self.control:[P.DESKTOP_PRODUCT],self.head:[self.control],self.anchor:[P.DESKTOP_BASE,self.head]}
        self.trees_fixture={**self.trees,self.anchor:self.tree,self.head:self.tree,self.control:'5'*40}
        self.control_changes={p:{'before':'a'*64,'after':'b'*64} for p in P.DESKTOP_CONTROL_PATHS}
        self.r={'schema':1,'scope':P.DESKTOP_SCOPE,'base':P.DESKTOP_BASE,'reviewed_product':P.DESKTOP_PRODUCT,
                'product_delta_sha256':P.DESKTOP_PRODUCT_DELTA,'reviewed_control':self.control,
                'control_delta_sha256':P.sources_change_digest(self.control_changes),'pr':637,
                'android_platforms':P.SOURCES_ALL,'desktop_platforms':P.DESKTOP_PLATFORMS}
        self.product_fixture=copy.deepcopy(self.product)
        self.gates_fixture=copy.deepcopy(self.gates)
        self.extra_receipt_path=False;self.unsafe=False

    def graph(self):
        receipt=raw(self.r)
        tail={P.DESKTOP_RECEIPT:{'before':None,'after':P.sha(receipt)}}
        if self.extra_receipt_path:tail['lib/unreviewed.dart']={'before':None,'after':'c'*64}
        def changes(repo,before,after):
            return {(P.DESKTOP_BASE,P.DESKTOP_HELD):self.held,(P.DESKTOP_BASE,P.DESKTOP_ACTIVATED):self.activated,
                    (P.DESKTOP_HELD,P.DESKTOP_ACTIVATED):self.activation,(P.DESKTOP_BASE,P.DESKTOP_COMBINED):self.combined,
                    (P.DESKTOP_BASE,P.DESKTOP_CORRECTED):self.corrected,(P.DESKTOP_BASE,P.DESKTOP_PRODUCT):self.product_fixture,
                    (P.DESKTOP_PRODUCT,self.control):self.control_changes,(self.control,self.head):tail}[before,after]
        with patch.object(P,'repair_parents',side_effect=lambda repo,source:self.parents_fixture[source]), \
             patch.object(P,'repair_tree',side_effect=lambda repo,source:self.trees_fixture[source]), \
             patch.object(P,'ancestor',return_value=True),patch.object(P,'changed_bytes',side_effect=changes), \
             patch.object(P,'command',return_value=b'100755 blob ' if self.unsafe else b'100644 blob '), \
             patch.object(P,'blob',side_effect=lambda repo,source,path:self.gates_fixture.get(path,receipt)):
            return P.desktop_graph(P.ROOT,self.anchor,receipt)

    def test_actual_held_and_candidate_are_exact_and_unadmitted(self):
        self.assertEqual((len(self.held),len(self.activated),len(self.activation),len(self.combined),len(self.corrected)),(152,154,6,165,121))
        self.assertEqual(P.sources_change_digest(self.held),P.DESKTOP_HELD_DELTA)
        self.assertEqual(P.sources_change_digest(self.activated),P.DESKTOP_ACTIVATED_DELTA)
        self.assertEqual(P.sources_change_digest(self.activation),P.DESKTOP_ACTIVATION_DELTA)
        self.assertEqual(P.sources_change_digest(self.combined),P.DESKTOP_COMBINED_DELTA)
        self.assertEqual(P.sources_change_digest(self.corrected),P.DESKTOP_CORRECTED_DELTA)
        self.assertEqual((len(self.product),P.sources_change_digest(self.product)),(P.DESKTOP_PRODUCT_COUNT,P.DESKTOP_PRODUCT_DELTA))
        self.assertEqual(self.prior[2]['history_metadata_review']['anchor'],P.DESKTOP_BASE)
        for source in (P.DESKTOP_HELD,P.DESKTOP_ACTIVATED,P.DESKTOP_COMBINED,P.DESKTOP_CORRECTED,P.DESKTOP_PRODUCT):
            self.assertRaisesRegex(ValueError,'independently reviewed',P.selected,P.ROOT,source)
        self.assertEqual(self.graph()['head'],self.head)

    def test_unbound_control_and_old_activation_are_not_candidates(self):
        for field in ('DESKTOP_PRODUCT','DESKTOP_PRODUCT_TREE','DESKTOP_PRODUCT_DELTA',
                      'DESKTOP_PRODUCT_PARENT','DESKTOP_PRODUCT_COUNT'):
            with patch.object(P,field,None):
                self.assertRaisesRegex(ValueError,'Final independently reviewed desktop product is not bound',self.graph)
        for key,val in (('reviewed_product',P.DESKTOP_ACTIVATED),('product_delta_sha256',P.DESKTOP_ACTIVATED_DELTA)):
            original=self.r[key];self.r[key]=val
            self.assertRaises(ValueError,self.graph);self.r[key]=original

    def test_draft_only_consolidation_is_not_a_deletion_waiver(self):
        # The draft-only 42 removals are checked by the fixed tree identities
        # and actual-base digests, not a broadened deletion rule.
        self.assertRaisesRegex(ValueError,'Deletion is outside the reviewed successor scope',
            P.changed_bytes,P.ROOT,P.DESKTOP_COMBINED,P.DESKTOP_CORRECTED)
        self.assertTrue(all(row['after'] is not None for row in self.product.values()))
        for revision in (P.DESKTOP_HELD,P.DESKTOP_ACTIVATED,P.DESKTOP_COMBINED,P.DESKTOP_CORRECTED,P.DESKTOP_PRODUCT):
            original=self.trees_fixture[revision];self.trees_fixture[revision]='9'*40
            self.assertRaises(ValueError,self.graph);self.trees_fixture[revision]=original
        for revision in (P.DESKTOP_HELD,P.DESKTOP_ACTIVATED,P.DESKTOP_COMBINED,P.DESKTOP_CORRECTED,P.DESKTOP_PRODUCT):
            original=self.parents_fixture[revision];self.parents_fixture[revision]=['9'*40]
            self.assertRaises(ValueError,self.graph);self.parents_fixture[revision]=original

    def test_exact_graph_refuses_changes_scope_and_unmerged_topology(self):
        self.assertEqual(self.graph()['anchor'],self.anchor)
        for field,value in (('schema',True),('pr',636),('scope','other'),('base',P.HISTORY_MERGED),
                            ('reviewed_product',P.DESKTOP_HELD),('product_delta_sha256','9'*64),
                            ('control_delta_sha256','9'*64),('android_platforms',P.SOURCES_ARM64),
                            ('desktop_platforms',['linux-x64'])):
            prior=self.r[field];self.r[field]=value
            self.assertRaises(ValueError,self.graph);self.r[field]=prior
        self.parents_fixture[self.anchor]=[P.DESKTOP_BASE];self.assertRaises(ValueError,self.graph)
        self.parents_fixture[self.anchor]=[P.DESKTOP_BASE,self.head]
        self.parents_fixture[self.head]=[P.DESKTOP_PRODUCT];self.assertRaises(ValueError,self.graph)
        self.parents_fixture[self.head]=[self.control]
        self.trees_fixture[self.anchor]='9'*40;self.assertRaises(ValueError,self.graph);self.trees_fixture[self.anchor]=self.tree
        key=next(iter(self.product_fixture));self.product_fixture[key]['after']='9'*64;self.assertRaises(ValueError,self.graph)
        self.product_fixture=copy.deepcopy(self.product)
        self.gates_fixture[P.DESKTOP_GATES[1]]=raw({'schema':1,'activation':'held','reviewed_feature':None})
        self.assertRaises(ValueError,self.graph);self.gates_fixture=copy.deepcopy(self.gates)
        self.control_changes['lib/unreviewed.dart']={'before':'a'*64,'after':'b'*64}
        self.assertRaises(ValueError,self.graph);del self.control_changes['lib/unreviewed.dart']
        self.unsafe=True;self.assertRaises(ValueError,self.graph);self.unsafe=False
        self.extra_receipt_path=True;self.assertRaises(ValueError,self.graph)

    def test_current_candidate_selects_fresh_native_preserves_prior_and_rejects_gate_change(self):
        mode,marker,prior=self.prior
        blobs={k:P.blob(P.ROOT,P.DESKTOP_BASE,k) for k in (
             P.MARKER,P.SUCCESSOR,P.ROLLING,P.SOURCES_BOOTSTRAP,P.SOURCES_REPAIR,P.HISTORY_RECEIPT,P.HISTORY_METADATA_RECEIPT,
             'packaging/android-release-abi-policy.json','packaging/android_release_abi.py',
             *[P.EVIDENCE+k+'.json' for k in P.requirement_set(P.parse_marker(marker))],P.PLAY_LOG_SNAPSHOT)}
        def inspect(source,alter=False):
            review=self.graph()
            def read(repo,rev,name):
                if name in self.gates:
                    return self.gates[name] if not alter or rev==P.DESKTOP_PRODUCT else b'bad'
                return blobs[name]
            with patch.object(P,'command',return_value=self.anchor.encode()),patch.object(P,'ancestor',return_value=True), \
                 patch.object(P,'desktop_graph',return_value=review),patch.object(P,'selected',return_value=(mode,marker,copy.deepcopy(prior))), \
                 patch.object(P,'blob',side_effect=read):
                return P.selected_desktop(P.ROOT,source,raw(self.r),0)[2]
        rec=inspect(self.anchor)
        self.assertEqual(rec['rolling_native'],self.anchor);self.assertEqual(rec['rolling_current'],self.anchor)
        self.assertEqual(rec['history_metadata_review'],prior['history_metadata_review'])
        P.require_product_candidate(self.anchor,rec)
        self.assertRaises(ValueError,inspect,self.anchor,True)
        rec['rolling_native']=P.DESKTOP_BASE;self.assertRaises(ValueError,P.require_product_candidate,self.anchor,rec)
        newer='9'*40
        with patch.object(P,'latest_native_source',return_value=newer) as native:
            self.assertEqual(inspect(newer)['rolling_native'],newer)
            native.assert_called_once_with(P.ROOT,self.anchor,newer,P.sources_delta)
        with patch.object(P,'latest_native_source',side_effect=ValueError('held source')):
            self.assertRaisesRegex(ValueError,'held source',inspect,newer)

    def test_archive_requires_exact_review_and_both_candidate_capabilities(self):
        receipt=raw(self.r);records={P.DESKTOP_RECEIPT:receipt,**self.gates}
        with tempfile.TemporaryDirectory() as d:
            product=Path(d)
            for name,data in records.items():write(product,name,data)
            with patch.object(P,'blob',side_effect=lambda repo,source,name:records.get(name)):
                P.archive_binding(P.ROOT,self.anchor,product,P.ORDINARY,None)
                for name,data in records.items():
                    write(product,name,b'tampered')
                    self.assertRaises(ValueError,P.archive_binding,P.ROOT,self.anchor,product,P.ORDINARY,None)
                    write(product,name,data)
                for name in P.DESKTOP_GATES:
                    (product/name).unlink()
                    self.assertRaises(ValueError,P.archive_binding,P.ROOT,self.anchor,product,P.ORDINARY,None)
                    write(product,name,records[name])

    def test_actual_normal_pr_and_prior_current_native_ci_remain_required(self):
        review=self.graph()
        provider=ExactSdkRepairReview().provider(review['pr'],P.DESKTOP_BASE,self.head,self.anchor,self.tree)
        P.verify_repair_merge(provider.__getitem__,review['pr'],P.DESKTOP_BASE,self.head,self.anchor,self.tree)
        for key,val in (('merged',False),('draft',True),('state','open'),('merge_commit_sha','9'*40)):
            bad=copy.deepcopy(provider);bad['pulls/637'][key]=val
            self.assertRaises(ValueError,P.verify_repair_merge,bad.__getitem__,review['pr'],P.DESKTOP_BASE,self.head,self.anchor,self.tree)
        rec={k:copy.deepcopy(self.prior[2][k]) for k in ('history_metadata_review','history_control_review','sources_repair_review','sources_review','rolling_native','rolling_current')}
        rec['desktop_review']=review;rec['rolling_current']=self.anchor
        with patch.object(P,'verify_sources_merge'),patch.object(P,'verify_sources_repair_review'),patch.object(P,'verify_repair_merge'):
            self.assertRaisesRegex(ValueError,'current desktop candidate native',P.verify_successor_ci,rec)
        rec['rolling_native']=self.anchor
        with patch.object(P,'verify_sources_merge'),patch.object(P,'verify_sources_repair_review'),patch.object(P,'verify_repair_merge'), \
             patch.object(P,'verify_history_metadata_failure'),patch.object(P,'verify_history_recovery'), \
             patch.object(P,'observe_rolling_ci',return_value={'synthetic':1}),patch.object(P,'observe_normal_native',return_value=None):
            self.assertRaisesRegex(ValueError,'predecessor installed native',P.verify_successor_ci,rec)
        # A prior witness is never a substitute for the current native witness.
        with patch.object(P,'verify_sources_merge'),patch.object(P,'verify_sources_repair_review'),patch.object(P,'verify_repair_merge'), \
             patch.object(P,'verify_history_metadata_failure'),patch.object(P,'verify_history_recovery'), \
             patch.object(P,'observe_rolling_ci',return_value={'synthetic':1}), \
             patch.object(P,'observe_normal_native',side_effect=lambda source,_: None if source==self.anchor else {'synthetic':1}), \
             patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'Normal exact-source installed Android QA incomplete',P.verify_successor_ci,rec)



class ExactAppleSuccessorTemplate(unittest.TestCase):
    """Synthetic Git object graph only. Actual protected Apple source pins stay absent."""
    def fixture(self,root):
        import subprocess
        def git(*args,input=None):return subprocess.check_output(['git','-C',str(root),*args],input=input).decode().strip()
        git('init','-q');git('config','user.name','Fixture');git('config','user.email','fixture@example.invalid')
        write(root,P.ROLLING_POLICY,b'prior control');write(root,P.ROLLING_TEST,b'prior tests');write(root,P.DESKTOP_RECEIPT,b'prior protected desktop receipt')
        base=commit(root,'fixture actual prior source');base_tree=git('rev-parse',base+'^{tree}')
        proof_parent=git('commit-tree',base_tree,'-p',base,input=b'fixture reviewed Apple proof parent\n')
        policy={'schema':1,'routes':{}}
        write(root,P.APPLE_SUCCESSOR_CAP,raw({'schema':1,'routes':{r:{'sources':True,'guided':True} for r in P.APPLE_SUCCESSOR_ROUTES}}))
        for route in P.APPLE_SUCCESSOR_ROUTES:
            pin={'sources_evidence':{}}
            for suffix,key,target in (('-host.zip','artifact_sha256',pin),('-provider.json','provider_metadata_sha256',pin),('-sources.zip','artifact_sha256',pin['sources_evidence']),('-sources-provider.json','provider_metadata_sha256',pin['sources_evidence'])):
                data=('synthetic '+route+suffix).encode();write(root,P.APPLE_SUCCESSOR_EVIDENCE+route+suffix,data);target[key]=P.sha(data)
            policy['routes'][route]=pin
        write(root,P.APPLE_SUCCESSOR_POLICY,raw(policy));write(root,'native/apple/fixture.swift',b'exact synthetic native source')
        for path in P.APPLE_SUCCESSOR_INPUTS:
            if not (root/path).exists():write(root,path,b'fixture helper')
        git('add','.');product_tree=git('write-tree');product=git('commit-tree',product_tree,'-p',base,'-p',proof_parent,input=b'fixture Apple product\n');git('checkout','--detach',product);delta=P.changed_bytes(root,base,product)
        write(root,P.ROLLING_POLICY,b'reviewed control');write(root,P.ROLLING_TEST,b'reviewed tests');control=commit(root,'fixture exact control')
        r={'schema':1,'scope':P.APPLE_SUCCESSOR_SCOPE,'base':base,'reviewed_product':product,'product_delta_sha256':P.sources_change_digest(delta),'reviewed_control':control,
            'control_delta_sha256':P.sources_change_digest(P.changed_bytes(root,product,control)), 'pr':639,'android_platforms':P.SOURCES_ALL,'desktop_platforms':P.DESKTOP_PLATFORMS}
        receipt=raw(r);write(root,P.APPLE_SUCCESSOR_RECEIPT,receipt);head=commit(root,'fixture receipt only');tree=git('rev-parse',head+'^{tree}')
        anchor=git('commit-tree',tree,'-p',base,'-p',head,input=b'fixture ordinary merge\n')
        pins={'APPLE_SUCCESSOR_BASE':base,'APPLE_SUCCESSOR_BASE_TREE':base_tree,'APPLE_SUCCESSOR_PRODUCT':product,'APPLE_SUCCESSOR_PRODUCT_TREE':product_tree,'APPLE_SUCCESSOR_PRODUCT_DELTA':r['product_delta_sha256'],'APPLE_SUCCESSOR_PRODUCT_COUNT':len(delta),'APPLE_SUCCESSOR_PROOF_PARENT':proof_parent,'APPLE_SUCCESSOR_PROOF_TREE':base_tree}
        return git,base,product,control,head,anchor,receipt,r,pins

    def test_inactive_and_actual_normal_graph_required(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);git,base,product,control,head,anchor,receipt,r,pins=self.fixture(root)
            with patch.object(P,'APPLE_SUCCESSOR_BASE',None):
                self.assertRaisesRegex(ValueError,'not bound',P.apple_successor_graph,root,anchor,receipt)
            with patch.multiple(P,**pins):
                actual=P.apple_successor_graph(root,anchor,receipt);self.assertEqual(actual['head'],head)
                self.assertRaises(ValueError,P.apple_successor_graph,root,head,receipt)
                bad={**r,'product_delta_sha256':'9'*64};self.assertRaises(ValueError,P.apple_successor_graph,root,anchor,raw(bad))
                bad={**r,'reviewed_control':product};self.assertRaises(ValueError,P.apple_successor_graph,root,anchor,raw(bad))
                bad={**r,'control_delta_sha256':'9'*64};self.assertRaises(ValueError,P.apple_successor_graph,root,anchor,raw(bad))
                with patch.object(P,'APPLE_SUCCESSOR_PRODUCT_TREE','9'*40):self.assertRaises(ValueError,P.apple_successor_graph,root,anchor,receipt)
                with patch.object(P,'APPLE_SUCCESSOR_PROOF_PARENT',base):self.assertRaises(ValueError,P.apple_successor_graph,root,anchor,receipt)
                with patch.object(P,'selected',return_value=(P.PENDING,b'fixture marker',{'desktop_review':{'pr':637},'rolling_current':base,'rolling_native':base})):
                    self.assertRaisesRegex(ValueError,'prior reviewed desktop',P.selected_apple_successor,root,anchor,receipt,0)
                with patch.object(P,'selected',side_effect=lambda *a:(P.PENDING,b'fixture marker',{'desktop_review':{'pr':638},'rolling_current':base,'rolling_native':base})),patch.object(P,'parse_marker',return_value={}),patch.object(P,'requirement_set',return_value=[]):
                    mode,marker,records=P.selected_apple_successor(root,anchor,receipt,0)
                    self.assertEqual(mode,P.PENDING);self.assertEqual(records['rolling_native'],anchor);self.assertEqual(records['rolling_current'],anchor);self.assertEqual(records['apple_successor_review']['prior_native'],base)
                    git('checkout','--detach',anchor);write(root,P.DESKTOP_RECEIPT,b'wrong prior receipt');bad=commit(root,'altered prior desktop binding')
                    self.assertRaisesRegex(ValueError,'Prior reviewed candidate',P.selected_apple_successor,root,bad,receipt,0)
                self.assertFalse(P.sources_delta(['native/apple/fixture.swift']))

    def test_actual_prior_and_current_native_are_not_interchangeable(self):
        base='a'*40;prior='b'*40;current='c'*40
        r={'pr':639,'head':'d'*40,'anchor':current,'tree':'e'*40,'prior_native':prior}
        desktop={'pr':638,'head':'f'*40,'anchor':base,'tree':'a'*40}
        records={'desktop_review':desktop,'apple_successor_review':r,'history_metadata_review':{'anchor':P.DESKTOP_BASE},'rolling_native':prior,'rolling_current':current}
        with patch.object(P,'APPLE_SUCCESSOR_BASE',base),patch.object(P,'verify_repair_merge'),patch.object(P,'observe_rolling_ci',return_value={'fixture':1}),patch.object(P,'observe_normal_native',return_value={'fixture':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'current Apple successor',P.verify_successor_ci,records)
        records['rolling_native']=current
        with patch.object(P,'APPLE_SUCCESSOR_BASE',base),patch.object(P,'verify_repair_merge'),patch.object(P,'observe_rolling_ci',return_value={'fixture':1}),patch.object(P,'observe_normal_native',side_effect=lambda source,_:None if source==prior else {'fixture':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'Apple successor predecessor installed native',P.verify_successor_ci,records)


class ExactAppleProjectionRefresh(unittest.TestCase):
    """Synthetic normal protected merge only; neither signing nor Store admission."""
    def fixture(self,root):
        import subprocess
        def git(*args,input=None):return subprocess.check_output(['git','-C',str(root),*args],input=input).decode().strip()
        git('init','-q');git('config','user.name','Fixture');git('config','user.email','fixture@example.invalid')
        for path in P.APPLE_SUCCESSOR_INPUTS:
            if path!=P.APPLE_SUCCESSOR_POLICY:write(root,path,b'unchanged independent reviewed proof input')
        write(root,P.ROLLING_POLICY,b'prior control');write(root,P.ROLLING_TEST,b'prior tests');write(root,P.APPLE_SUCCESSOR_RECEIPT,b'prior Apple review')
        write(root,'lib/fixture.dart',b'exact application-facing source');write(root,'ios/App.swift',b'ios source');write(root,'macos/App.swift',b'mac source')
        old={r:'a'*64 if i==0 else 'b'*64 for i,r in enumerate(P.APPLE_PROJECTION_PLATFORMS)}
        policy={'schema':1,'routes':{route:{'product_projection_sha256':digest,'host_source':'c'*40,'sources_evidence':{'artifact_sha256':'d'*64}} for route,digest in old.items()}}
        write(root,P.APPLE_SUCCESSOR_POLICY,raw(policy));base=commit(root,'prior Apple parity product')
        values={route:P.sha(P.command(root,'ls-tree','-r','-z',base,'--',*P.APPLE_PROJECTION_PATHS,platform)) for route,platform in P.APPLE_PROJECTION_PLATFORMS.items()}
        for route in values:policy['routes'][route]['product_projection_sha256']=values[route]
        write(root,P.APPLE_SUCCESSOR_POLICY,raw(policy))
        for path in P.APPLE_PROJECTION_PRODUCT_PATHS-{P.APPLE_SUCCESSOR_POLICY}:write(root,path,b'exact note metadata')
        product=commit(root,'only two pins and reviewed release note metadata');delta=P.changed_bytes(root,base,product)
        write(root,P.ROLLING_POLICY,b'exact reviewed control');write(root,P.ROLLING_TEST,b'exact reviewed tests');control=commit(root,'exact receipt control')
        r={'schema':1,'scope':P.APPLE_PROJECTION_SCOPE,'base':base,'reviewed_product':product,'product_delta_sha256':P.sources_change_digest(delta),
            'reviewed_control':control,'control_delta_sha256':P.sources_change_digest(P.changed_bytes(root,product,control)),'pr':641,'android_platforms':P.SOURCES_ALL,'desktop_platforms':P.DESKTOP_PLATFORMS}
        receipt=raw(r);write(root,P.APPLE_PROJECTION_RECEIPT,receipt);head=commit(root,'receipt-only head');tree=git('rev-parse',head+'^{tree}')
        anchor=git('commit-tree',tree,'-p',base,'-p',head,input=b'normal fixture merge\n')
        pins={'APPLE_PROJECTION_BASE':base,'APPLE_PROJECTION_BASE_TREE':git('rev-parse',base+'^{tree}'),'APPLE_PROJECTION_PRODUCT':product,'APPLE_PROJECTION_PRODUCT_TREE':git('rev-parse',product+'^{tree}'),'APPLE_PROJECTION_PRODUCT_DELTA':r['product_delta_sha256'],'APPLE_PROJECTION_OLD':old,'APPLE_PROJECTION_NEW':values}
        return git,base,product,control,head,anchor,receipt,r,pins

    def test_actual_projection_domain_and_exact_semantic_repin(self):
        import importlib.util
        spec=importlib.util.spec_from_file_location('ordinary_candidate_projection_review',P.ROOT/'packaging/apple/ordinary-guided-store-candidate.py')
        helper=importlib.util.module_from_spec(spec);spec.loader.exec_module(helper)
        self.assertEqual(P.APPLE_PROJECTION_PATHS,helper.PROJECTION)
        self.assertEqual(P.APPLE_PROJECTION_PLATFORMS,helper.ROUTES)
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);git,base,product,control,head,anchor,receipt,r,pins=self.fixture(root)
            with patch.multiple(P,**pins):
                P.apple_projection_policy(root,base,product)
                git('checkout','--detach',product)
                policy=P.decode(P.blob(root,product,P.APPLE_SUCCESSOR_POLICY));policy['routes']['ios-testflight']['host_source']='e'*40
                write(root,P.APPLE_SUCCESSOR_POLICY,raw(policy));bad=commit(root,'mutate old runtime proof identity')
                self.assertRaisesRegex(ValueError,'more than the two',P.apple_projection_policy,root,base,bad)
                git('checkout','--detach',product);write(root,'lib/fixture.dart',b'changed product code');bad=commit(root,'changed application bytes')
                self.assertRaisesRegex(ValueError,'actual reviewed product tree',P.apple_projection_policy,root,base,bad)
                git('checkout','--detach',product);write(root,P.APPLE_SUCCESSOR_EVIDENCE+'ios-testflight-host.zip',b'changed evidence');bad=commit(root,'changed runtime archive')
                self.assertRaisesRegex(ValueError,'source/evidence input changed',P.apple_projection_policy,root,base,bad)

    def test_exact_refresh_parent_graph_and_prior_receipts(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);git,base,product,control,head,anchor,receipt,r,pins=self.fixture(root)
            with patch.multiple(P,**pins):
                self.assertEqual(P.apple_projection_graph(root,anchor,receipt)['head'],head)
                self.assertRaises(ValueError,P.apple_projection_graph,root,head,receipt)
                for bad in ({**r,'product_delta_sha256':'9'*64},{**r,'reviewed_control':product},{**r,'control_delta_sha256':'9'*64},{**r,'pr':640}):
                    self.assertRaises(ValueError,P.apple_projection_graph,root,anchor,raw(bad))
                with patch.object(P,'APPLE_PROJECTION_PRODUCT_TREE','9'*40):self.assertRaises(ValueError,P.apple_projection_graph,root,anchor,receipt)
                prior={'apple_successor_review':{'pr':640,'anchor':base},'rolling_current':base,'rolling_native':base}
                with patch.object(P,'selected',return_value=(P.PENDING,b'fixture marker',{**prior,'rolling_native':'e'*40})):
                    self.assertRaisesRegex(ValueError,'prior reviewed Apple',P.selected_apple_projection,root,anchor,receipt,0)
                with patch.object(P,'selected',side_effect=lambda *a:(P.PENDING,b'fixture marker',dict(prior))),patch.object(P,'parse_marker',return_value={}),patch.object(P,'requirement_set',return_value=[]):
                    mode,marker,rec=P.selected_apple_projection(root,anchor,receipt,0)
                    self.assertEqual((mode,marker),(P.PENDING,b'fixture marker'))
                    self.assertEqual(rec['rolling_native'],anchor);self.assertEqual(rec['rolling_current'],anchor);self.assertEqual(rec['apple_projection_review']['prior_native'],base)
                    self.assertEqual(rec['apple_successor_review'],prior['apple_successor_review'])
                    git('checkout','--detach',anchor);write(root,P.APPLE_SUCCESSOR_RECEIPT,b'wrong historical receipt');bad=commit(root,'tamper exact prior Apple review')
                    self.assertRaisesRegex(ValueError,'Prior reviewed candidate',P.selected_apple_projection,root,bad,receipt,0)
                self.assertFalse(P.sources_delta([P.APPLE_SUCCESSOR_POLICY]))

    def test_projection_refresh_requires_predecessor_and_new_current_native(self):
        base='a'*40;current='b'*40
        refresh={'pr':641,'head':'c'*40,'anchor':current,'tree':'d'*40,'prior_native':base}
        # The other prior-review fields are retained by exact source selection.
        rec={'apple_successor_review':{'pr':640,'anchor':base,'head':'e'*40,'tree':'f'*40,'prior_native':'1'*40},'apple_projection_review':refresh,
             'desktop_review':{'pr':638,'head':'2'*40,'anchor':'3'*40,'tree':'4'*40},'history_metadata_review':{'pr':637,'head':'5'*40,'anchor':P.DESKTOP_BASE,'tree':'6'*40},
             'history_control_review':{'head':'7'*40,'anchor':P.HISTORY_MERGED,'tree':'8'*40,'scope':P.HISTORY_SCOPE},
             'sources_repair_review':{'anchor':P.HISTORY_BASE},'sources_review':{'anchor':P.REPAIR_PRIOR,'expected_platforms':P.SOURCES_ALL},
             'rolling_native':base,'rolling_current':current}
        with patch.object(P,'APPLE_PROJECTION_BASE',base),patch.object(P,'verify_repair_merge'),patch.object(P,'verify_history_metadata_failure'),patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',return_value={'fixture':1}),patch.object(P,'observe_normal_native',return_value={'fixture':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'current Apple projection',P.verify_successor_ci,rec)
        rec['rolling_native']=current
        with patch.object(P,'APPLE_PROJECTION_BASE',base),patch.object(P,'verify_repair_merge'),patch.object(P,'verify_history_metadata_failure'),patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',return_value={'fixture':1}),patch.object(P,'observe_normal_native',side_effect=lambda source,_:None if source==base else {'fixture':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'Apple projection predecessor installed native',P.verify_successor_ci,rec)
        with patch.object(P,'APPLE_PROJECTION_BASE',base),patch.object(P,'verify_repair_merge'),patch.object(P,'verify_history_metadata_failure'),patch.object(P,'verify_sources_repair_review'),patch.object(P,'observe_rolling_ci',return_value={'fixture':1}),patch.object(P,'observe_normal_native',side_effect=lambda source,_:None if source==current else {'fixture':1}),patch.object(P,'verify_normal_native_archive'):
            self.assertRaisesRegex(ValueError,'Normal exact-source installed Android QA incomplete',P.verify_successor_ci,rec)

if __name__=='__main__':unittest.main()
