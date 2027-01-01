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

if __name__=='__main__':unittest.main()
