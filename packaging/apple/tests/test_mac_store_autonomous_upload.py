"""Exact one-shot Mac upload fixtures: no credentials or network."""
import contextlib
import base64
import json
import urllib.error
import urllib.parse
import importlib.util
import io
import os
from pathlib import Path
import unittest
from unittest import mock

P=Path(__file__).resolve().parents[1]
def load(name):
    s=importlib.util.spec_from_file_location(name,P/(name+'.py'))
    m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m
u=load('mac-store-autonomous-upload')
a=load('mac-store-autonomous-asc')
ENV={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':u.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':u.REPO+'/'+u.WORKFLOW+'@refs/heads/main','OCF_MAC_UPLOAD_SCOPE':'mac-store-autonomous-upload-295','OCF_MAC_UPLOAD_ENABLED':'true','OCF_REVIEWED_SHA':u.PRODUCT,'OCF_APPLE_BUILD_NUMBER':'295','OCF_APPLE_VERSION':'0.1.0','OCF_APPROVED_WORKFLOW_SHA':'a'*40,'GITHUB_SHA':'a'*40,'GITHUB_RUN_ID':'123'}

class Admission(unittest.TestCase):
    def test_policy_actual_pinned_receipt(self):
        self.assertEqual(u.admission(ENV,check=False)['proof_run']['id'],52053187564)
    def test_bad_context_and_other_lanes(self):
        for name,value in [('GITHUB_RUN_ATTEMPT','2'),('GITHUB_REF','refs/heads/other'),('OCF_MAC_UPLOAD_ENABLED','false'),('OCF_REVIEWED_SHA','b'*40),('OCF_APPLE_BUILD_NUMBER','296'),('GITHUB_SHA','b'*40),('OCF_IOS_AUTONOMOUS_UPLOAD_ENABLED','true'),('OCF_MAC_SIGNED_PROOF_ENABLED','true')]:
            with self.subTest(name=name), self.assertRaises(ValueError):u.admission(dict(ENV,**{name:value}),check=False)
    def test_reservation_separate_record_and_run_bound(self):
        row=u.row(ENV)
        self.assertEqual(row['platform'],'MAC_OS');self.assertEqual(row['audience'],'APP_STORE_ELIGIBLE')
        self.assertNotEqual(u.canonical(row),u.canonical(u.row(dict(ENV,GITHUB_RUN_ID='124'))))
        self.assertEqual(row['private_signed_proof_job'],160949166569)
    def test_existing_burn_never_reused(self):
        with mock.patch.object(u,'immutable'),mock.patch.object(u,'remote_ref',return_value='b'*40),mock.patch.object(u,'git') as git:
            with self.assertRaises(ValueError):u.reserve(ENV)
            git.assert_not_called()
    def test_atomic_creation_requires_new_tag(self):
        completed=mock.Mock(returncode=0,stdout=b'c'*40+b'\n')
        typ=mock.Mock(returncode=0,stdout=b'blob\n')
        notnew=mock.Mock(returncode=0,stdout=b'=\told:ref\t[up to date]\n')
        with mock.patch.object(u,'immutable'),mock.patch.object(u,'remote_ref',return_value=None),mock.patch.object(u,'git',side_effect=[completed,typ,notnew]):
            with self.assertRaises(ValueError):u.reserve(ENV)
    def test_reserved_readback_rejects_wrong_run(self):
        typ=mock.Mock(stdout=b'blob\n')
        content=mock.Mock(stdout=u.canonical(u.row(dict(ENV,GITHUB_RUN_ID='124'))))
        with mock.patch.object(u,'immutable'),mock.patch.object(u,'remote_ref',return_value='b'*40),mock.patch.object(u,'git',side_effect=[mock.Mock(),typ,content]):
            with self.assertRaises(ValueError):u.verify_reserved(ENV)
    def test_native_wrapper_retains_exact_proved_helpers(self):
        orig=(P/'mac-app-store-signed-proof.sh').read_text()
        new=(P/'mac-store-autonomous-signing.sh').read_text()
        self.assertIn(orig[orig.index('# Diagnose the exact'):orig.index('case "${1:-}" in')],new)
        self.assertEqual(new.count('xcrun altool --upload-app'),1)
        self.assertEqual(new.count('xcrun altool --validate-app'),1)
    def test_workflow_separates_writer_and_apple_secrets(self):
        w=(P.parents[1]/'.github/workflows/apple-mac-store-autonomous-upload.yml').read_text()
        reservation=w.split('  reserve-once:',1)[1].split('  signed-upload:',1)[0]
        self.assertIn('contents: write',reservation)
        self.assertNotIn('secrets.',reservation)
        self.assertNotIn('environment:',reservation)
        signer=w.split('  signed-upload:',1)[1]
        self.assertIn('needs: [public-stage, reserve-once]',signer)
        self.assertIn('environment: apple-mac-store-autonomous',signer)
        self.assertNotIn('contents: write',signer)
        self.assertNotIn('secrets.APPLE_LISTING',w)
        self.assertEqual(signer.count('packaging/apple/mac-store-autonomous-signing.sh upload'),1)

APP_ROW={'id':a.APP,'type':'apps','attributes':{'bundleId':'org.ocfproject.ocf'}}
def upload(platform='MAC_OS',version='0.1.0',build='295'):
    return {'type':'buildUploads','id':'upload-1','attributes':{'platform':platform,'cfBundleShortVersionString':version,'cfBundleVersion':build}}
def build(audience='APP_STORE_ELIGIBLE',state='VALID'):
    return {'type':'builds','id':'build-1','attributes':{'version':'295','buildAudienceType':audience,'processingState':state,'expired':False}}
def history(key,path,params):
    if path=='/v1/apps':return [APP_ROW]
    if path=='/v1/builds':
        assert params['filter[preReleaseVersion.platform]']=='MAC_OS'
        return []
    if path.endswith('/betaGroups'):return []
    if path.endswith('/buildUploads'):
        assert params['filter[platform]']=='MAC_OS'
        return []
    raise AssertionError(path)

class Provider(unittest.TestCase):
    def test_empty_authoritative_history(self):
        with contextlib.redirect_stdout(io.StringIO()):a.preflight(None,history)
    def test_completed_or_pending_never_overwritten(self):
        for path,rows in [('/v1/builds',[build()]),('/v1/apps/'+a.APP+'/buildUploads',[upload()])]:
            def read(key,p,params):return rows if p==path else history(key,p,params)
            with self.assertRaises(ValueError):a.preflight(None,read)
    def test_both_scope_failures_require_genuine_authoritative_response(self):
        def read(key,path,params):
            if path.endswith('/buildUploads'):raise a.asc.ScopeMismatch('rejected')
            return history(key,path,params)
        with self.assertRaises(ValueError):a.preflight(None,read,authoritative=lambda _:(_ for _ in ()).throw(ValueError('unavailable')))
        with contextlib.redirect_stdout(io.StringIO()):a.preflight(None,read,authoritative=lambda _:[])
        with self.assertRaises(ValueError):a.preflight(None,read,authoritative=lambda _:[upload()])
    def test_documented_scope_code_is_narrow(self):
        exact={'errors':[{'status':'403','code':'FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE'}]}
        self.assertTrue(a.asc.exact_scope_error(403,exact))
        for status,body in [(401,exact),(403,{'errors':[{'status':'403','code':'FORBIDDEN'}]}),(403,{'errors':[{'status':'403','code':'FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE'},{'status':'403','code':'FORBIDDEN'}]})]:
            self.assertFalse(a.asc.exact_scope_error(status,body))
    def test_non_scope_failure_on_either_path_never_falls_back(self):
        for initial_scope in (False,True):
            def read(key,path,params):
                if path.endswith('/relationships/buildUploads'):raise ValueError('unrelated auth rejection')
                if path.endswith('/buildUploads'):
                    if initial_scope:raise a.asc.ScopeMismatch('specific scope rejection')
                    raise ValueError('unrelated auth rejection')
                return history(key,path,params)
            fallback=mock.Mock()
            with self.assertRaises(ValueError):a.preflight(None,read,authoritative=fallback)
            fallback.assert_not_called()
    def test_short_unscoped_token_is_exact_and_never_logged(self):
        der=b'0\x06\x02\x01\x01\x02\x01\x02'
        sign=mock.Mock(return_value=mock.Mock(stdout=der))
        token=a.unscoped_token(Path('synthetic-key'),now=1000,sign=sign,env={'OCF_APPLE_API_KEY_ID':'AAAAAAAAAA','OCF_APPLE_API_ISSUER':'11111111-1111-1111-1111-111111111111'})
        decode=lambda s:json.loads(base64.urlsafe_b64decode(s+'='*((-len(s))%4)))
        header,claims,_=token.split('.')
        self.assertEqual(decode(header),{'typ':'JWT','alg':'ES256','kid':'AAAAAAAAAA'})
        self.assertEqual(decode(claims),{'iss':'11111111-1111-1111-1111-111111111111','iat':1000,'exp':1060,'aud':'appstoreconnect-v1'})
    def test_authoritative_exact_request_and_complete_json(self):
        class Response(io.BytesIO):
            status=200
        def read(request,timeout):
            self.assertEqual(timeout,25);self.assertEqual(request.get_method(),'GET')
            url=urllib.parse.urlsplit(request.full_url)
            self.assertEqual((url.scheme,url.netloc,url.path),('https','api.appstoreconnect.apple.com',f'/v1/apps/{a.APP}/buildUploads'))
            self.assertEqual(urllib.parse.parse_qs(url.query),{'filter[platform]':['MAC_OS'],'fields[buildUploads]':[a.FIELDS],'limit':['100']})
            self.assertEqual(request.headers['Authorization'],'Bearer synthetic')
            return Response(json.dumps({'data':[],'links':{},'meta':{'paging':{'total':0}}}).encode())
        self.assertEqual(a.authoritative_pending(None,open_request=read,token=lambda _:'synthetic'),[])
        for payload in ({'data':[]},{'data':[],'links':{'next':'https://example.invalid'},'meta':{'paging':{'total':0}}},{'data':[],'links':{},'meta':{'paging':{'total':1}}}):
            with self.assertRaises(ValueError):a.authoritative_pending(None,open_request=lambda *_args,**_kw:Response(json.dumps(payload).encode()),token=lambda _:'synthetic')
    def test_authoritative_denial_and_redirect_fail_closed(self):
        def denied(request,timeout):
            raise urllib.error.HTTPError(request.full_url,403,'denied',{},None)
        with self.assertRaises(ValueError):a.authoritative_pending(None,open_request=denied,token=lambda _:'synthetic')
        with self.assertRaises(ValueError):a.asc.NoRedirect().redirect_request(None,None,302,None,{},'https://example.invalid')
        def redirect(request,timeout):
            return a.asc.NoRedirect().redirect_request(request,None,302,None,{},'https://example.invalid')
        with self.assertRaises(ValueError):a.authoritative_pending(None,open_request=redirect,token=lambda _:'synthetic')
    def test_relationship_fallback_distinguishes_platform(self):
        def read(key,path,params):
            if path.endswith('/relationships/buildUploads'):return [{'type':'buildUploads','id':'upload-1'}]
            if path.endswith('/buildUploads'):raise a.asc.ScopeMismatch('rejected')
            return history(key,path,params)
        with contextlib.redirect_stdout(io.StringIO()):a.preflight(None,read,lambda *_:{'data':upload('IOS')})
        with self.assertRaises(ValueError):a.preflight(None,read,lambda *_:{'data':upload('MAC_OS')})
    def test_auto_or_public_groups_stop(self):
        for attrs in [{'hasAccessToAllBuilds':True,'publicLinkEnabled':False,'isInternalGroup':True},{'hasAccessToAllBuilds':False,'publicLinkEnabled':True,'isInternalGroup':False}]:
            def read(key,path,params):return [{'type':'betaGroups','attributes':attrs}] if path.endswith('betaGroups') else history(key,path,params)
            with self.assertRaises(ValueError):a.preflight(None,read)
    def test_actual_store_eligible_is_distinct_from_internal(self):
        def read(key,path,params):return [build()] if path=='/v1/builds' else history(key,path,params)
        with contextlib.redirect_stdout(io.StringIO()) as out:a.audience(None,read)
        self.assertIn('APP_STORE_ELIGIBLE_VALID',out.getvalue())
        def bad(key,path,params):return [build('INTERNAL_ONLY')] if path=='/v1/builds' else history(key,path,params)
        with self.assertRaises(ValueError):a.audience(None,bad)
    def test_timeout_does_not_confirm_upload(self):
        t=iter([0,1,301])
        with self.assertRaises(ValueError):a.audience(None,history,clock=lambda:next(t),sleep=lambda _:None)

if __name__=='__main__':unittest.main()
