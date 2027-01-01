import hashlib
import importlib.util
import json
from pathlib import Path
import unittest

HERE = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('public_store_altool_result', HERE / 'public-store-altool-result.py')
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class StoreAltoolTest(unittest.TestCase):
    def test_modern_exact_commands_and_one_send(self):
        for platform, provider, filename, suffix in (
            ('IOS', 'ios', 'signing.sh', 'ipa'),
            ('MAC_OS', 'macos', 'mac-app-store-signing.sh', 'pkg'),
        ):
            with self.subTest(platform=platform):
                body = (HERE / filename).read_text().split('  upload)')[1].split('  cleanup)')[0]
                self.assertIn('--platform ' + provider, body)
                for flag in ('--api-key', '--api-issuer', '--output-format json', '--apple-id', '--bundle-id', '--bundle-version', '--bundle-short-version-string'):
                    self.assertIn(flag, body)
                self.assertNotIn('--type ', body)
                self.assertNotIn('--apiKey ', body)
                self.assertEqual(body.count('altool --validate-app'), 1)
                self.assertEqual(body.count('altool --upload-app'), 1)
                self.assertIn(f'altool --validate-app "$root/verified.{suffix}"', body)
                self.assertIn(f'altool --upload-app -f "$root/verified.{suffix}"', body)
                self.assertLess(body.index('preflight ' + platform), body.index('altool --validate-app'))
                self.assertLess(body.index('altool --validate-app'), body.rindex('verify ' + platform))
                self.assertLess(body.rindex('verify ' + platform), body.index('altool --upload-app'))
                self.assertLess(body.index('altool --upload-app'), body.index('await-eligible ' + platform))

    def test_private_diagnostic_is_bound_to_payload_and_log(self):
        raw = b'{"errors":[{"code":"ITMS-90000","description":"invalid package SECRET-SENTINEL"}]}'
        for platform in ('IOS', 'MAC_OS'):
            for stage, rc in (('validation', 1), ('upload', 0)):
                with self.subTest(platform=platform, stage=stage):
                    result = mod.result(platform, stage, raw, rc, 'a' * 64)
                    self.assertEqual(result['exit_code'], rc)
                    self.assertEqual(result['stage'], stage)
                    self.assertEqual(result['platform'], platform)
                    self.assertEqual(result['payload_sha256'], 'a' * 64)
                    self.assertEqual(result['private_log_sha256'], hashlib.sha256(raw).hexdigest())
                    self.assertEqual(result['outcome'], 'COMMAND_ACCEPTED' if rc == 0 else 'COMMAND_NOT_CONFIRMED')
                    self.assertIn('ITMS-90000', result['itms_codes'])
                    self.assertNotIn('SECRET-SENTINEL', json.dumps(result))

    def test_rejects_unrecognized_stage_platform_or_digest(self):
        for platform, stage, digest in (('TV_OS', 'upload', 'a' * 64), ('IOS', 'unknown', 'a' * 64), ('MAC_OS', 'validation', 'not-a-digest')):
            with self.assertRaises(ValueError):
                mod.result(platform, stage, b'{}', 0, digest)


if __name__ == '__main__':
    unittest.main()
