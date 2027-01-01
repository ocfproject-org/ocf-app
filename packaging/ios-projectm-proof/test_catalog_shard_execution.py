# SPDX-License-Identifier: Apache-2.0
"""Portable synthetic tests; never a native selection, package or runner proof."""
import copy
import hashlib
import json
from unittest import mock
from pathlib import Path
import tempfile
import re
import unittest
import zipfile

import catalog_shard_host as H
import test_catalog_shard_contract as OLD

S='a'*40
R=12345
ENV=dict(arch='x86_64',xcode='26.5',xcodeBuild='17F42',sdk='26.5',osBuild='25F1',
    runtime='com.apple.CoreSimulator.SimRuntime.iOS-26-5',runtimeBuild='23F1',
    flutter=H.FLUTTER,projectm=H.PROJECTM,eval=H.EVAL)
ROOT=Path(__file__).resolve().parents[2]


def route_fixture():
    body=f'{H.MARKER_PREFIX}{S} -->'
    pr={'number':H.PR,'draft':True,'state':'open','body':body,
        'head':{'sha':S,'ref':H.BRANCH,'repo':{'full_name':H.REPO}},
        'base':{'repo':{'full_name':H.REPO}}}
    return {'action':'edited','repository':{'full_name':H.REPO},'pull_request':pr,
            'changes':{'body':{'from':'Reviewed held draft'}}},copy.deepcopy(pr)


def metadata_fixture():
    run={'id':R,'run_attempt':1,'head_sha':S,'event':'pull_request','path':H.WORKFLOW,
         'head_repository':{'full_name':H.REPO},'repository':{'full_name':H.REPO},
         'status':'in_progress','conclusion':None,'pull_requests':[{'number':H.PR}]}
    names=['Admit exact held shard route','Build exact marked Intel catalog target',
           *[f'Catalog shard {i}' for i in range(H.SHARDS)],'Aggregate held catalog shards']
    jobs=[{'id':i+1,'run_id':R,'run_attempt':1,'head_sha':S,'name':name,
           'status':'completed','conclusion':'success'} for i,name in enumerate(names)]
    jobs[-1].update(status='in_progress',conclusion=None)
    artifacts=[{'name':H.artifact_name(S,R,i),'id':100+i,'expired':False,'size_in_bytes':1000,
                'digest':'sha256:'+f'{i+1:064x}','workflow_run':{'id':R,'head_sha':S}}
               for i in range(H.SHARDS)]
    artifacts.append({'name':H.artifact_name(S,R),'id':99,'expired':False,'size_in_bytes':2000,
                      'digest':'sha256:'+'f'*64,'workflow_run':{'id':R,'head_sha':S}})
    return run,{'total_count':len(jobs),'jobs':jobs},{'total_count':len(artifacts),'artifacts':artifacts}


def candidate_fixture():
    row=dict(schema=1,source=S,runId=R,runAttempt=1,bundle=H.BUNDLE,environment=ENV,
             environmentSha=H.sha(H.canonical(ENV)),appTreeSha='a'*64,runnerSha='b'*64,
             frameworkSha='c'*64,archiveSha='d'*64)
    row['candidateSha']=H.sha(H.canonical(row))
    return row


def shard_fixtures():
    candidate=candidate_fixture()
    shapes=OLD.fixture()
    rows=[];reports=[]
    for i,shape in enumerate(shapes):
        shape.update(source=S,candidateSha=candidate['candidateSha'],
                     environmentSha=candidate['environmentSha'],sessionId=f'{i+1:064x}')
        native={k:v for k,v in shape.items() if k not in ('driverExit','terminalResponse')}
        native.update(runId=R,runAttempt=1,nativeShardTerminal=True,ordinaryRouteProved=False,
                      continuousRendererProved=False,runtimeQualified=False)
        raw=H.canonical(native);config={k:native[k] for k in H.CONFIG_FIELDS}
        reports.append(raw)
        rows.append(H.seal(native,config,candidate,native['manifestSha'],0,H.sha(raw)))
    return rows,reports,candidate,*metadata_fixture()


class Route(unittest.TestCase):
    def test_exact_live_edit_and_first_attempt(self):
        event,live=route_fixture()
        H.verify_route(event,live,S,R,1,S)
        for mutation in (
            lambda e,l:e.update(action='synchronize'),
            lambda e,l:e['changes']['body'].update({'from':l['body']}),
            lambda e,l:l['head'].update(sha='b'*40),
            lambda e,l:l['head']['repo'].update(full_name='foreign/repo'),
            lambda e,l:l.update(draft=False),
            lambda e,l:l.update(number=574),
            lambda e,l:l.update(body=l['body']+l['body']),
            lambda e,l:l.update(body=l['body']+' <!-- ocf-ios-projectm-intel-diagnostic: queue -->'),
            lambda e,l:l.update(body=l['body']+' changed live'),
        ):
            e,l=route_fixture();mutation(e,l)
            with self.assertRaises(ValueError):H.verify_route(e,l,S,R,1,S)
        with self.assertRaises(ValueError):H.verify_route(event,live,S,R,2,S)
        with self.assertRaises(ValueError):H.verify_route(event,live,S,R,1,'b'*40)

    def test_metadata_token_closed_scope_and_no_redirect(self):
        for value in ('','bad token','x'*300,'ghs_123_bad.part','ghs_123_a.b.c\n','ghs_123_a.b.'+'x'*8192):
            with mock.patch.dict(H.os.environ,{'OCF_CATALOG_METADATA_TOKEN':value},clear=True), mock.patch.object(H.urllib.request,'build_opener') as opener:
                with self.assertRaises(ValueError):H.public_json('pulls/573')
                opener.assert_not_called()
        for synthetic_token in ('ghs_'+'x'*32,'ghs_123_'+'a'*50+'.'+'b'*300+'.'+'c'*400):
            with mock.patch.dict(H.os.environ,{'OCF_CATALOG_METADATA_TOKEN':synthetic_token},clear=True), mock.patch.object(H.urllib.request,'build_opener') as opener:
                with self.assertRaises(ValueError):H.public_json('pulls/574')
                opener.assert_not_called()
                response=opener.return_value.open.return_value.__enter__.return_value
                response.status=200
                response.geturl.return_value='https://api.github.com/repos/'+H.REPO+'/pulls/573'
                response.read.return_value=b'{}'
                self.assertEqual(H.public_json('pulls/573'),{})
                req=opener.return_value.open.call_args.args[0]
                self.assertEqual(req.get_header('Authorization'),'Bearer '+synthetic_token)
                with self.assertRaises(ValueError):H.RejectMetadataRedirect().redirect_request(req,None,302,'',{},'https://other.invalid')
    def test_separate_bounded_workflow_static(self):
        source=(ROOT/H.WORKFLOW).read_text()
        self.assertIn('types: [edited]',source)
        action_refs=re.findall(r'uses:\s+actions/[A-Za-z0-9-]+@([^\s#]+)',source)
        self.assertTrue(action_refs)
        self.assertTrue(all(re.fullmatch('[a-f0-9]{40}',ref) for ref in action_refs))
        self.assertEqual(source.count('actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02'),5)
        self.assertIn("github.event.pull_request.number == 573",source)
        self.assertIn('max-parallel: 2',source)
        self.assertIn('fail-fast: false',source)
        self.assertIn('pull-requests: read',source)
        self.assertIn('actions: read',source)
        self.assertEqual(source.count('OCF_CATALOG_METADATA_TOKEN:'),5)
        for section in source.split('      - ')[1:]:
            if 'OCF_CATALOG_METADATA_TOKEN:' in section:
                for forbidden in ('git clone','flutter build','flutter pub get','run-catalog-shard.sh','unittest discover'):
                    self.assertNotIn(forbidden,section)
        self.assertIn('shard: [0, 1, 2, 3, 4, 5, 6, 7]',source)
        self.assertIn('needs: [route, build, shard]',source)
        self.assertEqual(source.count('flutter build ios'),1)
        self.assertLess(source.index('One strict owned simulator install preflight'),source.index('  shard:\n'))
        self.assertIn('OCF_CATALOG_INSTALL_ONLY: \'1\'',source)
        # Xcode lipo takes input before command; -verify_arch consumes following arguments.
        self.assertIn('xcrun lipo "$app/Runner" -verify_arch x86_64',source)
        self.assertIn('xcrun lipo "$app/Frameworks/projectM.framework/projectM" -verify_arch x86_64',source)
        self.assertNotIn('lipo -verify_arch',source)
        shard=source.split('  shard:\n',1)[1].split('  aggregate:\n',1)[0]
        self.assertNotIn('flutter build ios',shard)
        self.assertEqual(shard.count('"$sdk/bin/flutter" precache --ios'),1)
        self.assertLess(shard.index('"$sdk/bin/flutter" precache --ios'),shard.index('actions/download-artifact'))
        self.assertLess(shard.index('"$sdk/bin/flutter" precache --ios'),shard.index('run-catalog-shard.sh'))
        self.assertIn('run-catalog-shard.sh',shard)
        self.assertNotIn('continue-on-error',source)
        shell=(ROOT/'packaging/ios-projectm-proof/run-catalog-shard.sh').read_text()
        self.assertIn('--total-seconds 1140',shell)
        self.assertLess(shell.index("['xcrun','swiftc'"),shell.index('xcrun simctl create'))
        self.assertIn('--sort-sha "$sort_sha"',shell)
        self.assertIn('timeout=120',shell)
        self.assertIn('--use-existing-app=',shell)
        self.assertIn("for operation in ('shutdown','delete'):",shell)
        self.assertIn("timeout=30",shell)
        self.assertLess(shell.index('failure "$stage/drive.log"'),shell.index("for operation in"))
        target=(ROOT/'packaging/ios-projectm-proof/catalog-shard.dart.in').read_text()
        for token in ('proofSetPackPreset','proofFrame','proofSelectionState','call<8','acceptedPCMFrames',
                      'proofPresetPackSha','proofTexturePackSha','nativeShardTerminal','runtimeQualified\':false'):
            self.assertIn(token,target)
        self.assertNotIn('testWidgets(',source.split('  shard:\n',1)[1])


class RuntimeIdentity(unittest.TestCase):
    def test_exact_ios_26_5_among_other_platforms_and_fail_closed(self):
        ios={'identifier':'com.apple.CoreSimulator.SimRuntime.iOS-26-5','version':'26.5','isAvailable':True,'buildversion':'23F1'}
        tv={**ios,'identifier':'com.apple.CoreSimulator.SimRuntime.tvOS-26-5'}
        watch={**ios,'identifier':'com.apple.CoreSimulator.SimRuntime.watchOS-26-5'}
        old={**ios,'identifier':'com.apple.CoreSimulator.SimRuntime.iOS-26-4','version':'26.4'}
        def invoke(rows):
            def command(*args):
                if args==('uname','-m'):return 'x86_64'
                if args==('xcodebuild','-version'):return 'Xcode 26.5\nBuild version 17F42'
                if args[0]=='git':return H.FLUTTER
                if args==('xcrun','--sdk','iphonesimulator','--show-sdk-version'):return '26.5'
                if args==('xcrun','simctl','list','runtimes','-j'):return json.dumps({'runtimes':rows})
                if args==('sw_vers','-buildVersion'):return '25F1'
                raise AssertionError(args)
            with mock.patch.object(H,'command',side_effect=command):return H.environment('/fixture/flutter')
        self.assertEqual(invoke([tv,ios,watch,old])['runtime'],ios['identifier'])
        for rows in ([tv,watch,old],[ios,ios],[{**ios,'isAvailable':False},tv],[{**ios,'version':'26.4'}]):
            with self.assertRaises(ValueError):invoke(rows)
    def test_environment_preflight_before_expensive_build(self):
        source=(ROOT/'.github/workflows/ios-projectm-catalog-shards-held.yml').read_text()
        self.assertLess(source.index('catalog-environment-preflight.json'),source.index('flutter build ios'))
        self.assertIn('cmp "$RUNNER_TEMP/catalog-environment-preflight.json" "$RUNNER_TEMP/catalog-environment.json"',source)


class CompiledSorter(unittest.TestCase):
    def test_exact_owned_sorter_and_no_foreign_or_changed_binary(self):
        with tempfile.TemporaryDirectory() as td:
            folder=Path(td);raw=folder/'native-response.json';binary=folder/'catalog-shard-sort'
            binary.write_bytes(b'fixture exact compiled bytes');expected=H.file_sha(binary)
            self.assertEqual(H.sealed_sorter(raw,expected),binary)
            with mock.patch.object(H.subprocess,'check_output',return_value=H.canonical(['b','a'])) as run:
                self.assertEqual(H.swift_sort(['b','a'],binary),['b','a'])
                self.assertEqual(run.call_args.args[0],[str(binary)])
            binary.write_bytes(b'changed')
            with self.assertRaises(ValueError):H.sealed_sorter(raw,expected)
            binary.unlink();other=folder/'other';other.write_bytes(b'fixture exact compiled bytes');binary.symlink_to(other)
            with self.assertRaises(ValueError):H.sealed_sorter(raw,expected)


class Candidate(unittest.TestCase):
    def test_exact_bundle_roundtrip_and_wrong_source(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);app=root/'Runner.app';app.mkdir()
            (app/'Runner').write_bytes(b'synthetic executable')
            (app/'Runner').chmod(0o700)
            framework=app/'Frameworks/projectM.framework';framework.mkdir(parents=True)
            (framework/'projectM').write_bytes(b'synthetic framework')
            (app/'empty').write_bytes(b'')
            (app/'relative-link').symlink_to('Runner')
            out=root/'candidate';out.mkdir();row=H.candidate(app,out,S,R,ENV)
            dest=root/'extract';dest.mkdir()
            self.assertEqual(H.extract_candidate(out,dest,S,R,ENV),row)
            self.assertEqual(H.app_identity(dest/'Runner.app'),H.app_identity(app))
            wrong=root/'wrong';wrong.mkdir()
            with self.assertRaises(ValueError):H.extract_candidate(out,wrong,'b'*40,R,ENV)
            (dest/'Runner.app/Runner').write_bytes(b'changed')
            with self.assertRaises(ValueError):H.verify_installed(dest/'Runner.app',row)
            with (out/'Runner.app.tar.gz').open('ab') as f:f.write(b'tamper')
            bad=root/'bad';bad.mkdir()
            with self.assertRaises(ValueError):H.extract_candidate(out,bad,S,R,ENV)
    def test_install_diagnostic_distinguishes_metadata_and_bytes_without_weakening_gate(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);app=root/'Runner.app';app.mkdir();(app/'Runner').write_bytes(b'synthetic executable');(app/'Runner').chmod(0o700)
            framework=app/'Frameworks/projectM.framework';framework.mkdir(parents=True);(framework/'projectM').write_bytes(b'synthetic framework')
            out=root/'candidate';out.mkdir();row=H.candidate(app,out,S,R,ENV);dest=root/'extract';dest.mkdir();H.extract_candidate(out,dest,S,R,ENV)
            installed=dest/'Runner.app';good=root/'good.json';H.verify_installed(installed,row,app,good)
            self.assertTrue(all(H.read_json(good)['equalFields'].values()))
            (installed/'Runner').chmod(0o700);bad=root/'bad.json'
            with self.assertRaises(ValueError):H.verify_installed(installed,row,app,bad)
            receipt=H.read_json(bad);self.assertFalse(receipt['equalFields']['appTreeSha']);self.assertTrue(receipt['equalFields']['runnerSha']);self.assertEqual(receipt['changedFieldCounts'],{'mode':1});self.assertFalse(receipt['nativeShardQualified'])
            (installed/'Runner').write_bytes(b'changed');bytes_bad=root/'bytes.json'
            with self.assertRaises(ValueError):H.verify_installed(installed,row,app,bytes_bad)
            self.assertFalse(H.read_json(bytes_bad)['equalFields']['runnerSha'])

    def test_build_bundle_modes_match_observed_installer_without_identity_exemption(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);app=root/'Runner.app';app.mkdir(mode=0o700)
            (app/'Runner').write_bytes(b'runner');(app/'Runner').chmod(0o700)
            f=app/'Frameworks/projectM.framework';f.mkdir(parents=True,mode=0o700)
            (f/'projectM').write_bytes(b'projectM');(f/'projectM').chmod(0o755)
            (f/'header').write_bytes(b'header');(f/'header').chmod(0o600)
            (app/'link').symlink_to('Runner')
            before=H.app_records(app);after=H.normalize_simulator_bundle_modes(app)
            self.assertEqual([{k:v for k,v in r.items() if k!='mode'} for r in before],[{k:v for k,v in r.items() if k!='mode'} for r in after])
            self.assertEqual((app/'Runner').stat().st_mode&0o777,0o755)
            self.assertEqual((f/'projectM').stat().st_mode&0o777,0o644)
            self.assertEqual((f/'header').stat().st_mode&0o777,0o644)
            self.assertEqual(f.stat().st_mode&0o777,0o755)
            out=root/'candidate';out.mkdir();row=H.candidate(app,out,S,R,ENV);dest=root/'extract';dest.mkdir();H.extract_candidate(out,dest,S,R,ENV)
            H.verify_installed(dest/'Runner.app',row)
            (dest/'Runner.app/Frameworks/projectM.framework/projectM').chmod(0o755)
            with self.assertRaises(ValueError):H.verify_installed(dest/'Runner.app',row)

    def test_link_escape_and_wrong_environment(self):
        with tempfile.TemporaryDirectory() as td:
            app=Path(td)/'Runner.app';app.mkdir()
            (app/'link').symlink_to('../external')
            with self.assertRaises(ValueError):H.app_records(app)
        bad=dict(ENV,arch='arm64')
        with self.assertRaises(ValueError):H.verify_candidate_receipt(candidate_fixture(),S,R,bad)


class Manifest(unittest.TestCase):
    def test_actual_zip_bytes_and_name_membership_fixture(self):
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'mock.zip'
            with zipfile.ZipFile(p,'w') as z:
                z.writestr('prefix/B.milk',b'fixture');z.writestr('prefix/A.milk',b'fixture')
            data=p.read_bytes()
            self.assertEqual(H.archive_names(p,len(data),H.sha(data),'prefix/',2,{'milk'}),['B.milk','A.milk'])
            with self.assertRaises(ValueError):H.archive_names(p,len(data),'a'*64,'prefix/',2,{'milk'})
            self.assertNotEqual(H.manifest_digest(['B.milk','A.milk']),H.manifest_digest(['A.milk','B.milk']))
            with zipfile.ZipFile(p,'w') as z:z.writestr('prefix/../A.milk',b'fixture')
            data=p.read_bytes()
            with self.assertRaises(ValueError):H.archive_names(p,len(data),H.sha(data),'prefix/',1,{'milk'})


class Aggregate(unittest.TestCase):
    def test_complete_supplemental_never_continuity_or_release(self):
        result=H.aggregate(*shard_fixtures())
        self.assertEqual(result['uniqueOrdinals'],552)
        self.assertEqual(result['ordinalVisits'],559)
        self.assertEqual(result['rendererSessions'],8)
        self.assertTrue(result['supplementalNativeShardCoverageObserved'])
        self.assertEqual(result['ordinal487Disposition'],dict(shard=7,ordinal=487,visit=6,precedingOrdinal=486,state='fresh-shard-accepted',lateSameInstanceFailureClosed=False))
        for name in ('runtimeQualified','continuousRendererProved','ordinaryRouteProved',
                     'originalRunSuccessVerified','providerArchiveBytesIndependentlyVerified','releaseAdmitted'):
            self.assertFalse(result[name])
    def test_missing_duplicate_foreign_and_failed_hold(self):
        for mutation in (
            lambda r,n,c,run,j,a:r.pop(),lambda r,n,c,run,j,a:n.pop(),
            lambda r,n,c,run,j,a:r.__setitem__(1,copy.deepcopy(r[0])),
            lambda r,n,c,run,j,a:r[2].update(runId=R+1),
            lambda r,n,c,run,j,a:r[2].update(nativeReportSha='a'*64),
            lambda r,n,c,run,j,a:n.__setitem__(0,n[0]+b' '),
            lambda r,n,c,run,j,a:run.update(head_sha='b'*40),
            lambda r,n,c,run,j,a:run.update(run_attempt=2),
            lambda r,n,c,run,j,a:j['jobs'][2].update(conclusion='failure'),
            lambda r,n,c,run,j,a:j['jobs'][3].update(run_id=R+1),
            lambda r,n,c,run,j,a:a['artifacts'][2]['workflow_run'].update(id=R+1),
            lambda r,n,c,run,j,a:a['artifacts'][2].update(id=a['artifacts'][1]['id']),
            lambda r,n,c,run,j,a:a['artifacts'][2].update(expired=True),
            lambda r,n,c,run,j,a:a['artifacts'].pop(),
        ):
            args=list(shard_fixtures());mutation(*args)
            with self.subTest(mutation=mutation):
                with self.assertRaises(ValueError):H.aggregate(*args)
    def test_native_row_failure_even_if_report_digest_recomputed(self):
        rows,reports,c,*_=shard_fixtures()
        native=json.loads(reports[0]);native['ordinals'][0]['pcmCallsCompleted']=7
        config={k:native[k] for k in H.CONFIG_FIELDS}
        with self.assertRaises(ValueError):H.seal(native,config,c,native['manifestSha'],0,H.sha(H.canonical(native)))
        with self.assertRaises(ValueError):H.seal(native,config,c,native['manifestSha'],1,H.sha(H.canonical(native)))
    def test_last_shard_failure_dispositions_never_prove_487(self):
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'drive.log'
            for checkpoint,state in (
                ('','diagnostic-unavailable'),
                ('OCF shard checkpoint shard=7 ordinal=486 accepted=4 phase=select','checkpoint-before-487'),
                ('OCF shard checkpoint shard=7 ordinal=487 accepted=5 phase=select','checkpoint-at-487-not-terminal'),
                ('OCF shard checkpoint shard=7 ordinal=488 accepted=6 phase=before','checkpoint-reached-later-visit'),
            ):
                p.write_text(checkpoint)
                result=H.failure_checkpoint(p,S,R,7,'driver')
                self.assertEqual(result['ordinal487Disposition']['state'],state)
                self.assertFalse(result['ordinal487Disposition']['lateSameInstanceFailureClosed'])
                self.assertFalse(result['nativeShardQualified'])
    def test_bounded_failure_never_copies_raw_log(self):
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'drive.log'
            p.write_text('private/path/never-returned\nOCF shard checkpoint shard=1 ordinal=68 accepted=0 phase=select\n'
                         'OCF shard checkpoint shard=1 ordinal=69 accepted=1 phase=pcm\n'
                         'OCF shard checkpoint shard=2 ordinal=138 accepted=0 phase=select\n')
            x=H.failure_checkpoint(p,S,R,1,'driver')
            self.assertEqual(x['checkpoint'],{'ordinal':69,'accepted':1,'phase':'pcm'})
            self.assertFalse(x['nativeShardQualified'])
            self.assertNotIn('private',json.dumps(x))


class OwnedHeartbeat(unittest.TestCase):
 def test_exact_native_checkpoint_and_rejected_forgery(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);cfg=root/'.ocf-ios-projectm-catalog-shard.json';p=root/'.ocf-ios-projectm-shard-progress.json'
   log=root/'missing.log';source='a'*40
   c={'schema':1,'source':source,'runId':123,'runAttempt':1,'shard':1,'sessionId':'b'*64,'candidateSha':'c'*64,'environmentSha':'d'*64}
   cfg.write_text(json.dumps(c))
   row={**c,'ordinal':69,'accepted':1,'phase':'pcm'}
   p.write_text(json.dumps(row))
   r=H.failure_checkpoint(log,source,123,1,'driver',cfg)
   self.assertEqual(r['checkpoint'],{'ordinal':69,'accepted':1,'phase':'pcm'})
   self.assertFalse(r['nativeShardQualified'])
   for bad in ({'sessionId':'e'*64},{'source':'f'*40},{'runId':124},{'ordinal':70},{'accepted':True},{'phase':'fake'},{'payload':'private'}):
    p.write_text(json.dumps({**row,**bad}))
    self.assertIsNone(H.failure_checkpoint(log,source,123,1,'driver',cfg)['checkpoint'])
   p.write_text(json.dumps({**row,'ordinal':68,'accepted':0,'phase':'setup-pack'}))
   self.assertEqual(H.failure_checkpoint(log,source,123,1,'driver',cfg)['checkpoint']['phase'],'setup-pack')
   p.write_text(json.dumps({**row,'phase':'setup-pack'}))
   self.assertIsNone(H.failure_checkpoint(log,source,123,1,'driver',cfg)['checkpoint'])
   p.unlink();p.symlink_to(cfg)
   self.assertIsNone(H.failure_checkpoint(log,source,123,1,'driver',cfg)['checkpoint'])

 def test_precise_terminal_and_setup_phases_never_qualify(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);cfg=root/'.ocf-ios-projectm-catalog-shard.json';p=root/'.ocf-ios-projectm-shard-progress.json';log=root/'missing.log';source='a'*40
   c={'schema':1,'source':source,'runId':123,'runAttempt':1,'shard':1,'sessionId':'b'*64,'candidateSha':'c'*64,'environmentSha':'d'*64}
   cfg.write_text(json.dumps(c))
   for phase,ordinal,accepted in [('setup-renderer-id',68,0),('setup-state',68,0),('select-ack',69,1),('select-status',69,1),('select-checks',69,1),('select-frame',69,1),('presets-visited',137,70),('native-close',137,70),('post-close-frame',137,70),('post-close-catalog',137,70),('response-ready',137,70)]:
    p.write_text(json.dumps({**c,'ordinal':ordinal,'accepted':accepted,'phase':phase}));r=H.failure_checkpoint(log,source,123,1,'driver',cfg)
    self.assertEqual(r['checkpoint'],{'ordinal':ordinal,'accepted':accepted,'phase':phase});self.assertFalse(r['nativeShardQualified'])
    p.write_text(json.dumps({**c,'ordinal':ordinal,'accepted':accepted,'phase':phase,'source':'f'*40}));self.assertIsNone(H.failure_checkpoint(log,source,123,1,'driver',cfg)['checkpoint'])
   for phase,ordinal,accepted in [('response-ready',136,70),('native-close',137,69),('select-status',70,1),('setup-state',69,1),('invented',137,70)]:
    p.write_text(json.dumps({**c,'ordinal':ordinal,'accepted':accepted,'phase':phase}));self.assertIsNone(H.failure_checkpoint(log,source,123,1,'driver',cfg)['checkpoint'])

if __name__=='__main__':unittest.main()
