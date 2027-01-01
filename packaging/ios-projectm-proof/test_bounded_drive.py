# SPDX-License-Identifier: Apache-2.0
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('bounded_drive', Path(__file__).with_name('bounded-drive.py'))
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)


class BoundedDriveTest(unittest.TestCase):
    def check(self, code, startup=2, total=3):
        with tempfile.TemporaryDirectory() as temp, contextlib.redirect_stdout(io.StringIO()) as output:
            log = Path(temp) / 'drive.log'
            result = M.run([sys.executable, '-u', '-c', code], startup, total, log)
            return result, output.getvalue(), log.read_text()

    def test_continuous_watchdog_is_bounded_and_stale_data_never_renews(self):
        row={'step':1,'elapsedMs':1000}
        watch=M.ContinuousProgressWatchdog(lambda:row)
        self.assertFalse(watch.stale(0));self.assertFalse(watch.stale(299))
        self.assertTrue(watch.stale(300))
        row.update(step=2,elapsedMs=300000)
        self.assertFalse(watch.stale(301))
        row.update(step=3,elapsedMs=0)
        self.assertFalse(watch.stale(600));self.assertTrue(watch.stale(601))
        absent=M.ContinuousProgressWatchdog(lambda:None)
        self.assertFalse(absent.stale(0));self.assertTrue(absent.stale(300))

    def test_continuous_watchdog_reads_only_valid_closed_source_checkpoint(self):
        source='a'*40
        fixture={'schema':2,'source':source,'mode':'first','stage':'catalog','step':1,'elapsedMs':4000000,
                 'ordinal':0,'accepted':0,'catalogPhase':'before','runtimeQualified':False,
                 'catalogTiming':{key:[0]*9 for key in ('selection','pcm','frame','selectionState')}}
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);(root/'tmp').mkdir();file=root/'tmp'/'ocf-ios-projectm-proof-progress-v1.json'
            file.write_text(json.dumps(fixture))
            watch=M.continuous_watchdog(root,source)
            self.assertFalse(watch.stale(0));self.assertEqual(watch.step,1);self.assertTrue(file.exists())
            fixture['step']=2;fixture['source']='b'*40;file.write_text(json.dumps(fixture))
            self.assertTrue(watch.stale(300));self.assertEqual(watch.step,1)

    def test_actual_discovery_and_success(self):
        result, output, _ = self.check("print('VM Service URL on device: http://127.0.0.1:1234/private/')")
        self.assertEqual(result, 0)
        self.assertIn('discovery observed', output)

    def test_existing_app_requires_actual_connection_not_connecting(self):
        result, output, _ = self.check("print('VMServiceFlutterDriver: Connected to Flutter application.')")
        self.assertEqual(result, 0)
        self.assertIn('discovery observed', output)
        result, _, _ = self.check("print('VMServiceFlutterDriver: Connecting to Flutter application at http://127.0.0.1:1234/')")
        self.assertEqual(result, 1)

    def test_startup_deadline_and_redaction(self):
        result, output, log = self.check("import time; print('debug http://127.0.0.1:1234/private/'); time.sleep(10)", .4, 2)
        self.assertEqual(result, 1)
        self.assertIn('discovery timeout', output)
        self.assertNotIn('private/', output)
        self.assertIn('private/', log)

    def test_success_without_actual_debug_discovery_is_not_admitted(self):
        result, _, _ = self.check("print('no debug session')")
        self.assertEqual(result, 1)

    def test_nonzero_after_discovery_is_not_admitted(self):
        result, _, _ = self.check("import sys; print('VM Service URL on device: http://127.0.0.1:1234/'); sys.exit(1)")
        self.assertEqual(result, 1)

    def test_flutter_failure_survives_noisy_simulator_shutdown(self):
        code = (
            "import sys; print('VMServiceFlutterDriver: Connected to Flutter application.'); "
            "print('Gallery terminal witness: renderer-rejected http://127.0.0.1:1234/private/'); "
            "print('Visual texture/PCM terminal witness:'); "
            "print('OCF visual witness open.state=ready'); "
            "print('OCF visual witness frame.animate=false'); "
            "print('OCF visual witness selection.ordinal=317'); "
            "print('OCF visual witness frame.selectionPhase=load-original'); "
            "print('OCF visual witness frame.rendererStage=104'); "
            "print('OCF visual witness frame.selectionPhase=frame-gl-error-1282'); "
            "print('OCF gallery witness requestedOrdinal=0'); "
            "print('OCF gallery witness frame.selectionPhase=render-frame'); "
            "print('OCF quick witness warning=1'); "
            "print('Fullscreen terminal witness:'); "
            "print('OCF fullscreen witness allTextureCount=2'); "
            "print('OCF fullscreen witness allTextureIds=[0, 0]'); "
            "[print('unrelated device log', i) for i in range(300)]; sys.exit(1)"
        )
        result, output, log = self.check(code)
        self.assertEqual(result, 1)
        self.assertIn('Retained bounded Flutter driver/test diagnostics:', output)
        self.assertIn('Gallery terminal witness: renderer-rejected [URL omitted]', output)
        self.assertIn('Visual texture/PCM terminal witness:', output)
        self.assertIn('OCF visual witness open.state=ready', output)
        self.assertIn('OCF visual witness frame.animate=false', output)
        self.assertIn('OCF visual witness selection.ordinal=317', output)
        self.assertIn('OCF visual witness frame.selectionPhase=load-original', output)
        self.assertIn('OCF visual witness frame.rendererStage=104', output)
        self.assertIn('OCF visual witness frame.selectionPhase=frame-gl-error-1282', output)
        self.assertIn('OCF gallery witness requestedOrdinal=0', output)
        self.assertIn('OCF gallery witness frame.selectionPhase=render-frame', output)
        self.assertIn('OCF quick witness warning=1', output)
        self.assertIn('Fullscreen terminal witness:', output)
        self.assertIn('OCF fullscreen witness allTextureCount=2', output)
        self.assertIn('OCF fullscreen witness allTextureIds=[0, 0]', output)
        self.assertNotIn('private/', output)
        self.assertIn('private/', log)

    def test_driver_exception_context_survives_simulator_shutdown_without_raw_payload(self):
        code = (
            "import sys; print('VMServiceFlutterDriver: Connected to Flutter application.'); "
            "print('[        ] Unhandled exception:'); "
            "print('[        ] DriverError: Failed to fulfill RequestData due to remote error'); "
            "print('[        ] Original error: WebSocketChannelException: PRIVATE-ERROR http://127.0.0.1:1234/private/'); "
            "print('[        ] #0      unrelatedFunction (/private/secret.dart:1:2)'); "
            "print('[        ] #1      VMServiceFlutterDriver.sendCommand (/private/driver.dart:1:2)'); "
            "print('[        ] #2      FlutterDriver.requestData (/private/driver.dart:3:4)'); "
            "print('[        ] #3      integrationDriver (/private/integration.dart:5:6)'); "
            "[print('APS shutdown noise', i) for i in range(300)]; sys.exit(1)"
        )
        result, output, log = self.check(code)
        self.assertEqual(result, 1)
        self.assertIn('OCF driver exception error=DriverError.requestData.remote', output)
        self.assertIn('OCF driver exception original=WebSocketChannelException', output)
        self.assertIn('OCF driver exception frame=FlutterDriver.requestData', output)
        self.assertIn('OCF driver exception frame=integrationDriver', output)
        self.assertNotIn('PRIVATE-ERROR', output)
        self.assertNotIn('/private/', output)
        self.assertIn('PRIVATE-ERROR', log)

    def test_unknown_driver_error_is_explicit_without_arbitrary_context(self):
        code = (
            "import sys; print('VMServiceFlutterDriver: Connected to Flutter application.'); "
            "print('[        ] Unhandled exception:'); "
            "print('[        ] arbitrary private exception text'); "
            "[print('APS shutdown noise', i) for i in range(300)]; sys.exit(1)"
        )
        result, output, _ = self.check(code)
        self.assertEqual(result, 1)
        self.assertIn('OCF driver exception error=unclassified', output)
        self.assertNotIn('arbitrary private exception text', output)

    def test_catalog_artifact_preserves_exact_bounded_checkpoint_on_nonzero(self):
        code = ("import sys; print('VMServiceFlutterDriver: Connected to Flutter application.'); "
                "print('OCF catalog checkpoint ordinal=23 accepted=23 phase=select'); "
                "print('Catalog terminal witness:'); "
                "print('OCF catalog witness ordinal=23'); "
                "print('OCF catalog witness accepted=23'); "
                "print('OCF catalog witness selected=false'); "
                "print('OCF catalog witness failureKind=timeout'); "
                "print('OCF catalog witness failureElapsedMs=30005'); "
                "print('OCF catalog witness failureKind=https://private.example/exception'); "
                "print('OCF catalog witness failureElapsedMs=999999999'); "
                "print('OCF catalog witness selection.state=renderer-rejected'); "
                "print('OCF catalog witness frame.selectionPhase=selection-compatibility-callback'); "
                "print('OCF catalog witness frame.selectionPhase=https://private.example/value'); "
                "print('OCF catalog witness privatePath=/private/secret'); "
                "[print('unrelated shutdown noise',i) for i in range(300)];sys.exit(1)")
        with tempfile.TemporaryDirectory() as temp, contextlib.redirect_stdout(io.StringIO()) as output:
            path=Path(temp)/'catalog.json'
            result=M.run([sys.executable,'-u','-c',code],2,3,Path(temp)/'drive.log',catalog_path=path,source='1'*40,phase='first')
            row=json.loads(path.read_text());self.assertEqual(result,1)
            self.assertEqual(row['checkpoint'],{'ordinal':23,'accepted':23,'phase':'select'})
            self.assertEqual(row['terminal']['frame.selectionPhase'],'selection-compatibility-callback')
            self.assertEqual(row['terminal']['selected'],False)
            self.assertEqual(row['terminal']['failureKind'],'timeout')
            self.assertEqual(row['terminal']['failureElapsedMs'],30005)
            self.assertFalse(row['driver_success']);self.assertFalse(row['native_catalog_qualified'])
            self.assertNotIn('private',path.read_text())
            self.assertNotIn('private.example',output.getvalue())
            self.assertNotIn('/private/secret',output.getvalue())
            self.assertEqual(row['expected_manifest_sha256'],M._CATALOG_HASHES)
            self.assertLess(path.stat().st_size,4096)

    def test_catalog_artifact_exists_when_startup_times_out(self):
        with tempfile.TemporaryDirectory() as temp, contextlib.redirect_stdout(io.StringIO()):
            path=Path(temp)/'catalog.json'
            result=M.run([sys.executable,'-u','-c','import time;time.sleep(5)'],.2,1,Path(temp)/'drive.log',catalog_path=path,source='2'*40,phase='cold')
            self.assertEqual(result,1)
            row=json.loads(path.read_text());self.assertIsNone(row['checkpoint']);self.assertEqual(row['terminal'],{})
            self.assertFalse(row['driver_success']);self.assertFalse(row['native_catalog_qualified'])

    def test_driver_health_and_response_are_distinct_from_catalog_progress(self):
        for response in (False,True):
            code=("import sys; print('VMServiceFlutterDriver: Isolate is paused at start.'); "
                  "print('VMServiceFlutterDriver: Connected to Flutter application.'); " +
                  ("print('Failure Details:'); " if response else "") + "sys.exit(1)")
            with tempfile.TemporaryDirectory() as temp, contextlib.redirect_stdout(io.StringIO()):
                path=Path(temp)/'catalog.json'
                result=M.run([sys.executable,'-u','-c',code],2,3,Path(temp)/'drive.log',catalog_path=path,source='1'*40,phase='first')
                row=json.loads(path.read_text());self.assertEqual(result,1)
                self.assertTrue(row['vm_service_discovered']);self.assertTrue(row['driver_health_connected'])
                self.assertEqual(row['integration_response_observed'],response)
                self.assertIsNone(row['checkpoint']);self.assertFalse(row['native_catalog_qualified'])

    def test_flutter_framework_heading_arms_closed_failure_classifier(self):
        code="import sys; print('VMServiceFlutterDriver: Connected to Flutter application.'); print('EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK'); print('The following TestFailure was thrown running a test:'); print('private http://127.0.0.1:1234/secret/'); sys.exit(1)"
        result,output,_=self.check(code)
        self.assertEqual(result,1);self.assertIn('OCF driver exception error=TestFailure',output);self.assertNotIn('secret/',output)
    def test_precise_phase_progress_is_monotonic_not_a_qualification(self):
        row={'phase':'setup-renderer-id','accepted':0};w=M.ShardProgressWatchdog(lambda:row)
        self.assertFalse(w.stale(0));row.update(phase='select-checks',accepted=0);self.assertFalse(w.stale(299))
        row.update(phase='presets-visited',accepted=70);self.assertFalse(w.stale(500));row.update(phase='native-close');self.assertFalse(w.stale(700));row.update(phase='post-close-frame');self.assertFalse(w.stale(900));row.update(phase='presets-visited');self.assertTrue(w.stale(1200))

    def test_total_deadline_after_debug_discovery(self):
        result, output, _ = self.check("import time; print('VM Service URL on device: http://127.0.0.1:1234/'); time.sleep(10)", .4, .8)
        self.assertEqual(result, 1)
        self.assertIn('total phase timeout', output)


class ShardProgress(unittest.TestCase):
 def test_exact_progress_never_accepts_stale_or_reverse(self):
  state={'phase':'setup-welcome','accepted':0};w=M.ShardProgressWatchdog(lambda:state)
  self.assertFalse(w.stale(0));self.assertFalse(w.stale(299))
  state.update(phase='setup-pack');self.assertFalse(w.stale(300))
  state.update(phase='select',accepted=0);self.assertFalse(w.stale(590))
  state.update(phase='frame',accepted=2);self.assertFalse(w.stale(890))
  state.update(phase='select',accepted=1);self.assertFalse(w.stale(1189));self.assertTrue(w.stale(1190))
 def test_no_heartbeat_fails_after_bound(self):
  w=M.ShardProgressWatchdog(lambda:None);self.assertFalse(w.stale(0));self.assertTrue(w.stale(300))
