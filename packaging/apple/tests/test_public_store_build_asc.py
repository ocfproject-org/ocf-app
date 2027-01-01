"""Public Store 1.0 provider observation fixtures. No network or credentials."""
import importlib.util
from pathlib import Path
import unittest

p=Path(__file__).resolve().parents[1]/'public-store-build-asc.py'
s=importlib.util.spec_from_file_location('public_store_build',p)
m=importlib.util.module_from_spec(s);s.loader.exec_module(m)


def row(n='362',state='VALID',audience=m.AUDIENCE,expired=False):
    return {'type':'builds','id':'build-'+n,'attributes':{'version':n,'processingState':state,
        'buildAudienceType':audience,'expired':expired,'usesNonExemptEncryption':False}}


def upload(p,n='362',v='1.0'):
    return {'type':'buildUploads','id':'upload-'+n,'attributes':{'platform':p,'cfBundleShortVersionString':v,'cfBundleVersion':n}}


def fixture(p,builds=(),uploads=(),groups=(),state='PREPARE_FOR_SUBMISSION',version='1.0',selected=None):
    def read(key,path,query):
        if path=='/v1/apps':return [{'type':'apps','id':m.APP,'attributes':{'bundleId':m.BUNDLE}}]
        if path.endswith('/appStoreVersions'):
            assert query['filter[platform]']==p and query['filter[versionString]']=='1.0'
            return [{'type':'appStoreVersions','id':m.VERSIONS[p],'attributes':{'platform':p,'versionString':version,
                'appStoreState':state,'releaseType':'AFTER_APPROVAL'}}]
        if path.endswith('/betaGroups'):return list(groups)
        if path=='/v1/builds':
            assert query['filter[preReleaseVersion.platform]']==p and query['filter[preReleaseVersion.version]']=='1.0'
            return list(builds)
        if path.endswith('/buildUploads'):
            assert query['filter[platform]']==p
            return list(uploads)
        raise AssertionError(path)
    def one(key,path,query):
        assert path==f'/v1/appStoreVersions/{m.VERSIONS[p]}/build'
        return {'data':selected}
    return read,one


class PublicStore(unittest.TestCase):
    def test_exact_draft_and_history_is_not_upload_authorization(self):
        for p in m.VERSIONS:
            with self.subTest(platform=p):
                read,_=fixture(p,uploads=[upload(p,'294','0.1.0')])
                out=m.preflight(None,p,'362',read)
                self.assertEqual(out['version_record_id'],m.VERSIONS[p]);self.assertFalse(out['upload_authorized'])
                for bad in (fixture(p,builds=[row()])[0],fixture(p,uploads=[upload(p)])[0],fixture(p,version='0.1.0')[0],
                            fixture(p,state='IN_REVIEW')[0],fixture(p,groups=[{'type':'betaGroups','id':'g',
                                'attributes':{'hasAccessToAllBuilds':True,'publicLinkEnabled':False}}])[0]):
                    with self.assertRaises(ValueError):m.preflight(None,p,'362',bad)

    def test_denied_history_and_unresolved_reservation_are_not_clear(self):
        read,_=fixture('IOS')
        def denied(key,path,q):
            if path.endswith('/buildUploads'):raise m.asc.ScopeMismatch('fixture')
            return read(key,path,q)
        observed=m.preflight(None,'IOS','362',denied)
        self.assertFalse(observed['history_checked'])
        self.assertTrue(observed['processed_history_checked'])
        self.assertEqual(observed['pending_history_status'],'BOTH_EXACT_SCOPE_MISMATCHES')
        self.assertTrue(observed['exclusive_ledger_required'])
        self.assertFalse(observed['upload_authorized'])
        def wrong_error(key,path,q):
            if path.endswith('/buildUploads'):raise ValueError('generic access failed')
            return read(key,path,q)
        with self.assertRaises(ValueError):m.preflight(None,'IOS','362',wrong_error)
        def denied_processed(key,path,q):
            if path=='/v1/builds':raise m.asc.ScopeMismatch('fixture')
            return denied(key,path,q)
        with self.assertRaises(ValueError):m.preflight(None,'IOS','362',denied_processed)
        # Relationship read remains mandatory fallback when available. Its
        # authoritative collision cannot be replaced by unknown.
        def relationship(key,path,q):
            if path.endswith('/relationships/buildUploads'):
                return [{'type':'buildUploads','id':'upload-362'}]
            if path.endswith('/buildUploads'):raise m.asc.ScopeMismatch('fixture')
            return read(key,path,q)
        def detail(key,path,q):
            self.assertEqual(path,'/v1/buildUploads/upload-362')
            return {'data':upload('IOS','362')}
        with self.assertRaises(ValueError):m.preflight(None,'IOS','362',relationship,one=detail)
        observed=m.preflight(None,'IOS','363',relationship,one=detail)
        self.assertTrue(observed['history_checked'])
        self.assertEqual(observed['pending_history_status'],'AUTHORITATIVE_RECONCILED')
        def detail_denied(key,path,q):raise m.asc.ScopeMismatch('detail unavailable')
        with self.assertRaises(ValueError):m.preflight(None,'IOS','362',relationship,one=detail_denied)
        with self.assertRaises(ValueError):m.preflight(None,'IOS','362',read,('361',))
        read=fixture('IOS',builds=[row('361')])[0]
        self.assertTrue(m.preflight(None,'IOS','362',read,('361',))['history_checked'])
        with self.assertRaises(ValueError):m.preflight(None,'IOS','362',read,('362',))

    def test_only_valid_eligible_unexpired_build_counts_and_attachment_is_exact(self):
        for p in m.VERSIONS:
            for b,eligible in ((row(),True),(row(audience='INTERNAL_ONLY'),False),(row(state='PROCESSING'),False),(row(expired=True),False)):
                read,one=fixture(p,builds=[b],selected=b)
                out=m.observe(None,p,'362',read,one)
                self.assertEqual(out['eligible'],eligible);self.assertTrue(out['attached']);self.assertFalse(out['submission_authorized'])
            read,one=fixture(p,builds=[row()],selected=row('361'))
            self.assertFalse(m.observe(None,p,'362',read,one)['attached'])
            read,one=fixture(p)
            self.assertEqual(m.observe(None,p,'362',read,one)['processing'],'NOT_OBSERVED')

    def test_after_send_actual_audience_only_and_pending_no_retry(self):
        for platform in m.VERSIONS:
            read,_=fixture(platform,builds=[row()])
            result=m.await_eligible(None,platform,'362',read,clock=lambda:0,sleep=lambda _:None)
            self.assertEqual(result['audience'],m.AUDIENCE)
            self.assertTrue(result['eligible'])
            for bad in (row(audience='INTERNAL_ONLY'),row(state='FAILED'),row(expired=True)):
                read,_=fixture(platform,builds=[bad])
                with self.assertRaises(ValueError):
                    m.await_eligible(None,platform,'362',read,clock=lambda:0,sleep=lambda _:None)
            read,_=fixture(platform,builds=[row(state='PROCESSING',audience=None)])
            stamps=iter([0,1,300])
            result=m.await_eligible(None,platform,'362',read,clock=lambda:next(stamps),sleep=lambda _:None)
            self.assertEqual(result['processing'],'PENDING_OR_NOT_OBSERVED');self.assertFalse(result['eligible'])

    def test_path_scope_is_fixed_get_only(self):
        for p in m.VERSIONS:
            path=f'/v1/appStoreVersions/{m.VERSIONS[p]}/build'
            self.assertEqual(m.scope_entry(path),'GET '+path)
        self.assertEqual(m.scope_entry(f'/v1/apps/{m.APP}/relationships/buildUploads'),f'GET /v1/apps/{m.APP}/relationships/buildUploads')
        self.assertEqual(m.scope_entry('/v1/buildUploads/valid-123'),'GET /v1/buildUploads/valid-123')
        for bad in ('/v1/buildUploads/../users','/v1/users','/v1/apps/123/buildUploads','/v1/appStoreVersions/unapproved/build'):
            with self.assertRaises(ValueError):m.scope_entry(bad)

    def test_standing_upload_can_observe_active_review_but_not_replace_or_release(self):
        for platform in m.VERSIONS:
            read,_=fixture(platform,state='WAITING_FOR_REVIEW')
            with self.assertRaises(ValueError):m.draft(None,platform,read)
            self.assertEqual(m.draft(None,platform,read,upload_only=True),m.VERSIONS[platform])
            read,_=fixture(platform,state='READY_FOR_DISTRIBUTION')
            with self.assertRaises(ValueError):m.draft(None,platform,read,upload_only=True)
