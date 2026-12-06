# SPDX-License-Identifier: Apache-2.0
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "verify-hosted-play-input.sh"
SHA = "a" * 40
REPO = "ocfproject-org/ocf-app"


class VerifyHostedPlayInputTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.bundle = self.root / "example.aab"
        self.bundle.write_bytes(b"synthetic candidate")
        self.calls = self.root / "calls"
        self.gh = self.root / ".local/opt/ocf-m1/attestation/gh-2.106.1"
        self.gh.parent.mkdir(parents=True)
        self.gh.write_text(
            "#!/usr/bin/env python3\n"
            "import json, os, pathlib, sys\n"
            "pathlib.Path(os.environ['TEST_CALLS']).write_text(json.dumps(sys.argv[1:]))\n"
            "sys.exit(int(os.environ['TEST_GH_EXIT']))\n"
        )
        self.gh.chmod(0o755)
        self.script = self.root / SCRIPT.name
        self.script.write_text(SCRIPT.read_text().replace(
            "d7c84653fee9e492ca7da25ba8619635e9d7b6d6d7ce3f1f0e0dea67bb61675c",
            hashlib.sha256(self.gh.read_bytes()).hexdigest(),
        ))
        self.script.chmod(0o755)

    def invoke(self, path=None, sha=SHA, gh_exit=0):
        env = dict(os.environ, HOME=str(self.root),
                   TEST_CALLS=str(self.calls), TEST_GH_EXIT=str(gh_exit))
        return subprocess.run([str(self.script), str(path or self.bundle), sha],
                              env=env, capture_output=True, text=True, check=False)

    def test_pins_trust_policy_and_passes_path_as_literal_argument(self):
        self.assertEqual(self.invoke().returncode, 0)
        self.assertEqual(json.loads(self.calls.read_text()), [
            "attestation", "verify", str(self.bundle.resolve()),
            "--repo", REPO,
            "--signer-workflow", f"{REPO}/.github/workflows/play-build-rehearsal.yml",
            "--signer-digest", SHA, "--source-digest", SHA,
            "--source-ref", "refs/heads/main", "--deny-self-hosted-runners",
        ])

    def test_refuses_symlink_and_unapproved_sha_before_call(self):
        link = self.root / "link.aab"
        link.symlink_to(self.bundle)
        self.assertNotEqual(self.invoke(link).returncode, 0)
        self.assertNotEqual(self.invoke(sha="main").returncode, 0)
        self.assertFalse(self.calls.exists())

    def test_rejects_missing_or_modified_verifier_even_if_gh_is_in_path(self):
        self.gh.write_text(self.gh.read_text() + "\n# changed")
        self.assertEqual(self.invoke().returncode, 3)
        self.gh.unlink()
        self.assertEqual(self.invoke().returncode, 3)
        self.assertFalse(self.calls.exists())

    def test_propagates_failed_or_unavailable_verification(self):
        self.assertEqual(self.invoke(gh_exit=1).returncode, 1)
        self.assertEqual(self.invoke(gh_exit=127).returncode, 127)


if __name__ == "__main__":
    unittest.main()
