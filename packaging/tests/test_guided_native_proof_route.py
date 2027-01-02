# SPDX-License-Identifier: Apache-2.0
import copy
import contextlib
import io
import importlib.util
import json
import tempfile
from pathlib import Path
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location('route_guided_native_proof',
    Path(__file__).resolve().parents[1] / 'route-guided-native-proof.py')
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)
SHA = 'a' * 40
OLD = 'b' * 40

def line(platform='linux', sha=SHA):
    return f'<!-- {M.MARKER} {platform}:{sha} -->'

def event(platform='linux'):
    return {'action':'edited','number':591,'repository':{'full_name':M.REPO},
            'changes':{'body':{'from':'Existing ordinary source notes'}},
            'pull_request':{'number':591,'draft':True,'state':'open',
                'body':'Reviewed proof only\n'+line(platform),
                'head':{'repo':{'full_name':M.REPO},'ref':M.BRANCH,'sha':SHA},
                'base':{'repo':{'full_name':M.REPO},'ref':M.BASE}}}

class NativeProofMarker(unittest.TestCase):
    def test_each_nonwindows_platform_is_exclusive(self):
        for platform in ('ios','macos','linux','linux-app','android','android-tv','android-migration','android-migration-full','windows-sdk','android-splits','android-splits-play-arm64','android-splits-play-only'):
            result=M.route(event(platform),'1')
            self.assertEqual(result,{'platform':platform,'source':SHA,'webview2_sha256':''})
            self.assertTrue(M.live_matches(event(platform)['pull_request'],result))
            other=next(p for p in ('ios','macos','linux','linux-app','android','android-tv','android-migration','android-migration-full','windows-sdk','android-splits','android-splits-play-arm64','android-splits-play-only') if p!=platform)
            self.assertFalse(M.live_matches(event(other)['pull_request'],result))

    def test_normal_events_and_reruns_do_not_queue(self):
        for action in ('synchronize','opened','reopened','ready_for_review'):
            e=event();e['action']=action
            self.assertIsNone(M.route(e,'1'))
        e=event();e['changes']={'title':{'from':'Old title'}}
        self.assertIsNone(M.route(e,'1'))
        e=event();e['pull_request']['body']='Ordinary text'
        self.assertIsNone(M.route(e,'1'))
        self.assertIsNone(M.route(event(),'2'))
        self.assertIsNone(M.route(event(),None))

    def test_stale_previous_and_duplicate_markers(self):
        e=event();e['pull_request']['body']=line(sha=OLD)
        self.assertIsNone(M.route(e,'1'))
        e=event();e['changes']['body']['from']='Prior body\n'+line()
        self.assertIsNone(M.route(e,'1'))
        for extra in (line('linux'),line('linux-app'),line('ios'),line('android'),line('android-tv'),line('android-migration'),line('android-migration-full'),line('android-splits'),line('android-splits-play-arm64'),line('android-splits-play-only'),line('windows-sdk'),line('macos',OLD),
                      '<!-- ocf-guided-apple-host: ios:'+SHA+' -->',
                      '<!-- ocf-guided-desktop-host: linux:'+SHA+' -->',
                      '<!-- ocf-guided-native-proof: invalid -->',
                      '<!-- OCF-GUIDED-NATIVE-PROOF: linux:'+SHA+' -->',
                      '<!-- ocf-guided-native-proof : malformed -->'):
            e=event();e['pull_request']['body']+='\n'+extra
            self.assertIsNone(M.route(e,'1'))
        e=event();e['changes']['body']['from']=line('ios',OLD)
        self.assertIsNotNone(M.route(e,'1')) # explicit replacement, one current marker
        for bad in (' '+line(),line().replace('linux','LINUX'),line()+' suffix',
                    line().replace(SHA,SHA+'\nother_output=x'),
                    line().replace(SHA,'A'*40)):
            e=event();e['pull_request']['body']=bad
            self.assertIsNone(M.route(e,'1'))

    def test_wrong_repository_branch_pr_or_state_never_routes(self):
        for key,value in [('number',589),('number',590),('draft',False),('state','closed')]:
            e=event();e['pull_request'][key]=value
            self.assertIsNone(M.route(e,'1'))
        e=event();e['number']=590;self.assertIsNone(M.route(e,'1'))
        e=event();e['repository']['full_name']='fork/ocf-app';self.assertIsNone(M.route(e,'1'))
        e=event();e['pull_request']['head']['repo']['full_name']='fork/ocf-app';self.assertIsNone(M.route(e,'1'))
        e=event();e['pull_request']['head']['ref']='supervisor/guided-apple-hosts-held-testing';self.assertIsNone(M.route(e,'1'))
        e=event();e['pull_request']['base']['ref']='other';self.assertIsNone(M.route(e,'1'))
        e=event();e['pull_request']['head']['repo']=None;self.assertIsNone(M.route(e,'1'))

    def test_live_marker_revocation_or_changed_head_holds(self):
        selected=M.route(event(),'1')
        for key,value in [('draft',False),('state','closed'),('body','Marker removed'),
                          ('body',line()+ '\n'+line('macos'))]:
            p=copy.deepcopy(event()['pull_request']);p[key]=value
            self.assertFalse(M.live_matches(p,selected))
        p=copy.deepcopy(event()['pull_request']);p['head']['sha']=OLD
        self.assertFalse(M.live_matches(p,selected))

    def test_linux_ordinary_ui_is_separate_exact_exclusive_platform(self):
        e=event('linux-app')
        selected=M.route(e,'1')
        self.assertEqual(selected,{'platform':'linux-app','source':SHA,'webview2_sha256':''})
        self.assertIn('linux-app',M.ROUTE_LANES['desktop'])
        for lane in ('apple','android','android-migration','android-splits'):
            self.assertNotIn('linux-app',M.ROUTE_LANES[lane])
        self.assertTrue(M.live_matches(e['pull_request'],selected))
        revoked=copy.deepcopy(e['pull_request']);revoked['body']=line('linux')
        self.assertFalse(M.live_matches(revoked,selected))
        self.assertIsNone(M.route(e,'2'))
        e['changes']['body']['from']=line('linux-app');self.assertIsNone(M.route(e,'1'))

    def test_held_windows_native_pin_is_exact_and_not_production_admission(self):
        pin='ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74'
        self.assertEqual(M.WINDOWS_WEBVIEW2_SHA256,pin)
        self.assertEqual(M.route(event('windows'),'1'),
                         {'platform':'windows','source':SHA,'webview2_sha256':pin})
        self.assertEqual(M.route(event('linux'),'1')['webview2_sha256'],'')
        self.assertEqual(M.route(event('windows-sdk'),'1'),{'platform':'windows-sdk','source':SHA,'webview2_sha256':''})
        for platform in ('windows','windows-sdk'):
            self.assertIsNone(M.route(event(platform),'2'))
            e=event(platform);e['changes']['body']['from']=line(platform);self.assertIsNone(M.route(e,'1'))
            e=event(platform);e['pull_request']['head']['sha']=OLD;self.assertIsNone(M.route(e,'1'))
        e=event('windows-sdk');e['pull_request']['body']+='\n'+line('windows');self.assertIsNone(M.route(e,'1'))
        e=event('windows');e['pull_request']['body']=line('windows').replace(' -->',':'+('c'*64)+' -->')
        self.assertIsNone(M.route(e,'1'))
        for missing in (None,'malformed'):
            with mock.patch.object(M,'WINDOWS_WEBVIEW2_SHA256',missing):
                self.assertIsNone(M.route(event('windows'),'1'))
        production=(Path(__file__).resolve().parents[1]/'guided-desktop-production.py').read_text()
        self.assertIn('REVIEWED_WINDOWS_SDK_SIGNATURE_RECEIPT_SHA256 = None',production)
        self.assertIn('PROTECTED_RELEASE_PUBLIC_KEY_PEM = None',production)
        self.assertIn('PROTECTED_OPENSSL_SHA256 = {}',production)

    def test_live_failure_never_writes_outputs_and_native_preflight_fails(self):
        with tempfile.TemporaryDirectory() as d:
            event_file=Path(d)/'event.json'
            output=Path(d)/'output'
            event_file.write_text(json.dumps(event()))
            env={'GITHUB_EVENT_PATH':str(event_file),'GITHUB_OUTPUT':str(output),'GITHUB_RUN_ATTEMPT':'1'}
            with mock.patch.dict(M.os.environ,env,clear=True), mock.patch('sys.argv',['router']):
                with mock.patch.object(M,'read_live',side_effect=OSError('offline')):
                    with self.assertRaises(SystemExit): M.main()
                    self.assertFalse(output.exists())
                with mock.patch.object(M,'read_live',return_value=event('macos')['pull_request']):
                    with self.assertRaises(SystemExit): M.main()
                    self.assertFalse(output.exists())
                with mock.patch.object(M,'read_live',return_value=event()['pull_request']):
                    M.main()
                    self.assertEqual(output.read_text(),f'platform=linux\nsource={SHA}\nwebview2_sha256=\n')
            with mock.patch.dict(M.os.environ,env,clear=True), mock.patch('sys.argv',['router','--expect-platform','ios']):
                with self.assertRaises(SystemExit): M.main()

    def test_live_metadata_requests_revalidation_and_refuses_redirect_or_bound(self):
        response = mock.MagicMock()
        response.geturl.return_value = M.URL
        response.read.return_value = json.dumps(event()['pull_request']).encode()
        opener = mock.MagicMock()
        opener.open.return_value.__enter__.return_value = response
        with mock.patch.object(M.urllib.request, 'build_opener', return_value=opener):
            self.assertEqual(M.read_live(), event()['pull_request'])
            request = opener.open.call_args.args[0]
            self.assertEqual(request.full_url, M.URL)
            self.assertEqual(request.get_header('Cache-control'), 'no-cache, max-age=0')
            self.assertEqual(request.get_header('Pragma'), 'no-cache')
            self.assertIsNone(request.get_header('Authorization'))
            self.assertEqual(opener.open.call_args.kwargs, {'timeout': 15})
            response.geturl.return_value = M.URL + '/different'
            with self.assertRaisesRegex(M.LiveMetadataError, '^redirect$'):
                M.read_live()
            response.geturl.return_value = M.URL
            response.read.return_value = bytes((1 << 20) + 1)
            with self.assertRaisesRegex(M.LiveMetadataError, '^response-bound$'):
                M.read_live()

    def test_live_reason_is_bounded_and_never_accepts_or_retries_revocation(self):
        with tempfile.TemporaryDirectory() as d:
            event_file = Path(d) / 'event.json'
            output = Path(d) / 'output'
            event_file.write_text(json.dumps(event()))
            env = {'GITHUB_EVENT_PATH':str(event_file),'GITHUB_OUTPUT':str(output),'GITHUB_RUN_ATTEMPT':'1'}
            revoked = copy.deepcopy(event()['pull_request'])
            revoked['body'] = 'untrusted marker text'
            stale = copy.deepcopy(event()['pull_request'])
            stale['head']['sha'] = OLD
            closed = copy.deepcopy(event()['pull_request'])
            closed['draft'] = False
            failures = [
                (M.urllib.error.HTTPError(M.URL, 403, 'untrusted response', {}, None), 'http-denied'),
                (OSError('untrusted transport'), 'transport'),
                (ValueError('untrusted metadata'), 'metadata-invalid'),
                (M.LiveMetadataError('untrusted arbitrary reason'), 'response-invalid'),
            ]
            with mock.patch.dict(M.os.environ, env, clear=True), mock.patch('sys.argv', ['router']):
                for exc, reason in failures:
                    with mock.patch.object(M, 'read_live', side_effect=exc) as reader:
                        with self.assertRaisesRegex(SystemExit, r'\(' + reason + r'\)$'):
                            M.main()
                        reader.assert_called_once()
                        self.assertFalse(output.exists())
                for invalid, reason in ((revoked, 'marker-mismatch'), (stale, 'head-mismatch'), (closed, 'draft-identity')):
                    with mock.patch.object(M, 'read_live', return_value=invalid) as reader:
                        with self.assertRaisesRegex(SystemExit, r'\(' + reason + r'\)$'):
                            M.main()
                        reader.assert_called_once()
                        self.assertFalse(output.exists())

    def test_rate_wait_honors_headers_with_one_fresh_read_only(self):
        now = 10000
        def http(code, headers):
            return M.urllib.error.HTTPError(M.URL, code, 'untrusted detail', headers, None)
        cases = [
            (http(403, {}), ('http-denied', None)),
            (http(429, {}), ('http-rate-wait', 61)),
            (http(403, {'Retry-After':'20'}), ('http-rate-wait', 21)),
            (http(403, {'X-RateLimit-Remaining':'0','X-RateLimit-Reset':'10030','Retry-After':'40'}), ('http-rate-wait', 41)),
            (http(429, {'X-RateLimit-Remaining':'0','X-RateLimit-Reset':'20000'}), ('http-rate-wait-exceeds-bound', None)),
            (http(403, {'X-RateLimit-Remaining':'0'}), ('http-rate-reset-invalid', None)),
            (http(429, {'Retry-After':'not numeric'}), ('http-rate-retry-invalid', None)),
        ]
        for exc, result in cases:
            self.assertEqual(M.rate_wait(exc, now), result)
        denied = http(403, {})
        limited = http(429, {'Retry-After':'4'})
        current = event()['pull_request']
        with mock.patch.object(M.time, 'time', return_value=now), mock.patch.object(M.time, 'sleep') as sleep:
            with mock.patch.object(M, 'read_live', side_effect=[limited, current]) as reader:
                self.assertEqual(M.read_live_bounded(), current)
                self.assertEqual(reader.call_count, 2)
                sleep.assert_called_once_with(5)
            sleep.reset_mock()
            with mock.patch.object(M, 'read_live', side_effect=[limited, denied]) as reader:
                with self.assertRaisesRegex(M.LiveMetadataError, 'http-rate-or-denied-after-wait'):
                    M.read_live_bounded()
                self.assertEqual(reader.call_count, 2)
                sleep.assert_called_once_with(5)
            sleep.reset_mock()
            with mock.patch.object(M, 'read_live', side_effect=denied) as reader:
                with self.assertRaisesRegex(M.LiveMetadataError, 'http-denied'):
                    M.read_live_bounded()
                reader.assert_called_once()
                sleep.assert_not_called()

    def test_excess_rate_hint_only_bounded_integers_no_retry(self):
        now=10000
        def http(code,headers):
            return M.urllib.error.HTTPError('https://untrusted.example/secret',code,'untrusted body',headers,None)
        valid=http(403,{'X-RateLimit-Remaining':'0','X-RateLimit-Reset':'10600','Retry-After':'800','Secret':'never expose'})
        expected='Held rate hint: wait_seconds=801 not_before_epoch_seconds=10801\n'
        with mock.patch.object(M.time,'time',return_value=now),mock.patch.object(M.time,'sleep') as sleep:
            for error,reason,hint in (
                (valid,'http-rate-wait-exceeds-bound',expected),
                (http(429,{'Retry-After':'999999999'}),'http-rate-wait-exceeds-bound',''),
                (http(403,{'X-RateLimit-Remaining':'0','X-RateLimit-Reset':'999999999999'}),'http-rate-wait-exceeds-bound',''),
                (http(403,{'X-RateLimit-Remaining':'0','X-RateLimit-Reset':'bad'}),'http-rate-reset-invalid',''),
                (http(429,{'Retry-After':'801 untrusted'}),'http-rate-retry-invalid',''),
                (http(403,{}),'http-denied',''),
            ):
                with self.subTest(reason=reason),mock.patch.object(M,'read_live',side_effect=error) as read,contextlib.redirect_stdout(io.StringIO()) as out:
                    with self.assertRaisesRegex(M.LiveMetadataError,'^'+reason+'$'):M.read_live_bounded()
                    self.assertEqual(out.getvalue(),hint)
                    read.assert_called_once();sleep.assert_not_called()
            with mock.patch.object(M,'read_live',side_effect=[http(429,{'Retry-After':'4'}),valid]) as read,contextlib.redirect_stdout(io.StringIO()) as out:
                with self.assertRaisesRegex(M.LiveMetadataError,'^http-rate-or-denied-after-wait$'):M.read_live_bounded()
                self.assertEqual(read.call_count,2);sleep.assert_called_once_with(5)
                self.assertTrue(out.getvalue().endswith(expected))
            self.assertEqual(M.rate_wait(http(403,{'X-RateLimit-Remaining':'0','X-RateLimit-Reset':'9999'}),now),('http-rate-wait',1))
            self.assertEqual(M.MAX_RATE_WAIT,180)
            self.assertEqual(M.rate_wait(http(429,{'Retry-After':'179'}),now),('http-rate-wait',180))
            self.assertEqual(M.rate_wait(http(429,{'Retry-After':'180'}),now),('http-rate-wait-exceeds-bound',None))

    def test_unrelated_lanes_never_read_live_or_write_outputs(self):
        with tempfile.TemporaryDirectory() as d:
            event_file = Path(d) / 'event.json'
            output = Path(d) / 'output'
            event_file.write_text(json.dumps(event('android')))
            env = {'GITHUB_EVENT_PATH':str(event_file), 'GITHUB_OUTPUT':str(output),
                   'GITHUB_RUN_ATTEMPT':'1'}
            with mock.patch.dict(M.os.environ, env, clear=True):
                for lane in ('apple', 'desktop', 'android-splits'):
                    with mock.patch('sys.argv', ['router', '--route-lane', lane]), mock.patch.object(M, 'read_live_bounded') as reader:
                        M.main()
                        reader.assert_not_called()
                        self.assertFalse(output.exists())
                with mock.patch('sys.argv', ['router', '--route-lane', 'android']), mock.patch.object(M, 'read_live_bounded', return_value=event('android')['pull_request']) as reader:
                    M.main()
                    reader.assert_called_once()
                    self.assertIn('platform=android\n', output.read_text())
                output.unlink()
                event_file.write_text(json.dumps(event('android-splits')))
                with mock.patch('sys.argv', ['router', '--route-lane', 'android']), mock.patch.object(M, 'read_live_bounded') as reader:
                    M.main();reader.assert_not_called();self.assertFalse(output.exists())
                with mock.patch('sys.argv', ['router', '--route-lane', 'android-splits']), mock.patch.object(M, 'read_live_bounded', return_value=event('android-splits')['pull_request']) as reader:
                    M.main();reader.assert_called_once()
                    self.assertIn('platform=android-splits\n',output.read_text())
                output.unlink()
                with mock.patch('sys.argv', ['router','--route-lane','apple','--expect-platform','android']), mock.patch.object(M,'read_live_bounded') as reader:
                    with self.assertRaises(SystemExit):
                        M.main()
                    reader.assert_not_called()
                    self.assertFalse(output.exists())

    def test_selective_missing_pair_fresh_exact_and_closed_mode_scope(self):
        selective='android-splits-play-arm64'
        e=event(selective)
        self.assertEqual(M.ANDROID_SPLIT_MODES[selective],('play','arm64'))
        self.assertEqual(M.ANDROID_SPLIT_MODES['android-splits'],('play','armv7','arm64','x64'))
        self.assertEqual(M.route(e,'1')['platform'],selective)
        self.assertIsNone(M.route(e,'2'))
        stale=copy.deepcopy(e);stale['changes']['body']['from']=line(selective)
        self.assertIsNone(M.route(stale,'1'))
        revoked=copy.deepcopy(e['pull_request']);revoked['body']='No authorization'
        self.assertFalse(M.live_matches(revoked,M.route(e,'1')))
        other=event('android-splits')['pull_request']
        self.assertFalse(M.live_matches(other,M.route(e,'1')))
        with tempfile.TemporaryDirectory() as d:
            event_file=Path(d)/'event.json';output=Path(d)/'output'
            event_file.write_text(json.dumps(e))
            env={'GITHUB_EVENT_PATH':str(event_file),'GITHUB_OUTPUT':str(output),'GITHUB_RUN_ATTEMPT':'1'}
            with mock.patch.dict(M.os.environ,env,clear=True):
                for lane in ('apple','desktop','android'):
                    with mock.patch('sys.argv',['router','--route-lane',lane]),mock.patch.object(M,'read_live_bounded') as read:
                        M.main();read.assert_not_called();self.assertFalse(output.exists())
                with mock.patch('sys.argv',['router','--route-lane','android-splits']),mock.patch.object(M,'read_live_bounded',return_value=e['pull_request']) as read:
                    M.main();read.assert_called_once()
                    self.assertIn('platform='+selective+'\n',output.read_text())
                output.unlink()
                for mode in ('play','arm64'):
                    with mock.patch('sys.argv',['router','--expect-platform',selective,'--expect-split-mode',mode]),mock.patch.object(M,'read_live_bounded',return_value=e['pull_request']) as read:
                        M.main();read.assert_called_once();self.assertFalse(output.exists())
                with mock.patch('sys.argv',['router','--expect-platform',selective]),mock.patch.object(M,'read_live_bounded') as read:
                    with self.assertRaises(SystemExit):M.main()
                    read.assert_not_called();self.assertFalse(output.exists())
                for mode in ('armv7','x64'):
                    with mock.patch('sys.argv',['router','--expect-platform',selective,'--expect-split-mode',mode]),mock.patch.object(M,'read_live_bounded') as read:
                        with self.assertRaises(SystemExit):M.main()
                        read.assert_not_called();self.assertFalse(output.exists())
                with mock.patch('sys.argv',['router','--expect-platform','android-splits','--expect-split-mode','play']),mock.patch.object(M,'read_live_bounded') as read:
                    with self.assertRaises(SystemExit):M.main()
                    read.assert_not_called()
                with mock.patch('sys.argv',['router','--expect-platform',selective,'--expect-split-mode','play']),mock.patch.object(M,'read_live_bounded',return_value=revoked) as read:
                    with self.assertRaises(SystemExit):M.main()
                    read.assert_called_once();self.assertFalse(output.exists())

    def test_play_only_new_exact_marker_and_mode(self):
        marker='android-splits-play-only';e=event(marker)
        self.assertEqual(M.ANDROID_SPLIT_MODES[marker],('play',))
        self.assertEqual(M.ANDROID_SPLIT_MODES['android-splits-play-arm64'],('play','arm64'))
        self.assertEqual(M.ANDROID_SPLIT_MODES['android-splits'],('play','armv7','arm64','x64'))
        selected=M.route(e,'1');self.assertEqual(selected['platform'],marker)
        self.assertIsNone(M.route(e,'2'))
        stale=copy.deepcopy(e);stale['changes']['body']['from']=line(marker);self.assertIsNone(M.route(stale,'1'))
        old=copy.deepcopy(e);old['pull_request']['body']=line(marker,OLD);self.assertIsNone(M.route(old,'1'))
        revoked=copy.deepcopy(e['pull_request']);revoked['body']='none';self.assertFalse(M.live_matches(revoked,selected))
        self.assertFalse(M.live_matches(event('android-splits-play-arm64')['pull_request'],selected))
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/'event.json';out=Path(d)/'output';f.write_text(json.dumps(e))
            env={'GITHUB_EVENT_PATH':str(f),'GITHUB_OUTPUT':str(out),'GITHUB_RUN_ATTEMPT':'1'}
            with mock.patch.dict(M.os.environ,env,clear=True):
                for mode in ('arm64','armv7','x64'):
                    with mock.patch('sys.argv',['router','--expect-platform',marker,'--expect-split-mode',mode]),mock.patch.object(M,'read_live_bounded') as read:
                        with self.assertRaises(SystemExit):M.main()
                        read.assert_not_called();self.assertFalse(out.exists())
                with mock.patch('sys.argv',['router','--expect-platform',marker]),mock.patch.object(M,'read_live_bounded') as read:
                    with self.assertRaises(SystemExit):M.main()
                    read.assert_not_called()
                with mock.patch('sys.argv',['router','--route-lane','android-splits']),mock.patch.object(M,'read_live_bounded',return_value=e['pull_request']) as read:
                    M.main();read.assert_called_once();self.assertIn('platform='+marker+'\n',out.read_text())
                out.unlink()
                with mock.patch('sys.argv',['router','--expect-platform',marker,'--expect-split-mode','play']),mock.patch.object(M,'read_live_bounded',return_value=e['pull_request']) as read:
                    M.main();read.assert_called_once();self.assertFalse(out.exists())
                with mock.patch('sys.argv',['router','--expect-platform',marker,'--expect-split-mode','play']),mock.patch.object(M,'read_live_bounded',return_value=revoked) as read:
                    with self.assertRaises(SystemExit):M.main()
                    read.assert_called_once();self.assertFalse(out.exists())

    def test_tv_marker_is_fresh_exact_and_exclusive_phone_unchanged(self):
        e=event('android-tv')
        selected=M.route(e,'1')
        self.assertEqual(selected,{'platform':'android-tv','source':SHA,'webview2_sha256':''})
        self.assertIn('android-tv',M.ROUTE_LANES['android'])
        for lane in ('apple','desktop','android-splits'):self.assertNotIn('android-tv',M.ROUTE_LANES[lane])
        self.assertIsNone(M.route(e,'2'))
        stale=copy.deepcopy(e);stale['changes']['body']['from']=line('android-tv')
        self.assertIsNone(M.route(stale,'1'))
        self.assertFalse(M.live_matches(event('android')['pull_request'],selected))
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/'event.json';out=Path(d)/'output';f.write_text(json.dumps(e))
            env={'GITHUB_EVENT_PATH':str(f),'GITHUB_OUTPUT':str(out),'GITHUB_RUN_ATTEMPT':'1'}
            with mock.patch.dict(M.os.environ,env,clear=True):
                with mock.patch('sys.argv',['router','--route-lane','android']),mock.patch.object(M,'read_live_bounded',return_value=e['pull_request']) as read:
                    M.main();read.assert_called_once();self.assertIn('platform=android-tv\n',out.read_text())
                out.unlink()
                with mock.patch('sys.argv',['router','--expect-platform','android']),mock.patch.object(M,'read_live_bounded') as read:
                    with self.assertRaises(SystemExit):M.main()
                    read.assert_not_called()
                with mock.patch('sys.argv',['router','--expect-platform','android-tv']),mock.patch.object(M,'read_live_bounded',return_value=event('android')['pull_request']) as read:
                    with self.assertRaises(SystemExit):M.main()
                    read.assert_called_once();self.assertFalse(out.exists())

    def test_migration_distinct_exclusive_new_marker(self):
        e=event('android-migration'); selected=M.route(e,'1')
        self.assertEqual(selected['platform'],'android-migration')
        self.assertEqual(M.ROUTE_LANES['android-migration'],frozenset(('android-migration',)))
        for lane in ('apple','desktop','android','android-splits'):
            self.assertNotIn('android-migration',M.ROUTE_LANES[lane])
        self.assertTrue(M.live_matches(e['pull_request'],selected))
        for other in ('android','android-tv','android-splits','linux-app','ios'):
            mixed=event('android-migration');mixed['pull_request']['body']+='\n'+line(other)
            self.assertIsNone(M.route(mixed,'1'))
        self.assertIsNone(M.route(e,'2'));e['changes']['body']['from']=line('android-migration');self.assertIsNone(M.route(e,'1'))

    def test_explicit_job_token_fixed_get_no_proxy_or_redirect(self):
        token='synthetic_unit_test_token_1234567890';opener=mock.MagicMock();response=opener.open.return_value.__enter__.return_value
        response.geturl.return_value=M.URL;response.read.return_value=json.dumps(event('android-migration')['pull_request']).encode()
        with mock.patch.object(M.urllib.request,'build_opener',return_value=opener) as build:
            self.assertEqual(M.read_live(token),event('android-migration')['pull_request'])
            handlers=build.call_args.args;self.assertIsInstance(handlers[0],M.urllib.request.ProxyHandler);self.assertEqual(handlers[0].proxies,{})
            self.assertIsNone(handlers[1].redirect_request(None,None,302,None,None,'https://example.invalid/'))
            req=opener.open.call_args.args[0];self.assertEqual(req.full_url,M.URL);self.assertEqual(req.get_method(),'GET');self.assertEqual(req.get_header('Authorization'),'Bearer '+token)
            response.geturl.return_value='https://example.invalid/';response.read.reset_mock()
            with self.assertRaisesRegex(M.LiveMetadataError,'^redirect$'):M.read_live(token)
            response.read.assert_not_called()

    def test_migration_job_token_only_explicit_same_repo_event_and_never_output(self):
        token='synthetic_unit_test_token_1234567890'
        with tempfile.TemporaryDirectory() as d:
            ep=Path(d)/'event.json';out=Path(d)/'output';ep.write_text(json.dumps(event('android-migration')))
            env={'GITHUB_EVENT_PATH':str(ep),'GITHUB_OUTPUT':str(out),'GITHUB_RUN_ATTEMPT':'1','GITHUB_RUN_ID':'12345','GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':M.REPO,'GITHUB_EVENT_NAME':'pull_request',M.JOB_PR_TOKEN_ENV:token}
            with mock.patch.dict(M.os.environ,env,clear=True),mock.patch('sys.argv',['router','--route-lane','android-migration','--use-job-pr-read-token']),mock.patch.object(M,'read_live_bounded',return_value=event('android-migration')['pull_request']) as reader,contextlib.redirect_stdout(io.StringIO()) as log:
                M.main();reader.assert_called_once_with(token);self.assertNotIn(M.JOB_PR_TOKEN_ENV,M.os.environ)
                self.assertNotIn(token,log.getvalue());self.assertNotIn(token,out.read_text())
            for argv,mut in [(['router','--route-lane','android-migration'],{}),(['router','--route-lane','android','--use-job-pr-read-token'],{}),(['router','--route-lane','android-migration','--use-job-pr-read-token'],{'GITHUB_REPOSITORY':'wrong'}),(['router','--route-lane','android-migration','--use-job-pr-read-token'],{M.JOB_PR_TOKEN_ENV:'bad\nheader'}),(['router','--route-lane','android-migration','--use-job-pr-read-token'],{M.JOB_PR_TOKEN_ENV:''})]:
                with mock.patch.dict(M.os.environ,env|mut,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M,'read_live_bounded') as reader:
                    with self.assertRaises(SystemExit):M.main()
                    reader.assert_not_called()
            # Existing stale or mixed-marker event must not make any request,
            # even when an explicit migration step token was supplied.
            wrong=event('android-migration');wrong['pull_request']['body']+='\n'+line('ios');ep.write_text(json.dumps(wrong))
            with mock.patch.dict(M.os.environ,env,clear=True),mock.patch('sys.argv',['router','--route-lane','android-migration','--use-job-pr-read-token']),mock.patch.object(M,'read_live_bounded') as reader:
                M.main();reader.assert_not_called()

    def test_opaque_job_bearer_syntax_and_missing_or_malformed_fail_closed(self):
        with tempfile.TemporaryDirectory() as d:
            ep=Path(d)/'event.json';out=Path(d)/'output';ep.write_text(json.dumps(event('android-migration')))
            env={'GITHUB_EVENT_PATH':str(ep),'GITHUB_OUTPUT':str(out),'GITHUB_RUN_ATTEMPT':'1','GITHUB_RUN_ID':'12345','GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':M.REPO,'GITHUB_EVENT_NAME':'pull_request'}
            argv=['router','--route-lane','android-migration','--use-job-pr-read-token']
            for token in ('A','synthetic.fake.header.signature','synthetic._~-+/==','A'*8192,'synthetic.'+'B'*1024+'.C'):
                with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',argv),mock.patch.object(M,'read_live_bounded',return_value=event('android-migration')['pull_request']) as reader,contextlib.redirect_stdout(io.StringIO()) as log:
                    M.main();reader.assert_called_once_with(token);self.assertNotIn(M.JOB_PR_TOKEN_ENV,M.os.environ)
                    if len(token)>1:
                        self.assertNotIn(token,log.getvalue());self.assertNotIn(token,out.read_text())
            for token in (None,'',' ','. A','A\r\nB','A\tB','A=B','===','A:foo','A\x7f','Aé','A'*8193):
                supplied={} if token is None else {M.JOB_PR_TOKEN_ENV:token}
                category='missing' if token is None or token=='' else 'malformed'
                with mock.patch.dict(M.os.environ,env|supplied,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M,'read_live_bounded') as reader,contextlib.redirect_stdout(io.StringIO()) as log:
                    with self.assertRaisesRegex(SystemExit,'^Held: migration job PR read token '+category+'$'):
                        M.main()
                    reader.assert_not_called();self.assertNotIn(M.JOB_PR_TOKEN_ENV,M.os.environ);self.assertEqual(log.getvalue(),'')

    def test_authenticated_rate_policy_reuses_same_token_no_anonymous_fallback(self):
        token='synthetic_unit_test_token_1234567890';current=event('android-migration')['pull_request']
        limited=M.urllib.error.HTTPError(M.URL,429,'limited',{'Retry-After':'4'},None)
        with mock.patch.object(M,'read_live',side_effect=[limited,current]) as reader,mock.patch.object(M.time,'sleep') as sleep:
            self.assertEqual(M.read_live_bounded(token),current);self.assertEqual(reader.call_args_list,[mock.call(token),mock.call(token)]);sleep.assert_called_once_with(5)
        denied=M.urllib.error.HTTPError(M.URL,403,'denied',{},None)
        with mock.patch.object(M,'read_live',side_effect=denied) as reader,mock.patch.object(M.time,'sleep') as sleep:
            with self.assertRaises(M.LiveMetadataError):M.read_live_bounded(token)
            reader.assert_called_once_with(token);sleep.assert_not_called()
        excess=M.urllib.error.HTTPError(M.URL,429,'long',{ 'Retry-After':'1606'},None)
        with mock.patch.object(M,'read_live',side_effect=excess) as reader,mock.patch.object(M.time,'time',return_value=1000),mock.patch.object(M.time,'sleep') as sleep,contextlib.redirect_stdout(io.StringIO()) as log:
            with self.assertRaisesRegex(M.LiveMetadataError,'^http-rate-wait-exceeds-bound$'):M.read_live_bounded(token)
            reader.assert_called_once_with(token);sleep.assert_not_called();self.assertIn('wait_seconds=1607 not_before_epoch_seconds=2607',log.getvalue());self.assertNotIn(token,log.getvalue())

    def test_migration_phase_proof_is_nonsecret_current_event_run_phase_and_fresh(self):
        token='synthetic_unit_test_token_1234567890'
        with tempfile.TemporaryDirectory() as d:
            ep=Path(d)/'event.json';out=Path(d)/'output';ep.write_text(json.dumps(event('android-migration')))
            env={'GITHUB_EVENT_PATH':str(ep),'GITHUB_OUTPUT':str(out),'GITHUB_RUN_ATTEMPT':'1','GITHUB_RUN_ID':'12345','GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':M.REPO,'GITHUB_EVENT_NAME':'pull_request'}
            with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',['router','--expect-platform','android-migration','--use-job-pr-read-token','--migration-live-phase','build']),mock.patch.object(M,'read_live_bounded',return_value=event('android-migration')['pull_request']) as reader,mock.patch.object(M.time,'time',return_value=1000):
                M.main();reader.assert_called_once_with(token)
            proof=dict(line.split('=',1) for line in out.read_text().splitlines());self.assertEqual(set(proof),{'live_source','live_phase','live_run_id','live_attempt','live_verified_epoch'});self.assertNotIn(token,out.read_text())
            proof_env={'OCF_HELD_LIVE_'+k.removeprefix('live_').upper():v for k,v in proof.items()}
            argv=['router','--expect-platform','android-migration','--check-migration-phase-proof','build']
            with mock.patch.dict(M.os.environ,env|proof_env,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M.time,'time',return_value=1001),mock.patch.object(M,'read_live_bounded') as reader:
                M.main();reader.assert_not_called()
            for mut,now in [({'OCF_HELD_LIVE_SOURCE':OLD},1001),({'OCF_HELD_LIVE_PHASE':'guest'},1001),({'OCF_HELD_LIVE_RUN_ID':'99999'},1001),({'OCF_HELD_LIVE_ATTEMPT':'2'},1001),({},1181),({},999)]:
                with mock.patch.dict(M.os.environ,env|proof_env|mut,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M.time,'time',return_value=now),mock.patch.object(M,'read_live_bounded') as reader:
                    with self.assertRaises(SystemExit):M.main()
                    reader.assert_not_called()

    def test_witness_lane_exclusive_and_authenticated_phase_bound(self):
        lane='android-migration-full'
        e=event(lane);selected=M.route(e,'1');self.assertEqual(selected['platform'],lane)
        self.assertEqual(M.ROUTE_LANES[lane],frozenset((lane,)))
        for other in ('apple','desktop','android','android-splits','android-migration'):
            self.assertNotIn(lane,M.ROUTE_LANES[other])
        for other in ('android-migration','android-migration-box','android','android-tv','linux-app','ios'):
            mixed=event(lane);mixed['pull_request']['body']+='\n'+line(other)
            self.assertIsNone(M.route(mixed,'1'))
        self.assertTrue(M.live_matches(e['pull_request'],selected));self.assertIsNone(M.route(e,'2'))
        e['changes']['body']['from']=line(lane);self.assertIsNone(M.route(e,'1'))
        token='opaque.synthetic._~-+/=='
        with tempfile.TemporaryDirectory() as d:
            ep=Path(d)/'event.json';out=Path(d)/'output';ep.write_text(json.dumps(event(lane)))
            env={'GITHUB_EVENT_PATH':str(ep),'GITHUB_OUTPUT':str(out),'GITHUB_RUN_ATTEMPT':'1','GITHUB_RUN_ID':'12345','GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':M.REPO,'GITHUB_EVENT_NAME':'pull_request'}
            with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',['router','--route-lane',lane,'--use-job-pr-read-token']),mock.patch.object(M,'read_live_bounded',return_value=event(lane)['pull_request']) as reader,contextlib.redirect_stdout(io.StringIO()) as log:
                M.main();reader.assert_called_once_with(token);self.assertNotIn(M.JOB_PR_TOKEN_ENV,M.os.environ);self.assertNotIn(token,log.getvalue());self.assertNotIn(token,out.read_text())
            ep.write_text(json.dumps(event('android-migration')))
            with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',['router','--route-lane',lane,'--use-job-pr-read-token']),mock.patch.object(M,'read_live_bounded') as reader:
                M.main();reader.assert_not_called()
            ep.write_text(json.dumps(event(lane)))
            for phase in ('build','guest'):
                out.write_text('')
                with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',['router','--expect-platform',lane,'--use-job-pr-read-token','--migration-live-phase',phase]),mock.patch.object(M,'read_live_bounded',return_value=event(lane)['pull_request']) as reader,mock.patch.object(M.time,'time',return_value=1000),contextlib.redirect_stdout(io.StringIO()) as log:
                    M.main();reader.assert_called_once_with(token);self.assertNotIn(M.JOB_PR_TOKEN_ENV,M.os.environ);self.assertNotIn(token,log.getvalue())
                proof=dict(x.split('=',1) for x in out.read_text().splitlines());self.assertEqual(proof['live_platform'],lane);self.assertNotIn(token,out.read_text())
                self.assertEqual(set(proof),{'live_platform','live_source','live_phase','live_run_id','live_attempt','live_verified_epoch'})
                proof_env={'OCF_HELD_LIVE_'+k.removeprefix('live_').upper():v for k,v in proof.items()}
                argv=['router','--expect-platform',lane,'--check-migration-phase-proof',phase]
                with mock.patch.dict(M.os.environ,env|proof_env,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M.time,'time',return_value=1001),mock.patch.object(M,'read_live_bounded') as reader:
                    M.main();reader.assert_not_called()
                for mut,now in [({'OCF_HELD_LIVE_PLATFORM':'android-migration'},1001),({'OCF_HELD_LIVE_PLATFORM':'android-migration-box'},1001),({'OCF_HELD_LIVE_PLATFORM':''},1001),({'OCF_HELD_LIVE_SOURCE':OLD},1001),({'OCF_HELD_LIVE_PHASE':'wrong'},1001),({'OCF_HELD_LIVE_RUN_ID':'99999'},1001),({'OCF_HELD_LIVE_ATTEMPT':'2'},1001),({M.JOB_PR_TOKEN_ENV:token},1001),({},1181),({},999)]:
                    with mock.patch.dict(M.os.environ,env|proof_env|mut,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M.time,'time',return_value=now),mock.patch.object(M,'read_live_bounded') as reader:
                        with self.assertRaises(SystemExit):M.main()
                        reader.assert_not_called()
                ep.write_text(json.dumps(event('android-migration')))
                with mock.patch.dict(M.os.environ,env|proof_env,clear=True),mock.patch('sys.argv',['router','--expect-platform','android-migration','--check-migration-phase-proof',phase]),mock.patch.object(M.time,'time',return_value=1001),mock.patch.object(M,'read_live_bounded') as reader:
                    with self.assertRaises(SystemExit):M.main()
                    reader.assert_not_called()
                ep.write_text(json.dumps(event(lane)))

    def test_split_live_token_and_phase_bound_to_mode_platform_and_run(self):
        token='synthetic.unit.test.token'
        platform='android-splits-play-arm64';mode='play'
        with tempfile.TemporaryDirectory() as d:
            ep=Path(d)/'event.json';out=Path(d)/'output';ep.write_text(json.dumps(event(platform)))
            env={'GITHUB_EVENT_PATH':str(ep),'GITHUB_OUTPUT':str(out),'GITHUB_RUN_ATTEMPT':'1','GITHUB_RUN_ID':'12345','GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':M.REPO,'GITHUB_EVENT_NAME':'pull_request'}
            with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',['router','--route-lane','android-splits','--use-job-pr-read-token']),mock.patch.object(M,'read_live_bounded',return_value=event(platform)['pull_request']) as reader,contextlib.redirect_stdout(io.StringIO()) as log:
                M.main();reader.assert_called_once_with(token);self.assertNotIn(token,log.getvalue());self.assertNotIn(token,out.read_text())
            for phase in ('build','guest'):
                out.write_text('')
                prefix=['router','--expect-platform',platform,'--expect-split-mode',mode]
                with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',prefix+['--use-job-pr-read-token','--split-live-phase',phase]),mock.patch.object(M,'read_live_bounded',return_value=event(platform)['pull_request']) as reader,mock.patch.object(M.time,'time',return_value=1000):
                    M.main();reader.assert_called_once_with(token);self.assertNotIn(M.JOB_PR_TOKEN_ENV,M.os.environ)
                proof=dict(x.split('=',1) for x in out.read_text().splitlines());self.assertEqual(proof['live_mode'],mode);self.assertEqual(proof['live_platform'],platform);self.assertNotIn(token,out.read_text())
                proof_env={'OCF_HELD_SPLIT_'+k.removeprefix('live_').upper():v for k,v in proof.items()}
                argv=prefix+['--check-split-phase-proof',phase]
                with mock.patch.dict(M.os.environ,env|proof_env,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M.time,'time',return_value=1001),mock.patch.object(M,'read_live_bounded') as reader:
                    M.main();reader.assert_not_called()
                for mut,now in [({'OCF_HELD_SPLIT_MODE':'arm64'},1001),({'OCF_HELD_SPLIT_PLATFORM':'android-splits'},1001),({'OCF_HELD_SPLIT_SOURCE':OLD},1001),({'OCF_HELD_SPLIT_PHASE':'wrong'},1001),({'OCF_HELD_SPLIT_RUN_ID':'99999'},1001),({'OCF_HELD_SPLIT_ATTEMPT':'2'},1001),({M.JOB_PR_TOKEN_ENV:token},1001),({},1181),({},999)]:
                    with mock.patch.dict(M.os.environ,env|proof_env|mut,clear=True),mock.patch('sys.argv',argv),mock.patch.object(M.time,'time',return_value=now),mock.patch.object(M,'read_live_bounded') as reader:
                        with self.assertRaises(SystemExit):M.main()
                        reader.assert_not_called()
            for args in (['router','--route-lane','android','--use-job-pr-read-token'],['router','--expect-platform',platform,'--expect-split-mode','armv7','--use-job-pr-read-token'],['router','--expect-platform',platform,'--expect-split-mode','arm64','--split-live-phase','guest','--use-job-pr-read-token']):
                with mock.patch.dict(M.os.environ,env|{M.JOB_PR_TOKEN_ENV:token},clear=True),mock.patch('sys.argv',args),mock.patch.object(M,'read_live_bounded') as reader:
                    with self.assertRaises(SystemExit):M.main()
                    reader.assert_not_called()

    def test_split_workflow_token_only_scoped_metadata_steps(self):
        root=Path(__file__).resolve().parents[2];data=(root/'.github/workflows/guided-android-split-qualification.yml').read_text()
        self.assertIn('pull-requests: read',data)
        for section in data.split('      - name: ')[1:]:
            if 'OCF_HELD_PR_READ_TOKEN:' in section:
                self.assertIn('--use-job-pr-read-token',section);self.assertNotIn('guided-android-split-qa.sh',section);self.assertNotIn('emulator/emulator',section);self.assertNotIn('flutter build',section)
        self.assertEqual(data.count('OCF_HELD_PR_READ_TOKEN: ${{ github.token }}'),4)
        self.assertIn('--check-split-phase-proof guest',data)
        self.assertIn('--check-split-phase-proof build',(root/'packaging/guided-android-split-qa.sh').read_text())

    def test_workflow_wiring_is_edited_only_readonly_and_serial(self):
        root=Path(__file__).resolve().parents[2]
        files=['apple-guided-native-host-proof.yml','guided-desktop-native-proof.yml','guided-android-runtime-qualification.yml','guided-android-split-qualification.yml','guided-android-migration-qualification.yml']
        for name, lane in zip(files, ('apple','desktop','android','android-splits','android-migration')):
            data=(root/'.github/workflows'/name).read_text()
            self.assertIn('types: [edited]',data)
            self.assertNotIn('workflow_dispatch:',data)
            self.assertNotIn('pull_request_target:',data)
            self.assertNotIn('secrets.',data)
            self.assertIn('contents: read',data)
            self.assertIn('persist-credentials: false',data)
            exact_pr = 604 if lane == 'apple' else 601 if lane == 'desktop' else 591
            self.assertIn(f'github.event.pull_request.number == {exact_pr}',data)
            self.assertIn('needs.route.outputs.source',data)
            self.assertIn('ocf-guided-native-host-serial-',data)
            self.assertIn('cancel-in-progress: false',data)
            self.assertIn('--expect-platform',data)
            self.assertIn('--route-lane '+lane,data)
        desktop=(root/'.github/workflows'/files[1]).read_text()
        self.assertIn("needs.route.outputs.platform == 'windows' && needs.route.outputs.webview2_sha256 != ''",desktop)
        native=desktop.split('  windows:\n',1)[1].split('  windows-sdk:\n',1)[0]
        self.assertIn('--expect-platform windows',native)
        self.assertIn('verify-guided-webview2-sdk-signature.py',native)
        self.assertIn('--held-native-archive $archive',native)
        self.assertIn('Get-FileHash -LiteralPath $archive -Algorithm SHA256',native)
        self.assertNotIn('nuget verify -Signatures',native)
        self.assertNotIn('Invoke-WebRequest',native)
        # Scope the signature-only assertions to that job, not later package jobs.
        signature=desktop.split('  windows-sdk:\n',1)[1].split('  linux-package:\n',1)[0]
        self.assertIn("needs.route.outputs.platform == 'windows-sdk'",signature)
        self.assertIn('--expect-platform windows-sdk',signature)
        self.assertIn('verify-guided-webview2-sdk-signature.py',signature)
        self.assertNotIn('--held-native-archive',signature)
        self.assertNotIn('flutter build',signature)
        self.assertNotIn('stage-windows-guided-webview2',signature)
        self.assertIn('ocf-guided-webview2-sdk-signature-receipt.json',signature)
        self.assertNotIn('inputs.webview2_sha256',desktop)

        android=(root/'.github/workflows'/files[2]).read_text()
        self.assertIn("needs.route.outputs.platform == 'android'",android)
        self.assertIn('SOURCE: ${{ needs.route.outputs.source }}',android)
        self.assertIn('git archive "$SOURCE"',android)
        self.assertIn('test "$(git rev-parse HEAD)" = "$SOURCE"',android)
        self.assertNotIn('git merge-base --is-ancestor',android)
        self.assertIn('--expect-platform android',android)
        self.assertIn('--guided-qualification',android)
        self.assertIn('Publish only synthetic QA observations, never APK or key',android)
        self.assertNotIn('7d3c62bcd6aa36bbaf798eb065b190fceb5d694b',android)

if __name__=='__main__':
    unittest.main()
