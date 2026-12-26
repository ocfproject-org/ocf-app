from pathlib import Path
import json
import unittest

ROOT=Path(__file__).resolve().parents[3]

class WorkflowBoundaryTests(unittest.TestCase):
    def test_default_hold_and_no_shared_environment_mutation(self):
        cfg=json.loads((ROOT/'packaging/apple/autonomous-qa-policy.json').read_text())
        self.assertEqual(cfg['schema'],1);self.assertIsNone(cfg['candidate']);self.assertTrue(cfg['admitted']);self.assertTrue(cfg['standing_policy']['exclusive_uploader']);self.assertEqual(cfg['standing_policy']['audience'],'INTERNAL_ONLY')
        text=(ROOT/'.github/workflows/apple-autonomous-qa.yml').read_text()
        self.assertIn('environment: apple-internal-qa-autonomous',text)
        self.assertNotIn('environment: apple-testflight\n',text)
        self.assertNotIn('environment: apple-notarization',text)
        self.assertIn("vars.APPLE_AUTONOMOUS_QA_ENABLED == 'true'",text)
        self.assertIn("vars.APPLE_AUTONOMOUS_QA_UPLOAD_ENABLED == 'true'",text)
        self.assertIn("inputs.reconcile_no_send_run == ''",text)
        jobs={}
        import re
        hits=list(re.finditer(r'(?m)^  ([a-z-]+):\n',text[text.index('jobs:\n'):]))
        block=text[text.index('jobs:\n'):]
        for i,h in enumerate(hits):jobs[h[1]]=block[h.start():hits[i+1].start() if i+1<len(hits) else len(block)]
        for name in ('reserve','receipt','recovery-no-send','processing-receipt'):
            self.assertNotIn('secrets.APPLE_',jobs[name]);self.assertNotIn('environment:',jobs[name]);self.assertIn('contents: write',jobs[name])
        self.assertNotIn('contents: write',jobs['candidate']);self.assertNotIn('contents: write',jobs['reconcile'])
        self.assertNotIn('upload-artifact',jobs['candidate']);self.assertIn('intent-check',jobs['candidate'])
        self.assertIn('autonomous-qa-ci.py',jobs['public-payload'])
        self.assertIn('expected_notes',jobs['public-payload'])
        self.assertIn('inputs.candidate_receipt',text)
        self.assertNotIn('json.load(open("packaging/apple/autonomous-qa-policy.json"))["candidate"]',text)
    def test_rehearsal_no_signing_or_apple_credentials(self):
        text=(ROOT/'.github/workflows/apple-autonomous-unsigned-rehearsal.yml').read_text()
        self.assertNotIn('secrets.APPLE_',text);self.assertNotIn('environment: apple-',text)
        self.assertIn('--no-codesign',text);self.assertNotIn('--upload-app',text)
        self.assertIn('AUTONOMOUS_UNSIGNED_DEVICE_CAPABILITY_PASS',text)
    def test_exact_existing_signer_guards_reused(self):
        original=(ROOT/'packaging/apple/internal-qa-signing.sh').read_text();future=(ROOT/'packaging/apple/autonomous-qa-signing.sh').read_text()
        for guard in ('internal-qa-release.py','codesign --verify --deep --strict','verify-apple-tree','PrivacyInfo.xcprivacy','xcrun lipo -archs','xcrun vtool -show-build','--validate-app','--upload-app','flutter build ipa --release'):
            self.assertIn(guard,original);self.assertIn(guard,future)
        self.assertEqual(future.count('"$runtime" preflight "$key"'),2)
        self.assertIn('autonomous-qa-runtime.py audience', (ROOT/'.github/workflows/apple-autonomous-qa.yml').read_text())
        self.assertNotIn('internal-qa-admission.py',future)

if __name__=='__main__':unittest.main()
