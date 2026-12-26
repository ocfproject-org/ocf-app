import importlib.util
import datetime as dt
import contextlib
import io
import os
from pathlib import Path
import sys
import unittest

APPLE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(APPLE))


def load(name):
    spec = importlib.util.spec_from_file_location(name, APPLE / (name + '.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


admission = load('internal-qa-admission')
release = load('internal-qa-release')
asc = load('internal-qa-asc')


class InternalQaTest(unittest.TestCase):
    def env(self):
        control = 'a' * 40
        return {'GITHUB_ACTIONS':'true', 'GITHUB_REPOSITORY':'ocfproject-org/ocf-app',
                'GITHUB_EVENT_NAME':'workflow_dispatch', 'GITHUB_REF':'refs/heads/main',
                'GITHUB_REF_PROTECTED':'true', 'OCF_INTERNAL_QA_ENABLED':'true',
                'OCF_INTERNAL_QA_SCOPE':'owner-only-ios', 'OCF_REVIEWED_SHA':admission.SOURCE,
                'OCF_APPLE_VERSION':'0.1.0', 'OCF_APPLE_BUILD_NUMBER':'285',
                'OCF_APPROVED_WORKFLOW_SHA':control, 'GITHUB_SHA':control,
                'OCF_APPLE_BUNDLE_ID':admission.BUNDLE, 'OCF_APPLE_TEAM_ID':admission.TEAM}

    def test_exact_candidate_only(self):
        env = self.env()
        self.assertEqual(admission.validate(env), 'a'*40)
        for key in env:
            with self.subTest(key=key), self.assertRaises(ValueError):
                admission.validate(dict(env, **{key:'wrong'}))

    def test_internal_marker_is_nonnegotiable(self):
        opts={'method':'app-store-connect','destination':'export','signingStyle':'manual',
              'manageAppVersionAndBuildNumber':False}
        self.assertIs(release.internal_options(opts)['testFlightInternalTestingOnly'], True)
        self.assertNotIn('testFlightInternalTestingOnly', opts)
        for key in opts:
            with self.assertRaises(ValueError):
                release.internal_options(dict(opts, **{key:'wrong'}))
        info={'TFInternalTestingOnly': True, 'CFBundleName':'OCF', 'CFBundleDisplayName':'OCF', 'DTXcodeBuild':'17F42'}
        release.check_internal_info(info)
        for key in info:
            with self.assertRaises(ValueError):
                release.check_internal_info(dict(info, **{key:False}))
        for bad in ('true',1,None):
            with self.assertRaises(ValueError):
                release.check_internal_info(dict(info, TFInternalTestingOnly=bad))

    def test_build_number_and_tester_scope(self):
        asc.check_unused([{'attributes':{'version':'284'}}])
        for number in ('285','286','bad'):
            with self.assertRaises(ValueError):
                asc.check_unused([{'attributes':{'version':number}}])
        asc.check_pending_uploads([{'attributes':{'platform':'IOS','cfBundleShortVersionString':'0.1.0','cfBundleVersion':'284'}}])
        with self.assertRaises(ValueError):
            asc.check_pending_uploads([{'attributes':{'platform':'IOS','cfBundleShortVersionString':'0.1.0','cfBundleVersion':'285'}}])
        asc.check_groups([{'attributes':{'hasAccessToAllBuilds':False,'publicLinkEnabled':False}}])
        for attrs in ({}, {'hasAccessToAllBuilds':True}, {'hasAccessToAllBuilds':False,'publicLinkEnabled':True}):
            with self.assertRaises(ValueError):
                asc.check_groups([{'attributes':attrs}])

    def test_scope_matches_exact_filtered_get(self):
        self.assertEqual(asc.scope_entry('/v1/apps', {'filter[bundleId]':asc.BUNDLE, 'fields[apps]':'bundleId', 'limit':'2'}),
                         'GET /v1/apps?filter[bundleId]=org.ocfproject.ocf&fields[apps]=bundleId')
        self.assertEqual(asc.scope_entry('/v1/apps/123/betaGroups', {'fields[betaGroups]':'hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup','limit':'200'}),
                         'GET /v1/apps/123/betaGroups?fields[betaGroups]=hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup')
        self.assertEqual(asc.scope_entry('/v1/builds', {'filter[app]':'123','filter[preReleaseVersion.version]':'0.1.0','filter[preReleaseVersion.platform]':'IOS','fields[builds]':'version,processingState,buildAudienceType,expired','filter[version]':'285','limit':'200','cursor':'pagination','sort':'version'}),
                         'GET /v1/builds?filter[app]=123&filter[preReleaseVersion.version]=0.1.0&filter[preReleaseVersion.platform]=IOS&fields[builds]=version,processingState,buildAudienceType,expired&filter[version]=285')
        self.assertEqual(asc.scope_entry('/v1/apps/123/buildUploads', {'filter[platform]':'IOS','fields[buildUploads]':'cfBundleShortVersionString,cfBundleVersion,platform','limit':'100'}),
                         'GET /v1/apps/123/buildUploads?filter[platform]=IOS&fields[buildUploads]=cfBundleShortVersionString,cfBundleVersion,platform')
        with self.assertRaises(ValueError):
            asc.scope_entry('/v1/users')

    def observation(self):
        env = self.env()
        now = dt.datetime(2026, 12, 26, 4, 30, tzinfo=dt.timezone.utc)
        env['OCF_OWNER_UPLOAD_OBSERVATION'] = ('IOS|0.1.0|285|' + admission.SOURCE + '|' + env['GITHUB_SHA'] + '|ALL_STATUSES_CLEAR|NO_COMPETING_UPLOADER')
        env['OCF_OWNER_UPLOAD_OBSERVED_AT_UTC'] = '2026-12-26T04:10:00Z'
        return env, now

    def test_only_precise_scope_error(self):
        obj={'errors':[{'status':'403','code':'FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE'}]}
        self.assertTrue(asc.exact_scope_error(403,obj))
        for status, bad in ((401,obj),(403,{}),(403,{'errors':[{'status':'403','code':'FORBIDDEN_ERROR'}]}),
                            (403,{'errors':obj['errors']+[{'status':'403','code':'OTHER'}]}), (403,{'errors':['unknown']})):
            self.assertFalse(asc.exact_scope_error(status,bad))

    def test_owner_observation_exact_scope_and_freshness(self):
        env, now = self.observation()
        asc.verify_owner_observation(env,now)
        for key, bad in (('OCF_REVIEWED_SHA','b'*40),('OCF_APPROVED_WORKFLOW_SHA','b'*40),('OCF_APPLE_BUILD_NUMBER','286'),
                         ('OCF_APPLE_VERSION','1.0.0'),('OCF_OWNER_UPLOAD_OBSERVATION',''),
                         ('OCF_OWNER_UPLOAD_OBSERVATION',env['OCF_OWNER_UPLOAD_OBSERVATION'].replace('IOS|','MAC_OS|')),
                         ('OCF_OWNER_UPLOAD_OBSERVATION',env['OCF_OWNER_UPLOAD_OBSERVATION'].replace('NO_COMPETING_UPLOADER','UNKNOWN')),
                         ('OCF_OWNER_UPLOAD_OBSERVED_AT_UTC','2026-12-26T03:59:59Z'),
                         ('OCF_OWNER_UPLOAD_OBSERVED_AT_UTC','2026-12-26T04:30:01Z'),
                         ('OCF_OWNER_UPLOAD_OBSERVED_AT_UTC','2026-02-31T04:10:00Z'),
                         ('OCF_OWNER_UPLOAD_OBSERVED_AT_UTC','2026-12-26T04:10:00+00:00')):
            with self.subTest(key=key,bad=bad), self.assertRaises(ValueError):
                asc.verify_owner_observation(dict(env, **{key:bad}), now)

    def test_pending_upload_primary_authority_and_two_scope_errors(self):
        env, now = self.observation()
        old = {'attributes':{'platform':'IOS','cfBundleShortVersionString':'0.1.0','cfBundleVersion':'284'}}
        collision = {'attributes':dict(old['attributes'],cfBundleVersion='285')}
        captured = io.StringIO()
        def scope(*args): raise asc.ScopeMismatch('fixture')
        def denied(*args): raise ValueError('unknown 403')
        def primary_rows(rows): return lambda *args: rows
        def fallback_rows(rows):
            def call(key,path,params):
                if '/relationships/' not in path: raise asc.ScopeMismatch('fixture')
                return rows
            return call
        with contextlib.redirect_stdout(captured):
            # Fresh owner UI observation cannot override a primary collision.
            with self.assertRaises(ValueError):
                asc.query_pending_uploads(None,'123',env,lambda: now,read_list=primary_rows([collision]))
            # Actual complete primary result works without owner observation.
            asc.query_pending_uploads(None,'123',{},lambda: now,read_list=primary_rows([old]))
            # Complete relationship list also overrides the observation.
            asc.query_pending_uploads(None,'123',{},lambda: now,read_list=fallback_rows([]))
            detail={'data':{'type':'buildUploads','id':'fixture-id','attributes':collision['attributes']}}
            with self.assertRaises(ValueError):
                asc.query_pending_uploads(None,'123',env,lambda: now,read_list=fallback_rows([{'type':'buildUploads','id':'fixture-id'}]),read_one=lambda *args:detail)
            # Known record whose detail cannot be read must never use manual fallback.
            with self.assertRaises(asc.ScopeMismatch):
                asc.query_pending_uploads(None,'123',env,lambda: now,read_list=fallback_rows([{'type':'buildUploads','id':'fixture-id'}]),read_one=scope)
            # Non-scope, stale, or missing evidence cannot pass.
            with self.assertRaises(ValueError):
                asc.query_pending_uploads(None,'123',env,lambda: now,read_list=denied)
            with self.assertRaises(ValueError):
                asc.query_pending_uploads(None,'123',{},lambda: now,read_list=scope)
            with self.assertRaises(ValueError):
                asc.query_pending_uploads(None,'123',dict(env,OCF_OWNER_UPLOAD_OBSERVED_AT_UTC='2026-12-26T03:50:00Z'),lambda: now,read_list=scope)
            asc.query_pending_uploads(None,'123',env,lambda: now,read_list=scope)
        report=captured.getvalue()
        self.assertIn('PENDING_UPLOAD_HISTORY_API_VERIFIED',report)
        self.assertIn('PENDING_UPLOAD_HISTORY_OWNER_UI_OBSERVATION',report)
        self.assertIn('not automated absence',report)

    def test_der_signature(self):
        self.assertEqual(asc.der_to_jose(bytes.fromhex('3006020101020102')), b'\0'*31+b'\1'+b'\0'*31+b'\2')
        for bad in (b'', bytes.fromhex('3006020181020102'), bytes.fromhex('3006020101020002')):
            with self.assertRaises(ValueError):
                asc.der_to_jose(bad)

    def test_existing_production_hold_and_workflow_separation(self):
        base = APPLE.parents[1]
        workflow=(base/'.github/workflows/apple-internal-qa-ios.yml').read_text()
        self.assertIn('environment: apple-testflight',workflow)
        self.assertIn('github.ref_protected',workflow)
        self.assertIn('APPLE_IOS_INTERNAL_QA_SIGNING_ENABLED',workflow)
        self.assertIn('APPLE_IOS_INTERNAL_QA_UPLOAD_ENABLED',workflow)
        self.assertIn('owner_pending_upload_observed_at_utc',workflow)
        self.assertIn('owner_pending_upload_observation',workflow)
        self.assertIn('reviewed_workflow_sha == github.sha',workflow)
        self.assertIn('referencing==0.37.0',workflow)
        self.assertLess(workflow.index('pip install'),workflow.index('stage-production.sh'))
        self.assertNotIn('pull_request:',workflow)
        self.assertNotIn('APPLE_SIGNING_ENABLED',workflow)
        self.assertNotIn('APPLE_UPLOAD_ENABLED',workflow)
        self.assertIn('parser.exit(1,', (APPLE/'production-readiness.py').read_text())
        self.assertIn('parser.exit(1,', (APPLE/'mac-app-store-readiness.py').read_text())
        signer=(APPLE/'internal-qa-signing.sh').read_text()
        self.assertIn('cmp "$assets/CHANGELOG.md"',signer)
        self.assertIn('codesign --verify --deep --strict',signer)
        self.assertIn('internal-qa-asc.py" "$key" preflight',signer)
        self.assertIn('internal-qa-asc.py" "$key" audience',signer)
        self.assertLess(signer.index('internal-qa-asc.py" "$key" preflight'),signer.index('altool --validate-app'))
        self.assertGreater(signer.rindex('internal-qa-asc.py" "$key" preflight'),signer.index('altool --validate-app'))
        self.assertLess(signer.rindex('internal-qa-asc.py" "$key" preflight'),signer.index('altool --upload-app'))


if __name__ == '__main__':
    unittest.main()
