# SPDX-License-Identifier: Apache-2.0
"""Bounded, read-only recovery for transient hosted proof metadata errors."""
import pathlib,subprocess,sys,unittest
from unittest.mock import patch
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
import guided_android_release_policy as G

PATH='actions/runs/53309785532/attempts/1/jobs?per_page=100'

def failure(status):
    return subprocess.CalledProcessError(1,['gh'],stderr=f'gh: request failed (HTTP {status})'.encode())

class HostedReadRetry(unittest.TestCase):
    def test_gateway_then_timeout_then_success(self):
        with patch.object(G.subprocess,'check_output',side_effect=[failure(502),subprocess.TimeoutExpired(['gh'],30),b'{"jobs":[]}']) as read,patch.object(G.time,'sleep') as sleep:
            self.assertEqual(G.gh(PATH),{'jobs':[]})
            self.assertEqual(read.call_count,3)
            self.assertTrue(all(c==read.call_args_list[0] for c in read.call_args_list))
            self.assertEqual(read.call_args.args[0],['gh','api','--hostname','github.com',f'repos/{G.REPO}/{PATH}'])
            self.assertEqual([c.args[0] for c in sleep.call_args_list],[5,15])
    def test_exhaustion_not_accepted(self):
        with patch.object(G.subprocess,'check_output',side_effect=[failure(503),failure(504),failure(500)]) as read,patch.object(G.time,'sleep') as sleep:
            with self.assertRaisesRegex(ValueError,'metadata read unavailable'):G.gh(PATH)
            self.assertEqual(read.call_count,3);self.assertEqual(sleep.call_count,2)
    def test_auth_missing_and_rate_limit_fail_immediately(self):
        for status in (401,403,404,429):
            with self.subTest(status=status),patch.object(G.subprocess,'check_output',side_effect=failure(status)) as read,patch.object(G.time,'sleep') as sleep:
                with self.assertRaises(ValueError):G.gh(PATH)
                self.assertEqual(read.call_count,1);sleep.assert_not_called()
    def test_invalid_success_not_retried(self):
        for value in (b'',b'not json',b'{"jobs":[],"jobs":[]}',b' '*((2<<20)+1)):
            with self.subTest(length=len(value)),patch.object(G.subprocess,'check_output',return_value=value) as read,patch.object(G.time,'sleep') as sleep:
                with self.assertRaises(ValueError):G.gh(PATH)
                self.assertEqual(read.call_count,1);sleep.assert_not_called()
    def test_unexpected_endpoint_never_read(self):
        with patch.object(G.subprocess,'check_output') as read:
            with self.assertRaises(ValueError):G.gh('actions/runs/123/rerun')
            read.assert_not_called()
