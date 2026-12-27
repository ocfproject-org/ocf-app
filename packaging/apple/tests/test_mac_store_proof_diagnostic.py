"""Credential-free regressions: only fixed predicate codes, never trust bypass."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

P = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('diagnostic', P / 'mac-app-store-proof-diagnostic.py')
diag = importlib.util.module_from_spec(spec)
spec.loader.exec_module(diag)
NAME = '3rd Party Mac Developer Installer: Synthetic (ZZZZZZZZZZ)'
DIGEST = 'ab' * 32


def signature(name=NAME, digest=DIGEST, status='signed by a certificate trusted by macOS'):
    return f'Package "fixture.pkg":\n  Status: {status}\n  Certificate Chain:\n   1. {name}\n      SHA256 Fingerprint:\n         {digest[:32]}\n         {digest[32:]}\n   2. Synthetic CA\n'


class TestMacStoreProofDiagnostic(unittest.TestCase):
    def test_pass_and_distinguish_original_failures(self):
        p = diag.predicates(signature(), NAME, DIGEST)
        self.assertTrue(p['original_verifier_pass'])
        cases = [
            (signature(status='signed by an untrusted certificate'), NAME, DIGEST, 'trusted_status'),
            (signature(name=NAME + ' other'), NAME, DIGEST, 'expected_leaf_name'),
            (signature(digest='cc'*32), NAME, DIGEST, 'leaf_digest_matches'),
            (signature().replace('SHA256 Fingerprint:', 'SHA1 Fingerprint:'), NAME, DIGEST, 'leaf_digest_parsed'),
            (signature(), NAME, 'invalid', 'expected_digest_shape'),
        ]
        for raw, name, digest, failed in cases:
            with self.subTest(failed=failed):
                p = diag.predicates(raw, name, digest)
                self.assertFalse(p[failed])
                self.assertFalse(p['original_verifier_pass'])

    def test_legacy_trust_status_is_diagnostic_only(self):
        p = diag.predicates(signature(status='signed by a certificate trusted by Mac OS X'), NAME, DIGEST)
        self.assertTrue(p['legacy_trusted_status'])
        self.assertFalse(p['original_verifier_pass'])

    def test_mac_store_specific_positive_status_and_no_broad_acceptance(self):
        p = diag.predicates(signature(status='signed by a developer certificate issued by Apple (Development)'), NAME, DIGEST)
        self.assertTrue(p['apple_store_developer_status'])
        self.assertTrue(p['original_verifier_pass'])
        p = diag.predicates(signature(status='signed by a developer certificate issued by Apple for distribution'), NAME, DIGEST)
        self.assertTrue(p['apple_distribution_status'])
        self.assertFalse(p['original_verifier_pass'])
        p = diag.predicates(signature(status='signed by a developer certificate issued by Apple (Development)'), NAME, 'cd'*32)
        self.assertFalse(p['original_verifier_pass'])
        native = signature(status='signed by a developer certificate issued by Apple (Development)')
        for wrong in (native.replace('(Development)', '(Development) untrusted'),
                      native.replace('Certificate Chain:', 'Status: unsigned\n  Certificate Chain:'),
                      native.replace(NAME, 'Developer ID Installer: Synthetic (ZZZZZZZZZZ)')):
            self.assertFalse(diag.predicates(wrong, NAME, DIGEST)['original_verifier_pass'])
        with self.assertRaises(ValueError):
            diag.mac.original.package_signature(native, NAME, DIGEST)
        core = (P / 'mac-app-store-signing-core.sh').read_text()
        proof = (P / 'mac-app-store-signed-proof.sh').read_text()
        self.assertIn('helper="$control/packaging/apple/mac-store-proof-native-verifier.py"', proof)
        self.assertIn('python3 "$helper" package-signature', core)

    def test_cli_does_not_disclose_values(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            (root / 'verified-identities').write_text('private-app-identity\n' + NAME + '\n')
            (root / 'installer-cert-sha256').write_text(DIGEST + '\n')
            (root / 'package-signature.log').write_text(signature(digest='cd'*32))
            cmd = [sys.executable, str(P / 'mac-app-store-proof-diagnostic.py'), work, 'final']
            result = subprocess.run(cmd, check=True, capture_output=True, text=True)
            self.assertIn('leaf_digest_matches=0', result.stdout)
            self.assertIn('original_verifier_pass=0', result.stdout)
            for private in (NAME, DIGEST, 'cd'*32, work, 'private-app-identity'):
                self.assertNotIn(private, result.stdout + result.stderr)

    def test_proof_installs_only_pinned_intermediate_without_trust_override(self):
        shell = (P / 'mac-app-store-signed-proof.sh').read_text()
        self.assertIn('AppleWWDRCAG3.cer', shell)
        self.assertIn('dcf21878c77f4198e4b4614f03d696d89c66c66008d4244e1b99161aac91601f', shell)
        self.assertIn('openssl verify -ignore_critical -CAfile', shell)
        self.assertIn('security import "$chain/g3.cer" -k "$keychain"', shell)
        self.assertNotIn('security import "$chain/root.cer"', shell)
        self.assertNotIn('add-trusted-cert', shell)
        self.assertNotIn('trustRoot', shell)
        self.assertLess(shell.index('    proof_installer_chain\n'), shell.index('    proof_installer_preflight\n'))
        self.assertTrue(diag.predicates(signature(status='signed by an untrusted certificate'), NAME, DIGEST)['status_untrusted'])
        self.assertFalse(diag.predicates(signature(status='signed by an untrusted certificate'), NAME, DIGEST)['original_verifier_pass'])

    def test_proof_runs_original_check_before_archive(self):
        shell = (P / 'mac-app-store-signed-proof.sh').read_text()
        self.assertIn('package-signature "$fixture/signature.log"', shell)
        self.assertIn('proof_installer_preflight\n', shell)
        self.assertLess(shell.index('proof_installer_preflight\n'), shell.index('    mac_store_build\n'))
        self.assertIn('exit "$rc"', shell)


if __name__ == '__main__':
    unittest.main()
