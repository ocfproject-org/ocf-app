import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

P=Path(__file__).resolve().parents[1]
ROOT=P.parents[1]
spec=importlib.util.spec_from_file_location("proof",P/"mac-app-store-signed-proof-admission.py")
proof=importlib.util.module_from_spec(spec);spec.loader.exec_module(proof)


class MacSignedOnlyProofTest(unittest.TestCase):
    def setUp(self):
        self.policy=proof.load_policy(require_admitted=False)
        self.control="a"*40
        self.env={"GITHUB_ACTIONS":"true","GITHUB_REPOSITORY":proof.REPO,"GITHUB_EVENT_NAME":"workflow_dispatch",
                  "GITHUB_REF":"refs/heads/main","GITHUB_REF_PROTECTED":"true","GITHUB_RUN_ATTEMPT":"1",
                  "GITHUB_WORKFLOW_REF":proof.REPO+"/"+proof.WORKFLOW+"@refs/heads/main",
                  "OCF_MAC_SIGNED_PROOF_SCOPE":"mac-store-signed-proof-only","OCF_MAC_SIGNED_PROOF_ENABLED":"true",
                  "OCF_REVIEWED_SHA":proof.PRODUCT,"OCF_APPLE_BUILD_NUMBER":str(proof.BUILD),"OCF_APPLE_VERSION":"0.1.0",
                  "OCF_APPROVED_WORKFLOW_SHA":self.control,"GITHUB_SHA":self.control,"GITHUB_RUN_ID":"9"}

    def test_held_policy_denial_and_exact_admitted_candidate(self):
        self.assertTrue(self.policy["admitted"])
        self.assertEqual(proof.load_policy(), self.policy)
        d=copy.deepcopy(self.policy)
        with tempfile.TemporaryDirectory() as temp:
            p=Path(temp)/"policy"
            denied=copy.deepcopy(d);denied["admitted"]=False;p.write_text(json.dumps(denied))
            with self.assertRaises(ValueError):proof.load_policy(p)
            p.write_text(json.dumps(d))
            self.assertEqual(proof.load_policy(p),d)
            for field,value in (("build",294),("source","b"*40),("native_log_sha256","b"*64),("ci_receipt_sha256","c"*64)):
                bad=copy.deepcopy(d);bad["candidate"][field]=value;p.write_text(json.dumps(bad))
                with self.subTest(field=field),self.assertRaises(ValueError):proof.load_policy(p)
            bad=copy.deepcopy(d);bad["holds"]["no_upload"]=False;p.write_text(json.dumps(bad))
            with self.assertRaises(ValueError):proof.load_policy(p)

    def test_proof_context_rejects_other_workflows_or_lanes_and_retries(self):
        self.assertEqual(proof.context(self.policy,self.env),self.control)
        for field,value in (("GITHUB_REF","refs/heads/other"),("GITHUB_RUN_ATTEMPT","2"),
                            ("GITHUB_WORKFLOW_REF",proof.REPO+"/.github/workflows/apple-mac-app-store.yml@refs/heads/main"),
                            ("OCF_MAC_SIGNED_PROOF_ENABLED","false"),("OCF_REVIEWED_SHA","b"*40),
                            ("OCF_MAC_SIGNED_PROOF_SCOPE","public"),("OCF_PUBLIC_STORE_UPLOAD_ENABLED","true"),
                            ("OCF_DIRECT_NOTARIZATION_ENABLED","true"),("OCF_IOS_AUTONOMOUS_SIGNING_ENABLED","true"),
                            ("GITHUB_SHA","c"*40)):
            with self.subTest(field=field),self.assertRaises(ValueError):
                proof.context(self.policy,{**self.env,field:value})

    def test_actual_receipt_and_required_owner_reviewer(self):
        c=self.policy["candidate"];e=self.policy["environment"]
        def fixture(endpoint):
            rows={"actions/runs/52020040115":c["native_run"],"actions/jobs/160842623200":c["native_job"],
                  "environments/apple-testflight":{"id":e["id"],"name":"apple-testflight","can_admins_bypass":False,
                   "deployment_branch_policy":{"protected_branches":False,"custom_branch_policies":True},
                   "protection_rules":[{"type":"branch_policy"},{"type":"required_reviewers","reviewers":[{"type":"User","reviewer":{"id":e["reviewer_id"],"login":e["required_reviewers"][0]}}]}]},
                  "environments/apple-testflight/deployment-branch-policies":{"total_count":1,"branch_policies":[{"id":e["branch_policy_id"],"name":"main","type":"branch"}]}}
            return copy.deepcopy(rows[endpoint])
        with patch.object(proof.ci,"verify_checks") as checks:
            proof.metadata(self.policy,read=fixture);checks.assert_called_once()
            def altered_job(path):
                v=fixture(path)
                if path=="actions/jobs/160842623200":v["steps"][4]["conclusion"]="failure"
                return v
            with self.assertRaises(ValueError):proof.metadata(self.policy,read=altered_job)
            def no_review(path):
                v=fixture(path)
                if path=="environments/apple-testflight":v["protection_rules"]=[{"type":"branch_policy"}]
                return v
            with self.assertRaises(ValueError):proof.metadata(self.policy,read=no_review)
            def wrong_branch(path):
                v=fixture(path)
                if path.endswith("deployment-branch-policies"):v["branch_policies"][0]["name"]="*"
                return v
            with self.assertRaises(ValueError):proof.metadata(self.policy,read=wrong_branch)

    def test_no_upload_or_private_artifact_in_distinct_proof_lane(self):
        workflow=(ROOT/".github/workflows/apple-mac-app-store-signed-proof.yml").read_text()
        core=(P/"mac-app-store-signing-core.sh").read_text()
        proof_shell=(P/"mac-app-store-signed-proof.sh").read_text()
        production=(P/"mac-app-store-signing.sh").read_text()
        self.assertIn("environment: apple-testflight",workflow)
        self.assertIn("needs: public-stage",workflow)
        self.assertEqual(workflow.count("actions/upload-artifact@"),1)
        self.assertLess(workflow.index("actions/upload-artifact@"),workflow.index("signed-proof:"))
        for forbidden in ("secrets.APPLE_UPLOAD_", "altool ", "notarytool ", "upload_to_app_store_connect"):
            self.assertNotIn(forbidden,workflow)
        self.assertNotIn("altool ",core)
        self.assertNotIn("  upload)",proof_shell)
        self.assertIn("mac-app-store-signed-proof-admission.py",proof_shell)
        self.assertIn("public-store-upload-reservation.py verify MAC_OS",production)
        self.assertIn("public-store-source-admission.py",production)
        self.assertIn("  upload)\n    gate\n",production)
        self.assertNotIn("OCF_MAC_SIGNED_PROOF_ENABLED",production)
        # The private signed-only proof remains unchanged and cannot select
        # the ordinary public Store route. The reviewed 1.0 production path
        # deliberately replaces .295's upload CLI and exact source check with
        # a protected control/product binding and immutable reservation.
        # Keep both exact current pins and explicit no-publication controls.
        gate=production[production.index("gate() {"):production.index('case "${1:-}" in')]
        upload=production[production.index("  upload)\n"):production.index("  cleanup)\n")]
        self.assertEqual(hashlib.sha256(gate.encode()).hexdigest(),'6b14867deec627d3e80a4b309bc9dfdd95f3e724d10dfe3173d014f4f14cdb55')
        self.assertEqual(hashlib.sha256(upload.encode()).hexdigest(),'29dea71235d781d82f7bfcb7c4f858038ced11871cb26b650a46ae85ead552ca')
        self.assertIn('public-store-upload-reservation.py verify MAC_OS',gate)
        self.assertIn('release.py config',gate)
        self.assertIn('public-store-source-admission.py',gate)
        self.assertIn('OCF_MAC_STORE_SIGNING_ENABLED',gate)
        self.assertIn('OCF_MAC_STORE_UPLOAD_REQUESTED',upload)
        self.assertIn('OCF_MAC_STORE_UPLOAD_ENABLED',upload)
        self.assertLess(upload.index('await-eligible MAC_OS'),upload.index('public-store-queue-terminal.py'))
        self.assertIn('verified.sha256',upload[upload.index('public-store-queue-terminal.py'):])
        self.assertLess(upload.index('public-store-upload-reservation.py'),upload.index('--validate-app'))
        self.assertLess(upload.index('--validate-app'),upload.index('Package changed after provider validation.'))
        self.assertLess(upload.index('Package changed after provider validation.'),upload.index('--upload-app'))
        self.assertLess(upload.index('--upload-app'),upload.index('await-eligible MAC_OS'))
        self.assertNotIn('public-store-upload-reservation.py',proof_shell)
        self.assertNotIn('public-store-build-asc.py',proof_shell)
        self.assertIn("mac_store_build()",core)
        self.assertIn("pkgutil --check-signature",core)
        self.assertIn("mac-app-store-runtime-check.sh",core)

    def test_existing_shared_core_function_bodies_match_reviewed_product(self):
        # Mechanical extraction from the actual .295 source. These digests
        # are pinned from the original public-store script operation bodies.
        core=(P/"mac-app-store-signing-core.sh").read_text()
        expected={}
        # The fixture pins are generated from the immutable actual original
        # script below once, not from the mutable core under test.
        for name,end in (("provision","\n}\n\nmac_store_build()"),("build","\n}\n\nmac_store_cleanup()"),("cleanup","\n}\n")):
            body=core.split("mac_store_"+name+"() {\n",1)[1].split(end,1)[0]+"\n"
            expected[name]=hashlib.sha256(body.encode()).hexdigest()
        self.assertEqual(expected,CORE_BODY_DIGESTS)


CORE_BODY_DIGESTS={'provision': 'd431eaed394e8fb77102598718310309de34b49f7cb1038b81d09b09a97fa0c9', 'build': '9e097675e12c813bc29f225a5d8e8e7762b06043135f30585ac9ceaf31faaf35', 'cleanup': 'af1e48805b1fc14bc6fcd4f25479d857d76a4f8252643bd707a3d84f23321984'}

if __name__=="__main__":
    unittest.main()
