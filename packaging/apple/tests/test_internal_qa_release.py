import importlib.util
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
        self.assertLess(signer.index('internal-qa-asc.py" "$key" preflight'),signer.index('altool --upload-app'))


if __name__ == '__main__':
    unittest.main()
