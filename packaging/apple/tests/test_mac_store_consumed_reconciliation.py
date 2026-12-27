"""Credential-free exact old provider history and no-write transport fixtures."""
import importlib.util
import io
import json
from pathlib import Path
import unittest
from unittest import mock
import urllib.error
import urllib.parse

P=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('reconcile',P/'mac-store-consumed-reconciliation.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
U='fixture-upload';F='fixture-file'
ENV={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':m.u.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch',
     'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
     'GITHUB_WORKFLOW_REF':m.u.REPO+'/'+m.WORKFLOW+'@refs/heads/main',
     'OCF_MAC_RECONCILIATION_ENABLED':'true','OCF_MAC_RECONCILIATION_SCOPE':'mac-store-consumed-reconciliation-295',
     'OCF_REVIEWED_SHA':m.u.PRODUCT,'OCF_APPLE_BUILD_NUMBER':'295','OCF_APPLE_VERSION':m.u.VERSION,
     'OCF_APPROVED_WORKFLOW_SHA':'a'*40,'GITHUB_SHA':'a'*40,'GITHUB_RUN_ID':'100'}
def collection(rows):
    return {'data':rows,'links':{'next':None},'meta':{'paging':{'total':len(rows)}}}
def fixture():
    attrs={'cfBundleShortVersionString':m.u.VERSION,'cfBundleVersion':'295','platform':'MAC_OS'}
    fileattrs={'assetType':'ASSET_DESCRIPTION','fileSize':m.FILE_SIZE,'sourceFileChecksums':{'fixture':'private-value'},
               'assetDeliveryState':{'state':'FAILED','warnings':[],'errors':[
                   {'code':'90242','description':'private data /path email@example.net'},
                   {'code':90255,'description':'private value'}]}}
    file={'id':F,'type':'buildUploadFiles','attributes':fileattrs}
    return {'app':collection([{'id':m.u.APP,'type':'apps','attributes':{'bundleId':m.asc.BUNDLE}}]),
            'groups':collection([]),'builds':collection([]),
            'uploads':collection([{'id':U,'type':'buildUploads','attributes':attrs}]),
            'upload':{'data':{'id':U,'type':'buildUploads','attributes':dict(attrs,createdDate=m.CREATED,uploadedDate=None,
                       state={'state':'AWAITING_UPLOAD','errors':[],'infos':[],'warnings':[]}),
                       'relationships':{'build':{'data':None}}},'included':[]},
            'files':collection([file]),'file_links':collection([{'id':F,'type':'buildUploadFiles'}]),
            'file':{'data':file}}

class Reconcile(unittest.TestCase):
    def setUp(self):
        self.patch=mock.patch.multiple(m,UPLOAD_HASH=m.digest(U),FILE_HASH=m.digest(F))
        self.patch.start();self.addCleanup(self.patch.stop)
    def test_context(self):
        self.assertEqual(m.admission(ENV,check=False),'a'*40)
        for k,v in [('OCF_MAC_UPLOAD_ENABLED','true'),('OCF_MAC_VALIDATION_ENABLED','true'),
                    ('GITHUB_RUN_ATTEMPT','2'),('OCF_REVIEWED_SHA','b'*40),('OCF_APPLE_BUILD_NUMBER','296')]:
            with self.assertRaises(ValueError):m.admission(dict(ENV,**{k:v}),check=False)
    def run_fixture(self,rows):
        out=[];ledger=mock.Mock()
        report=m.reconcile(None,read=lambda _key,kind,_uid=None:rows[kind],ledger=ledger,emit=out.append)
        self.assertNotIn('private',out[0]);self.assertNotIn(U,out[0]);self.assertNotIn(F,out[0])
        self.assertNotIn('example.net',out[0]);return report,ledger
    def test_exact_prior_failed_description_reconciles_without_claiming_absent_bytes(self):
        report,ledger=self.run_fixture(fixture())
        self.assertTrue(report['old_record_reconciled'])
        self.assertEqual(report['file_error_codes'],['90242','90255'])
        self.assertTrue(report['partial_bytes_unknown'])
        self.assertEqual(ledger.call_count,2)
        candidate={'build':310,'platform':'MAC_OS','version':m.u.VERSION,'source':'b'*40,'app':m.u.APP}
        self.assertTrue(m.fresh_candidate_precondition(candidate,report,True))
        for changed in (dict(candidate,build=295),dict(candidate,source=m.u.PRODUCT),dict(candidate,version='1.0')):
            with self.assertRaises(ValueError):m.fresh_candidate_precondition(changed,report,True)
        with self.assertRaises(ValueError):m.fresh_candidate_precondition(candidate,report,False)
        with self.assertRaises(ValueError):m.fresh_candidate_precondition(candidate,dict(report,file_state='UNKNOWN'),True)
    def test_all_unknown_and_changed_states_hold(self):
        changes=[lambda x:x['upload']['data']['relationships']['build'].pop('data'),
                 lambda x:x['upload']['data']['attributes'].__setitem__('uploadedDate','2026-12-27T00:00:00Z'),
                 lambda x:x['upload']['data']['attributes']['state'].__setitem__('warnings',None),
                 lambda x:x['upload']['data']['attributes']['state'].__setitem__('state','FAILED'),
                 lambda x:x['file']['data']['attributes']['assetDeliveryState'].__setitem__('state','COMPLETE'),
                 lambda x:x['file']['data']['attributes']['assetDeliveryState'].__setitem__('errors',[{'code':'90242'}]),
                 lambda x:x['file']['data']['attributes']['assetDeliveryState'].__setitem__('warnings',[{'code':'99999'}]),
                 lambda x:x['file']['data']['attributes'].__setitem__('assetType','ASSET'),
                 lambda x:x['file']['data']['attributes'].__setitem__('sourceFileChecksums',{}),
                 lambda x:x['file_links']['meta']['paging'].__setitem__('total',2),
                 lambda x:x['builds']['data'].append({'type':'builds','id':'unreviewed'}),
                 lambda x:x['uploads']['data'][0].__setitem__('id','unreviewed'),
                 lambda x:x['uploads']['data'].append({'type':'buildUploads','id':'unreviewed'})]
        for change in changes:
            rows=fixture();change(rows)
            report,_=self.run_fixture(rows)
            self.assertFalse(report['old_record_reconciled'])
    def test_race_recheck(self):
        rows=fixture();seen=0
        def read(_key,kind,_uid=None):
            nonlocal seen
            if kind=='builds':
                seen+=1
                if seen==2:return collection([{'id':'new'}])
            return rows[kind]
        report=m.reconcile(None,read=read,ledger=lambda:None,emit=lambda _:None)
        self.assertFalse(report['old_record_reconciled'])
    def test_exact_safe_read_and_only_documented_scope_fallback(self):
        calls=[]
        class Response(io.BytesIO):status=200
        def open_req(req,timeout):
            self.assertEqual(timeout,25);self.assertEqual(req.get_method(),'GET')
            url=urllib.parse.urlsplit(req.full_url)
            self.assertEqual((url.scheme,url.netloc,url.path),('https','api.appstoreconnect.apple.com','/v1/buildUploadFiles/'+F))
            self.assertEqual(urllib.parse.parse_qs(url.query),{'fields[buildUploadFiles]':[m.FILE_FIELDS]})
            calls.append(req.headers['Authorization'])
            if len(calls)==1:
                raise urllib.error.HTTPError(req.full_url,403,'scope',{},io.BytesIO(json.dumps({'errors':[{'status':'403','code':'FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE'}]}).encode()))
            return Response(b'{}')
        self.assertEqual(m.get_exact(None,'file',F,open_request=open_req,scoped=lambda *_:'scoped',unscoped=lambda _:'fresh'),{})
        self.assertEqual(calls,['Bearer scoped','Bearer fresh'])
        with self.assertRaises(ValueError):m.get_exact(None,'file','unreviewed',open_request=open_req,scoped=lambda *_:'scoped')
        calls.clear()
        def denied(req,timeout):
            raise urllib.error.HTTPError(req.full_url,403,'scope',{},io.BytesIO(b'{"errors":[{"status":"403","code":"FORBIDDEN"}]}'))
        fallback=mock.Mock()
        with self.assertRaises(ValueError):m.get_exact(None,'file',F,open_request=denied,scoped=lambda *_:'scoped',unscoped=fallback)
        fallback.assert_not_called()
    def test_stage_and_schema_diagnostics_remain_closed(self):
        rows=fixture()
        rows['upload']['data']['attributes']['createdDate']='unreviewed-private-value'
        report,_=self.run_fixture(rows)
        self.assertEqual(report['stage'],'UPLOAD_DETAIL_IDENTITY')
        self.assertEqual(report['hold_reason'],'SCHEMA_OR_WITNESS_HELD')
        self.assertTrue(report['detail_identity_match'])
        self.assertTrue(report['detail_build_match'])
        self.assertFalse(report['detail_created_date_match'])
        self.assertFalse(report['old_record_reconciled'])
        rows=fixture()
        rows['upload']['data']['type']='unreviewed-private-type'
        report,_=self.run_fixture(rows)
        self.assertEqual(report['stage'],'UPLOAD_DETAIL_SCHEMA')
        self.assertFalse(report['detail_identity_match'])
        self.assertFalse(report['old_record_reconciled'])
    def test_http_hold_diagnostics_are_allowlisted(self):
        rows=fixture();out=[]
        def read(key,kind,uid=None):
            if kind=='upload':
                raise m.ReadFailure('HTTP_REJECTED',403,['FORBIDDEN','private-value'],'UNSCOPED_AFTER_EXACT_SCOPE_REJECTION')
            return rows[kind]
        report=m.reconcile(None,read=read,ledger=lambda:None,emit=out.append)
        self.assertFalse(report['old_record_reconciled'])
        self.assertEqual(report['stage'],'UPLOAD_DETAIL_GET')
        self.assertEqual(report['http_status'],403)
        self.assertEqual(report['http_codes'],['FORBIDDEN'])
        self.assertEqual(report['http_auth'],'UNSCOPED_AFTER_EXACT_SCOPE_REJECTION')
        self.assertNotIn('private',out[0])
        def fail(req,timeout):
            raise urllib.error.HTTPError(req.full_url,400,'private',{},io.BytesIO(b'{"errors":[{"code":"PARAMETER_ERROR.INVALID","detail":"private"},{"code":"private-value"}]}'))
        with self.assertRaises(m.ReadFailure) as caught:
            m.get_exact(None,'upload',U,open_request=fail,scoped=lambda *_:'scoped')
        self.assertEqual(caught.exception.status,400)
        self.assertEqual(caught.exception.codes,['PARAMETER_ERROR.INVALID'])
        self.assertEqual(caught.exception.auth,'SCOPED')
        self.assertNotIn('private',str(caught.exception))
    def test_only_exact_historical_detail_500_retries_fresh_scoped_token(self):
        calls=[];backoff=[];scoped=mock.Mock(side_effect=['a','b','c'])
        unscoped=mock.Mock()
        class Response(io.BytesIO):status=200
        def accept_third(req,timeout):
            calls.append((req.get_method(),req.full_url,req.headers['Authorization']))
            if len(calls)<3:raise urllib.error.HTTPError(req.full_url,500,'private',{},io.BytesIO(b'{}'))
            return Response(b'{}')
        self.assertEqual(m.get_exact(None,'upload',U,open_request=accept_third,scoped=scoped,
                                     unscoped=unscoped,sleep=backoff.append),{})
        self.assertEqual(backoff,[2,4])
        self.assertEqual([a for _,_,a in calls],['Bearer a','Bearer b','Bearer c'])
        self.assertEqual(len({(method,url) for method,url,_ in calls}),1)
        self.assertEqual(scoped.call_count,3);unscoped.assert_not_called()
    def test_500_exhaustion_and_no_scope_downgrade(self):
        def error(req,_timeout):
            raise urllib.error.HTTPError(req.full_url,500,'private',{},io.BytesIO(b'{}'))
        def fail(req,timeout):return error(req,timeout)
        for kind,uid,retries in [('upload',U,2),('file',F,0),('builds',None,0)]:
            scoped=mock.Mock(return_value='fresh');unscoped=mock.Mock();sleep=mock.Mock()
            with self.assertRaises(m.ReadFailure) as e:
                m.get_exact(None,kind,uid,open_request=fail,scoped=scoped,unscoped=unscoped,sleep=sleep)
            self.assertEqual(e.exception.status,500)
            self.assertEqual(e.exception.retry_count,retries)
            self.assertEqual(scoped.call_count,retries+1)
            self.assertEqual(sleep.call_count,retries)
            unscoped.assert_not_called()
        def denied(req,timeout):
            raise urllib.error.HTTPError(req.full_url,503,'private',{},io.BytesIO(b'{}'))
        sleep=mock.Mock()
        with self.assertRaises(m.ReadFailure):
            m.get_exact(None,'upload',U,open_request=denied,scoped=lambda *_:'fresh',sleep=sleep)
        sleep.assert_not_called()
    def test_unscoped_after_exact_scope_error_never_retries_500(self):
        count=0
        def read(req,timeout):
            nonlocal count
            count+=1
            if count==1:
                raise urllib.error.HTTPError(req.full_url,403,'private',{},io.BytesIO(b'{"errors":[{"status":"403","code":"FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE"}]}'))
            raise urllib.error.HTTPError(req.full_url,500,'private',{},io.BytesIO(b'{}'))
        unscoped=mock.Mock(return_value='fresh');sleep=mock.Mock()
        with self.assertRaises(m.ReadFailure) as e:
            m.get_exact(None,'upload',U,open_request=read,scoped=lambda *_:'scoped',unscoped=unscoped,sleep=sleep)
        self.assertEqual(e.exception.auth,'UNSCOPED_AFTER_EXACT_SCOPE_REJECTION')
        self.assertEqual(count,2);unscoped.assert_called_once();sleep.assert_not_called()
    def test_workflow_has_no_writer_or_signing(self):
        w=(P.parents[1]/m.WORKFLOW).read_text()
        for x in ('contents: write','--upload-app','altool','APPLE_DISTRIBUTION_P12','APPLE_MAC_INSTALLER'):
            self.assertNotIn(x,w)
        self.assertIn('environment: apple-mac-store-autonomous',w)

if __name__=='__main__':unittest.main()
