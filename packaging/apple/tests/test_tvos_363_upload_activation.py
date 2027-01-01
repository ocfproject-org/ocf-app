"""Synthetic fixtures for exact genuine-proof activation preparation only."""
import copy
import hashlib
import importlib
import importlib.util
import json
from pathlib import Path
import sys
import subprocess
import unittest

ROOT=Path(__file__).resolve().parents[3]
D=ROOT/'packaging/apple/tvos-release-draft'
sys.path.insert(0,str(D));sys.path.insert(0,str(ROOT/'packaging'))
spec=importlib.util.spec_from_file_location('prepare363',D/'prepare-363-upload-activation.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
a=m.a
N=importlib.import_module('sync-repository-changelog')
C='a'*40;AFTER='b'*40;H='c'*64
PROOF_CONTROL='9fe950f38b6678f9e2485a61020bd9cbfc919a3f'
def historical(path):
    return subprocess.check_output(['git','-C',str(ROOT),'show',PROOF_CONTROL+':'+path])
class Activation363(unittest.TestCase):
    def fixture(self):
        p=json.loads(historical('packaging/apple/tvos-release-draft/policy.json'))
        c=p['candidate'];run,job,artifact=123,124,125
        signed={'source':c['source'],'workflow':C,'run':run,'mode':'proof','app':a.APP,'platform':a.PLATFORM,
                'version':'1.0','build':'363','signed_archive_verified':True,'signed_payload_verified':True,
                'provider_upload_verified':False,'ipa_sha256':H}
        fixed={'xcode_version':'26.5','xcode_build':'17F42','altool_version':'26.40.1 (174001)','platform_flag':'--platform','platform':'appletvos','validate_form':'--validate-app <file>','upload_form':'--upload-app -f <file>','api_key_flag':'--api-key','api_issuer_flag':'--api-issuer','output_format':'json','identity_flags':['--apple-id','--bundle-id','--bundle-version','--bundle-short-version-string'],'provider_public_id':'NOT_REQUIRED_FOR_JWT'}
        names=['xcode-version','altool-path','general-help','validate-help','upload-help','installed-man','xcode-man']
        probes=[{'probe':n,'exit_code':1 if n in ('validate-help','upload-help') else 0,'bytes':10,'sha256':H,'timed_out':False,'truncated':False} for n in names]
        w=dict(fixed,probes=probes)
        general='Version 26.40.1 (174001)\naltool --validate-app <file>\naltool --upload-app -f <file>\n--api-key <string>\n--api-issuer <id>\n--output-format {xml | json | normal}'
        manual='-t, --platform {macos | ios | appletvos | visionos}\n--validate-app <file>\n--bundle-id\n--apple-id\n--bundle-version\n--bundle-short-version-string\nusing username/app-password authentication'
        lines=[]
        for probe in probes:
            n=probe['probe'];usage=general if n=='general-help' else manual if n in ('installed-man','xcode-man') else 'public fixture'
            lines.extend(['Z TVOS_PUBLIC_ALTOOL_USAGE_BEGIN '+json.dumps(probe),*('Z '+x for x in usage.splitlines()),'Z TVOS_PUBLIC_ALTOOL_USAGE_END '+n])
        raw=('\n'.join(lines+['Z TVOS_PUBLIC_ALTOOL_USAGE_CAPTURE_COMPLETE informational_private_proof_no_provider_operation'])+'\n').encode()
        review={'schema':2,'build':'363','source':c['source'],'workflow':C,'run':run,'job':job,
                'evidence_access':'INDEPENDENT_AUTHORIZED_REVIEWED_LOG','raw_job_log_sha256':hashlib.sha256(raw).hexdigest(),'raw_job_log_bytes':len(raw),'witness':w}
        data={'actions/runs/123':{'id':run,'path':a.WORKFLOW,'head_sha':C,'head_branch':'main','event':'workflow_dispatch','run_attempt':1,'status':'completed','conclusion':'success'},
              'actions/jobs/124':{'id':job,'run_id':run,'head_sha':C,'name':'signed-candidate','status':'completed','conclusion':'success',
                                  'steps':[{'name':n,'conclusion':'success'} for n in m.REQUIRED_STEPS]},
              'actions/artifacts/125':{'id':artifact,'name':'tvos-private-signed-proof-receipt','expired':False,'digest':'sha256:'+H,'workflow_run':{'id':run}}}
        return p,review,raw,signed,data
    def actual(self,p,w,raw,signed,data):
        return m.actual_proof(p,C,123,124,125,H,w,read=lambda q:data[q],artifact_read=lambda *_:signed,read_log=lambda _:raw)
    def test_verified_proof_and_capability_required(self):
        p,w,raw,signed,data=self.fixture();proof=self.actual(p,w,raw,signed,data)
        self.assertEqual(proof['build'],'363')
        for mutate in ('failed','upload','missing-capability','bad-artifact','wrong-run'):
            pp,ww,rr,ss,dd=self.fixture()
            if mutate=='failed':dd['actions/runs/123']['conclusion']='failure'
            if mutate=='upload':ss['provider_upload_verified']=True
            if mutate=='missing-capability':dd['actions/jobs/124']['steps'].pop(0)
            if mutate=='bad-artifact':dd['actions/artifacts/125']['expired']=True
            if mutate=='wrong-run':dd['actions/jobs/124']['run_id']=999
            with self.assertRaises(ValueError):self.actual(pp,ww,rr,ss,dd)
        with self.assertRaises(ValueError):self.actual(p,w,b'wrong log',signed,data)
        bad=copy.deepcopy(w);bad['witness']['platform']='ios'
        with self.assertRaises(ValueError):self.actual(p,bad,raw,signed,data)
    def test_exact_control_only_fixture_rejects_product_or_receipt_drift(self):
        p,w,raw,signed,data=self.fixture();proof=self.actual(p,w,raw,signed,data)
        before={k:historical(k) for k in a.SIGNED_CONTROL_FILES}
        # Historical activation fixture must use actual reviewed 363 upload bytes, not the next build's diagnostic changes.
        after={k:subprocess.check_output(['git','-C',str(ROOT),'show','18e9dd627c30f0e6c0e131b0e1b85336c3da83d0:'+k]) for k in a.SIGNED_CONTROL_FILES}
        after[a.WORKFLOW]=subprocess.check_output(['git','-C',str(ROOT),'show','18e9dd627c30f0e6c0e131b0e1b85336c3da83d0:packaging/apple/tvos-release-draft/apple-tvos-store-autonomous.yml.in'])
        # An additional reviewed control-comment change is allowed in this
        # synthetic fixture; native/payload construction remains exact.
        after[a.SIGNED_CONTROL_FILES[-1]]+=b'\n# fixture exact new control\n'
        manifest=(ROOT/'tvos/distribution/PrivacyInfo.xcprivacy').read_bytes()
        result=m.prepare(p,proof,w,before,after,manifest)
        loc=json.loads(historical('release-notes/localized-fragments.json'));old_loc=copy.deepcopy(loc)
        note,new_loc=m.note_projection(loc)
        self.assertEqual(set(new_loc['fragments'][m.KEY]['locales']),{'es','pt-BR','fr','zh-Hans'})
        self.assertTrue(all(old_loc['fragments'][k]==v for k,v in new_loc['fragments'].items() if k!=m.KEY))
        files={(C,k):v for k,v in before.items()}|{(AFTER,k):v for k,v in after.items()}
        directory='packaging/apple/tvos-release-draft/'
        files[(C,directory+'policy.json')]=m.json_bytes(p)
        for k,v in result.items():files[(AFTER,directory+k)]=v
        files[(AFTER,directory+'apple-tvos-store-autonomous.yml.in')]=after[a.WORKFLOW]
        files[(C,'release-notes/localized-fragments.json')]=m.json_bytes(old_loc)
        files[(AFTER,'release-notes/localized-fragments.json')]=m.json_bytes(new_loc)
        files[(AFTER,'release-notes/fragments/'+m.KEY)]=note
        files[(p['candidate']['source'],'tvos/distribution/PrivacyInfo.xcprivacy')]=manifest
        for path in ('.github/workflows/apple-tvos-product-rehearsal.yml',
                     '.github/workflows/apple-tvos-release-draft-fixtures.yml',
                     '.github/workflows/apple-tvos-protected-candidate-proof.yml'):
            old=historical(path)
            files[(C,path)]=old
            files[(AFTER,path)]=old.replace(b'          persist-credentials: false\n',b'          fetch-depth: 0\n          persist-credentials: false\n',1)
        def reader(*args):
            if args[0]=='diff':return ('\n'.join(sorted(N.TVOS_363_UPLOAD_CONTROL_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1);return files[(ref,path)]
        self.assertTrue(N.is_exact_tvos_363_store_upload_control(reader,C,AFTER))
        for path in ('lib/main.dart','native/engine.cpp','tvos/product/OCFTVProduct.swift','android/app/build.gradle.kts'):
            self.assertFalse(N.is_exact_tvos_363_store_upload_control(lambda *args:reader(*args)+path.encode()+b'\n' if args[0]=='diff' else reader(*args),C,AFTER))
        k=(AFTER,directory+'altool-capability-363.json');orig=files[k];files[k]=b'{}'
        self.assertFalse(N.is_exact_tvos_363_store_upload_control(reader,C,AFTER));files[k]=orig
        k=(AFTER,a.SIGNED_CONTROL_FILES[2]);files[k]+=b' changed'
        self.assertFalse(N.is_exact_tvos_363_store_upload_control(reader,C,AFTER))
        broken=dict(after);broken[a.SIGNED_CONTROL_FILES[2]]+=b'changed'
        with self.assertRaises(ValueError):m.prepare(p,proof,w,before,broken,manifest)
if __name__=='__main__':unittest.main()
