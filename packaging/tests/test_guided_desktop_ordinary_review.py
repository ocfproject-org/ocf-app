# SPDX-License-Identifier: Apache-2.0
import copy
from pathlib import Path
import runpy
import tempfile
import unittest
M=runpy.run_path(str(Path(__file__).resolve().parents[1]/'guided-desktop-ordinary-review.py'))
G=M['M'];S='a'*40;V='0.1.0-alpha.999';H='b'*64
class Review(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.package=Path(self.tmp.name)/'sample';self.package.write_bytes(b'synthetic package')
    def inputs(self,platform):
        channel='github-linux-deb' if platform=='linux' else 'github-windows-preview'
        sdk=None if platform=='linux' else {'package':'Microsoft.Web.WebView2','version':G['WEBVIEW2_VERSION'],'archive_sha256':G['WEBVIEW2_SHA256'],'signature_receipt_sha256':H}
        review=dict(schema=1,kind='ocf-desktop-guided-build-review',distribution_authorized=False,source=S,channel=channel,platform=platform,version=V,build='999',locale_receipt_sha256=H,frozen_changelog_sha256=H,staged_source_manifest_sha256=H,evidence={k:H for k in G['BUILD_EVIDENCE']},runtime_files={'example':H},sdk=sdk)
        role='deb' if platform=='linux' else 'zip';art={role:dict(sha256=G['hash_file'](self.package),bytes=self.package.stat().st_size)}
        if platform=='windows':art['setup']=dict(sha256=H,bytes=40)
        build=dict(schema=1,kind='held-guided-package-build-only',source=S,platform=platform,version=V,build='999',build_review_sha256=G['digest'](G['canonical'](review)),artifacts=art,packageBuilt=True,actualInstalledGuidedRuntimeVerified=False,productionAdmission=False,distributionAuthorized=False)
        p=dict(samples=2304,lit=300,varied=300,distinct=40,changed=100)
        runtime=dict(schema=1,kind=f'held-{platform}-installed-guided-representative',source=S,passed=True,actualInstalledBytesVerified=True,phase='complete',productionAdmission=False,distributionAuthorized=False,coldAppearanceSaved=True,coldPathsOptionObserved=True,scenes=[dict(scene='stillwater',actions=['save-appearance','hide-show'],pixels=p.copy()),dict(scene='paths',actions=['change-duration','play-pause','seek-reset' if platform=='linux' else 'restart','camera-reset'],pixels=p.copy())])
        if platform=='linux':
            runtime.update(package_sha256=art['deb']['sha256'],appearanceSaved=True,pathsOptionsSaved=True,failureControlDiagnostic=None,pendingFullscreenPixels=None,fullscreenStage='fullscreen-exited',visibilityLifecycleStage='show-observed',viewportGeometryMethod='owned-fullscreen-client',fullscreenWitnesses=[dict(phase=x,clientWidth=1280,clientHeight=1500,chromeHidden=True,restoredControls=True) for x in ('stillwater','paths','cold-appearance','cold-paths')],silentVisualMonitor=dict(samples=32774,peak=0))
        else:runtime.update(artifacts=copy.deepcopy(art),silentVisualMonitor={'samples':100,'peak':0.0,'actualRenderEndpoints':True})
        return build,review,runtime
    def check(self,b,r,u,p):return M['exact_package_review'](self.package,G['canonical'](b),G['canonical'](r),u,source=S,version=V,platform=p)
    def test_exact_package_not_authorization(self):
        for p in ('linux','windows'):
            self.assertFalse(self.check(*self.inputs(p),p)['distribution_authorized'])
    def test_reject_old_package_or_wrong_review(self):
        b,r,u=self.inputs('linux');u['source']='c'*40
        with self.assertRaises(ValueError):self.check(b,r,u,'linux')
        b,r,u=self.inputs('windows');u['artifacts']['setup']['sha256']='c'*64
        with self.assertRaises(ValueError):self.check(b,r,u,'windows')
        b,r,u=self.inputs('linux');self.package.write_bytes(b'changed')
        with self.assertRaises(ValueError):self.check(b,r,u,'linux')
    def test_reject_fake_terminal_and_weak_pixels(self):
        for key,value in [('passed',False),('actualInstalledBytesVerified',False),('phase','stillwater'),('coldPathsOptionObserved',False),('productionAdmission',True)]:
            b,r,u=self.inputs('linux');u[key]=value
            with self.assertRaises(ValueError):self.check(b,r,u,'linux')
        b,r,u=self.inputs('linux');u['scenes'][1]['pixels']['changed']=0
        with self.assertRaises(ValueError):self.check(b,r,u,'linux')
    def test_reject_lifecycle_or_silence_missing(self):
        b,r,u=self.inputs('linux');u['fullscreenWitnesses'][2]['restoredControls']=False
        with self.assertRaises(ValueError):self.check(b,r,u,'linux')
        b,r,u=self.inputs('linux');u['silentVisualMonitor']['peak']=9
        with self.assertRaises(ValueError):self.check(b,r,u,'linux')
    def test_reject_wrong_origin(self):
        row={'expired':False,'digest':'sha256:'+H,'workflow_run':{'id':100},'name':f'ocf-linux-amd64-{S}-100-1'}
        args=dict(source=S,run=100,attempt=1,platform='linux',digest=H);M['origin'](row,**args)
        for k,v in [('expired',True),('digest','sha256:'+'c'*64),('workflow_run',{'id':101}),('name','elsewhere')]:
            bad={**row,k:v}
            with self.assertRaises(ValueError):M['origin'](bad,**args)
    def test_capability_disabled_and_exact_protected_scope_required(self):
        import json
        root=Path(self.tmp.name);p=root/'packaging/ordinary-release-capabilities.json';p.parent.mkdir();p.write_text('{"schema":1}')
        env={'OCF_ORDINARY_GUIDED_REVIEW':'1','GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted',
             'GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'push','GITHUB_REF':'refs/heads/main',
             'GITHUB_SHA':S,'REVIEWED_SOURCE':S,'GITHUB_JOB':'linux','GITHUB_RUN_ATTEMPT':'2',
             'GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/app-release-candidates.yml@refs/heads/main'}
        self.assertFalse(M['protected_build_scope'](root,S,'linux',env))
        p.write_text(json.dumps({'schema':1,'desktop_guided':M['CAPABILITY']}))
        self.assertTrue(M['protected_build_scope'](root,S,'linux',env))
        for key,value in [('GITHUB_EVENT_NAME','pull_request'),('GITHUB_SHA','c'*40),('GITHUB_JOB','windows'),('GITHUB_WORKFLOW_REF','foreign'),('OCF_DESKTOP_GUIDED_HOST_PROOF','1'),('OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE','fake')]:
            self.assertFalse(M['protected_build_scope'](root,S,'linux',{**env,key:value}))
    def test_exact_review_only_event_scope_never_production(self):
        import json
        root=Path(self.tmp.name);p=root/'packaging/ordinary-release-capabilities.json';p.parent.mkdir();p.write_text('{"schema":1}')
        e={'action':'edited','number':634,'repository':{'full_name':'ocfproject-org/ocf-app'},'changes':{'body':{'from':'no prior marker'}},'pull_request':{'number':634,'draft':True,'state':'open','body':f'<!-- ocf-guided-native-proof: linux-package:{S} -->','head':{'repo':{'full_name':'ocfproject-org/ocf-app'},'ref':'supervisor/guided-desktop-ordinary-admission-20270101','sha':S},'base':{'repo':{'full_name':'ocfproject-org/ocf-app'},'ref':'main'}}}
        event_path=root/'event.json';event_path.write_text(json.dumps(e))
        env={'OCF_ORDINARY_GUIDED_REHEARSAL':'1','GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'pull_request','GITHUB_REF':'refs/pull/634/merge','GITHUB_HEAD_REF':'supervisor/guided-desktop-ordinary-admission-20270101','REVIEWED_SOURCE':S,'GITHUB_JOB':'linux-package','GITHUB_RUN_ATTEMPT':'1','GITHUB_EVENT_PATH':str(event_path),'GITHUB_WORKFLOW_REF':'ocfproject-org/ocf-app/.github/workflows/guided-desktop-native-proof.yml@refs/pull/634/merge'}
        self.assertTrue(M['review_only_scope'](root,S,'linux',env));self.assertFalse(M['protected_build_scope'](root,S,'linux',env))
        for key,val in [('GITHUB_HEAD_REF','foreign'),('GITHUB_REF','refs/heads/main'),('GITHUB_JOB','windows-package'),('GITHUB_RUN_ATTEMPT','2'),('OCF_ORDINARY_GUIDED_REVIEW','1'),('OCF_DESKTOP_GUIDED_ADMISSION_RECORD','fake')]:
            self.assertFalse(M['review_only_scope'](root,S,'linux',{**env,key:val}))
        e['pull_request']['head']['sha']='b'*40;event_path.write_text(json.dumps(e));self.assertFalse(M['review_only_scope'](root,S,'linux',env))
        p.write_text(json.dumps({'schema':1,'desktop_guided':M['CAPABILITY']}));self.assertFalse(M['review_only_scope'](root,S,'linux',env))

    def test_exact_guided_archive_members_and_no_unmarked_extra(self):
        b,r,u=self.inputs('linux');r['runtime_files']={'example':G['digest'](b'asset')}
        assets={'example':b'asset','admission-summary.json':G['candidate_summary'](r)}
        prefix='usr/lib/ocf-preview/data/ocf_guided/'
        rows=[(prefix.rstrip('/'),None,True,False,0)]+[(prefix+n,n,False,True,len(v)) for n,v in assets.items()]
        M['verify_guided_members'](rows,lambda n,size:assets[n],prefix,r)
        for altered in (rows[:-1],rows+[rows[1]],rows+[('other/data/ocf_guided/example','example',False,True,5)],[(prefix+'example','example',False,False,5),rows[1]]):
            with self.assertRaises(ValueError):M['verify_guided_members'](altered,lambda n,size:assets[n],prefix,r)
    def test_windows_silence_and_linux_rollback_required(self):
        b,r,u=self.inputs('windows');u['silentVisualMonitor']['actualRenderEndpoints']=False
        with self.assertRaises(ValueError):self.check(b,r,u,'windows')
        row={'schema':1,'source':S,'version':V,'package_sha256':H,'baseline_version':M['LINUX_BASELINE_VERSION'],'baseline_sha256':M['LINUX_BASELINE_SHA256'],'actual_downgrade_verified':True,'actual_upgrade_verified':True,'synthetic_profile_unchanged':True}
        M['validate_linux_rollback'](row,S,V,H)
        with self.assertRaises(ValueError):M['validate_linux_rollback']({**row,'actual_downgrade_verified':False},S,V,H)
if __name__=='__main__':unittest.main()
