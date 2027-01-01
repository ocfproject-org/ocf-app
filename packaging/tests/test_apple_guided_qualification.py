#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import importlib.util
import subprocess
import sys
import json
import re
from pathlib import Path
import shutil
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('guided_apple', ROOT/'packaging/prepare-apple-guided-visual.py')
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)

class AppleGuidedQualification(unittest.TestCase):
    def archive(self, dest):
        for file in ['pubspec.yaml', MODULE.HOST]:
            target = dest/file; target.parent.mkdir(parents=True,exist_ok=True); shutil.copy2(ROOT/file,target)
        for name in MODULE.RUNTIMES:
            for path in [f'docs/third-party/{name}', f'android/app/src/stillwater/assets/{name}']:
                target=dest/path; target.parent.mkdir(parents=True,exist_ok=True); shutil.copytree(ROOT/path,target)

    def test_held_driver_keeps_stages_and_source_position_without_path(self):
        with tempfile.TemporaryDirectory() as temp:
            raw=Path(temp)/'raw.log'
            driver=ROOT/'packaging/apple/run-guided-host-drive.py'
            command="print('GUIDED_APPLE_CHECK command=appearance timeout'); print('file:///Users/runner/private/apple_guided_host_test.dart:79:18'); print('http://127.0.0.1:9999/secret'); raise SystemExit(1)"
            result=subprocess.run([sys.executable,str(driver),'--log',str(raw),'--',sys.executable,'-c',command],capture_output=True,text=True)
            self.assertEqual(result.returncode,1)
            self.assertIn('command=appearance timeout',result.stdout)
            self.assertIn('[runner path omitted]:79:18',result.stdout)
            self.assertNotIn('/Users/runner',result.stdout)
            self.assertNotIn('127.0.0.1',result.stdout)
            self.assertNotIn('secret',result.stdout)

    def test_native_host_proof_selects_ordinary_practice_before_play(self):
        proof=(ROOT/'packaging/apple/apple_guided_host_test.dart.template').read_text()
        toggle=proof.index("final toggle=find.byKey(const Key('stillwater-guide-toggle'))")
        choice=proof.index("final practice=find.byKey(const ValueKey('stillwater-practice-energyBall'))",toggle)
        tap=proof.index("await tester.tap(practice)",choice)
        play=proof.index("final play=find.byKey(const Key('stillwater-guide-play'))",tap)
        self.assertLess(tap,play)
        self.assertIn("expect(tester.widget<FilledButton>(play).onPressed,isNotNull)",proof[play:])
        self.assertIn("expect(find.text('Pause visuals'),findsOneWidget)",proof[play:])
        self.assertIn("expect(tester.widget<Slider>(seek).value,greaterThan(0))",proof[play:])

    def test_fixed_checkpoints_survive_long_failed_driver_context(self):
        with tempfile.TemporaryDirectory() as temp:
            raw=Path(temp)/'raw.log'
            driver=ROOT/'packaging/apple/run-guided-host-drive.py'
            command="print('GUIDED_APPLE_CHECK view=model ready'); print('GUIDED_APPLE_PIXEL stillwater 64x64 colors=32 nonDark=64 sha256='+'a'*64); [print('Error: synthetic failure context') for _ in range(60)]; raise SystemExit(1)"
            result=subprocess.run([sys.executable,str(driver),'--log',str(raw),'--',sys.executable,'-c',command],capture_output=True,text=True)
            self.assertEqual(result.returncode,1)
            self.assertIn('GUIDED_APPLE_CHECK view=model ready',result.stdout)
            self.assertIn('GUIDED_APPLE_PIXEL stillwater 64x64',result.stdout)

    def test_ordinary_native_lifecycle_never_waits_for_disabled_frame(self):
        proof=(ROOT/'packaging/apple/apple_guided_host_test.dart.template').read_text()
        paused=proof.index('tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused)')
        resumed=proof.index('tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed)',paused)
        interval=proof[paused:resumed]
        self.assertNotIn('tester.pump',interval)
        self.assertIn('expect(tester.binding.framesEnabled,isFalse)',interval)
        self.assertIn('Future<void>.delayed',interval)
        self.assertIn('finally',interval)
        self.assertIn('expect(tester.binding.framesEnabled,isTrue)',proof[resumed:])
        self.assertIn('await tester.pump(const Duration(milliseconds:350))',proof[resumed:])
        for marker in ('action().timeout(Duration(seconds: seconds))',
                       "await clear('paths')", "disk('ordinary-create-root'",
                       "disk('ordinary-seed-preferences'", "disk('ordinary-saved-preferences'",
                       "disk('ordinary-final-preferences'", 'tester.runAsync(action)'):
            self.assertIn(marker,proof)
        self.assertIn("ordinaryModuleControls':true",proof)

    def test_real_driver_failure_retains_rejection_and_route_boundaries(self):
        with tempfile.TemporaryDirectory() as temp:
            raw=Path(temp)/'raw.log'
            driver=ROOT/'packaging/apple/run-guided-host-drive.py'
            command=("print('GUIDED_APPLE_CHECK command=sync rejected'); "
                     "print('GUIDED_APPLE_CHECK stage=clear-paths pass'); "
                     "print('GUIDED_APPLE_CHECK stage=ordinary-create-root start'); "
                     "print('GUIDED_APPLE_CHECK stage=ordinary-create-root timeout'); "
                     "[print('Error: unrelated diagnostic context') for _ in range(60)]; raise SystemExit(1)")
            result=subprocess.run([sys.executable,str(driver),'--log',str(raw),'--',sys.executable,'-c',command],capture_output=True,text=True)
            self.assertEqual(result.returncode,1)
            for marker in ('command=sync rejected','stage=clear-paths pass',
                           'stage=ordinary-create-root start','stage=ordinary-create-root timeout'):
                self.assertIn('GUIDED_APPLE_CHECK '+marker,result.stdout)

    def test_exact_asset_bytes_and_existing_unmarked_scope(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);self.archive(root)
            self.assertEqual(MODULE.verify(root,root,False),0)
            count=MODULE.prepare(root); self.assertEqual(count,13)
            self.assertEqual(MODULE.verify(root,root,True),count)
            self.assertEqual((root/'pubspec.yaml').read_text().count(MODULE.ASSET),count)
            self.assertIn('private let guidedAppleQualification = true',(root/MODULE.HOST).read_text())
            with self.assertRaises(ValueError): MODULE.verify(root,root,False)
            with self.assertRaises(ValueError): MODULE.prepare(root)
            (root/MODULE.ASSET/'stillwater/index.html').write_bytes(b'not the pinned runtime')
            with self.assertRaises(ValueError): MODULE.verify(root,root,True)

    def test_pixel_proof_mark_is_explicit_and_not_default(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp); self.archive(root); MODULE.prepare(root)
            self.assertIn(MODULE.PROOF_MARK,(root/MODULE.HOST).read_text())
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp); self.archive(root); MODULE.prepare(root,host_proof=True)
            self.assertIn('private let guidedAppleHostProof = true',(root/MODULE.HOST).read_text())
            self.assertIn('ocf-guided-host-proof-',(root/MODULE.HOST).read_text())
            with self.assertRaisesRegex(ValueError,'Proof-only source'): MODULE.verify(root,root,True)
            self.assertEqual(MODULE.verify(root,root,True,host_proof=True),13)
    def test_tampered_source_or_real_checkout_fails_before_modification(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);self.archive(root)
            (root/'.git').mkdir()
            with self.assertRaises(ValueError): MODULE.prepare(root)
            (root/'.git').rmdir()
            (root/'android/app/src/stillwater/assets/stillwater/index.html').write_bytes(b'tampered source')
            with self.assertRaises(ValueError): MODULE.prepare(root)
            self.assertFalse((root/MODULE.ASSET).exists())
            self.assertIn(MODULE.MARK,(root/MODULE.HOST).read_text())

    def test_serial_workflow_requires_explicit_exact_head_marker(self):
        workflow=(ROOT/'.github/workflows/apple-guided-native-host-proof.yml').read_text()
        self.assertIn('types: [edited]',workflow)
        self.assertNotIn('workflow_dispatch:',workflow)
        self.assertNotIn('push:',workflow)
        self.assertIn('github.event.pull_request.draft == true',workflow)
        self.assertIn('github.event.pull_request.head.repo.full_name == github.repository',workflow)
        self.assertIn('github.event.pull_request.number == 604',workflow)
        self.assertIn("github.event.pull_request.head.ref == 'supervisor/guided-apple-native-successor-20261231'",workflow)
        self.assertIn("needs.route.outputs.platform == 'ios' || needs.route.outputs.platform == 'macos'",workflow)
        self.assertIn('ref: ${{ needs.route.outputs.source }}',workflow)
        self.assertIn('python3 packaging/route-guided-apple-successor.py --expect-platform "$PLATFORM"',workflow)
        router=(ROOT/'packaging/route-guided-apple-successor.py').read_text()
        shared=(ROOT/'packaging/route-guided-native-proof.py').read_text()
        self.assertIn('^<!-- ocf-guided-native-proof: (ios|macos):([0-9a-f]{40}) -->$',router)
        self.assertIn("sha != pr['head']['sha']",shared)
        self.assertIn('current = R.read_live_bounded(token)',router)
        self.assertIn('if not R.live_matches(current, selected):',router)
        self.assertIn('permissions:\n  contents: read\n  pull-requests: read',workflow)
        self.assertIn('persist-credentials: false',workflow)
        self.assertNotIn('secrets.',workflow)
        self.assertIn('retention-days: 7',workflow)
        script=(ROOT/'packaging/apple/apple-guided-native-host-proof.sh').read_text()
        self.assertIn('for phase in "$PROOF_PHASE"',script)
        self.assertIn('max-parallel: 2',workflow)
        self.assertIn('fail-fast: false',workflow)
        self.assertIn('needs: [route, host-proof]',workflow)
        self.assertIn("format('ocf-guided-native-host-serial-{0}', github.repository)",workflow)
        self.assertIn('git -C "$1" archive "$2" | tar -xf - -C "$3"',script)
        self.assertIn('-- "$root" "$EXPECTED_HEAD" "$work"',script)
        self.assertIn('simctl create OCF-Guided-Host-Disposable',script)
        self.assertIn('simctl delete "$udid"',script)
        self.assertIn('verify-guided-native-host-phase.py phase',script)
        self.assertIn('verify-guided-native-host-phase.py aggregate',workflow)

    def test_mac_bash_nounset_and_missing_receipt_fail_closed(self):
        script=(ROOT/'packaging/apple/apple-guided-native-host-proof.sh').read_text()
        self.assertNotIn('"${defines[@]}"',script)
        self.assertIn('common=(--debug --no-pub --target="$target" --build-name=0.1.0 --build-number=9011)',script)
        self.assertIn('common+=(--dart-define=OCF_MAIN_GUIDED_VISUALS=true --dart-define=OCF_APPLE_GUIDED_HOST_PROOF=true)',script)
        self.assertIn('rc=$?; trap - EXIT; cleanup; exit "$rc"',script)
        self.assertIn('[[ -s $receipt ]]',script)
        workflow=(ROOT/'.github/workflows/apple-guided-native-host-proof.yml').read_text()
        self.assertIn('test -s "$RUNNER_TEMP/ocf-guided-apple-host-receipt.json"',workflow)

    def test_cold_sdk_and_locked_app_resolution_then_boot_preflight_before_build(self):
        script=(ROOT/'packaging/apple/apple-guided-native-host-proof.sh').read_text()
        ordered=('phase_command sdk-bootstrap flutter --version','phase_command sdk-precache flutter precache --ios',
                 'phase_command dependencies flutter pub get --enforce-lockfile','[[ $(shasum -a 256 pubspec.lock) == "$lock" ]]',
                 'phase_command analyze flutter analyze --no-pub',
                 'phase_output create "$tmp/udid.txt"','phase_command boot-ready xcrun simctl bootstatus',
                 'phase_command build flutter build ios --simulator',
                 '--verify-flutter-assets "$app/Frameworks/App.framework/flutter_assets"',
                 'phase_command install xcrun simctl install')
        positions=[script.index(marker) for marker in ordered]
        self.assertEqual(positions,sorted(positions))
        self.assertIn('phase_command sdk-precache flutter precache --macos',script)
        self.assertIn('xcrun simctl list --json',script)
        self.assertNotIn('xcrun simctl list devicetypes',script)
        self.assertIn('$(uname -m) == arm64',script)
        self.assertIn('cmp -s "$app/Runner" "$installed/Runner"',script)
        self.assertIn('--timeout=900',script)
        self.assertNotIn('pub upgrade',script)
        workflow=(ROOT/'.github/workflows/apple-guided-native-host-proof.yml').read_text()
        self.assertIn('timeout-minutes: 80',workflow);self.assertIn('max-parallel: 2',workflow)

    def test_ready_witness_is_proof_only_and_does_not_admit_failed_renderer(self):
        host=(ROOT/MODULE.HOST).read_text()
        handle=host.split('private func handle(_ call: FlutterMethodCall',1)[1].split('private func pixelWitness',1)[0]
        witness=handle.index('if guidedAppleHostProof && call.method == "qualificationReadyWitness" && call.arguments == nil')
        guard=handle.index('guard !closed, !failed else')
        self.assertLess(witness,guard)
        self.assertIn('result(witness); return',handle[witness:guard])
        self.assertIn('case "ready":\n            guard ready else { result(false); return }',handle)
        self.assertIn('guard guidedAppleHostProof, ready, !suspended, !hidden, call.arguments == nil',handle)
        for unchanged in ('cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10',
                          'let allowed = !loaded && !closed && !failed && action.targetFrame?.isMainFrame == true && action.request.url == kind.url',
                          'let allowed = !loaded && response.isForMainFrame && response.response.url == kind.url',
                          'let allowed = webView.url == kind.url && !closed && !failed && !loaded',
                          'guard GuidedVisualContract.bool(value) == true else { self.unavailable("initialization-rejected"); return }',
                          'callback(error == nil ? value : nil)', 'web?.stopLoading(); channel.invokeMethod("unavailable", arguments: nil)'):
            self.assertIn(unchanged,host)
        self.assertNotIn('localizedDescription',host.split('private func proofError',1)[1].split('private var loadingDeadline',1)[0])
        proof=(ROOT/'packaging/apple/apple_guided_host_test.dart.template').read_text()
        self.assertIn('for (var i = 0; readyWindow.allowsAttempt(i) && !ready; i++)',proof)
        self.assertIn("ready = await readyWindow.invoke(() => ch.invokeMethod<bool>('ready')) == true",proof)
        self.assertIn("expect(ready, isTrue, reason: 'GUIDED_APPLE_CHECK actual native view must be ready, not a fallback: $name')",proof)
        self.assertIn("invokeMapMethod<Object?, Object?>('qualificationReadyWitness').timeout(const Duration(seconds: 2))",proof)
        self.assertIn("fail('GUIDED_APPLE_CHECK view=$name ready-failure=$failure witness=$fields')",proof)
        for name in ('model','energy-bar','box','box-reopened','trip','paths'):
            self.assertIn("show('"+name+"',",proof)

    def test_apple_initial_navigation_waits_for_real_presentation_and_offline_rules(self):
        contract=(ROOT/'native/apple/GuidedVisualContract.swift').read_text()
        self.assertIn('guard phase == .presentation, !expired(at: now), rulesReady, attached, positiveBounds else { return false }',contract)
        self.assertIn('phase = .response; deadline = min(now + Self.responseSeconds, hardDeadline)',contract)
        host=(ROOT/MODULE.HOST).read_text()
        begin=host.split('func begin(_ web:',1)[1].split('func presentationChanged()',1)[0]
        start=host.split('func presentationChanged()',1)[1].split('deinit { cleanup() }',1)[0]
        self.assertNotIn('web.load(',begin)
        self.assertLess(begin.index('web.configuration.userContentController.add(list)'),begin.index('self.rulesReady = true'))
        self.assertIn('self.presentationChanged()',begin)
        for callback in ('didMoveToWindow()', 'layoutSubviews()', 'viewDidMoveToWindow()', 'layout()'):
            self.assertIn(callback,host)
        self.assertIn('web.window != nil, web.hasPositiveBounds',start)
        self.assertIn('DispatchQueue.main.async { [weak self, weak web] in',start)
        self.assertIn('let attached = web.window != nil, positiveBounds = web.hasPositiveBounds',start)
        self.assertLess(start.index('window.startNavigation('),start.index('web.load('))
        self.assertEqual(host.count('web.load('),1)
        self.assertIn('if navigation == nil { self.unavailable("navigation-not-issued") }',start)
        proof=(ROOT/'packaging/apple/apple_guided_host_test.dart.template').read_text()
        for field in ('attachedAtNavigation','boundsAtNavigation','navigationReturned','scheme'):
            self.assertIn(f"launch['{field}']",proof)
        probe=(ROOT/'packaging/apple/tests/GuidedVisualContractProbe.swift').read_text()
        for marker in ('!detached.startNavigation(at: 101','!detached.startNavigation(at: 102','!detached.startNavigation(at: 103',
                       '!detached.startNavigation(at: 111','!absent.startNavigation(at: 112','!disposed.startNavigation(at: 101',
                       'detached.deadline == 144','!detached.acceptInitialization(at: 144)'):
            self.assertIn(marker,probe)

    def test_apple_load_progress_windows_are_bounded_once_and_keep_renderer_gates(self):
        contract=(ROOT/'native/apple/GuidedVisualContract.swift').read_text()
        policy=contract.split('struct GuidedVisualLoadWindow {',1)[1].split('enum GuidedVisualContract',1)[0]
        for marker in ('responseSeconds: TimeInterval = 12','finishSeconds: TimeInterval = 24','initializationSeconds: TimeInterval = 8',
                       'hardSeconds = responseSeconds + finishSeconds + initializationSeconds',
                       'now >= deadline || now >= hardDeadline','guard phase == .response, !expired(at: now)',
                       'phase = .finish; deadline = min(now + Self.finishSeconds, hardDeadline)',
                       'guard (phase == .response || phase == .finish), !expired(at: now)',
                       'phase = .initialization; deadline = min(now + Self.initializationSeconds, hardDeadline)',
                       'guard phase == .initialization, !expired(at: now)','phase = .complete','phase = .stopped'):
            self.assertIn(marker,policy)
        host=(ROOT/MODULE.HOST).read_text()
        self.assertIn('ProcessInfo.processInfo.systemUptime',host)
        self.assertIn('self.deadlineGeneration == generation',host)
        self.assertIn('if current.expired(at: self.monotonicNow) { self.unavailable(current.failureReason) }',host)
        self.assertIn('if allowed && !closed && !failed, var window = loadingWindow',host)
        self.assertIn('if window.acceptResponse(at: now)',host)
        self.assertIn('guard window.beginInitialization(at: monotonicNow)',host)
        self.assertIn('guard window.acceptInitialization(at: self.monotonicNow)',host)
        self.assertIn('stopLoadDeadline(); poll?.invalidate()',host)
        # Original non-Apple attempt counts and actual native ready acceptance
        # remain at their respective entry points, not a proof-only timer.
        for page in ('guided_native_practice','energy_bar_labs','light_box_labs','stillwater_labs'):
            self.assertIn('GuidedNativeReadyWindow(70)',(ROOT/f'lib/{page}.dart').read_text())
        self.assertIn('GuidedNativeReadyWindow(60)',(ROOT/'lib/paths_surface.dart').read_text())
        viewport=(ROOT/'lib/guided_native_viewport.dart').read_text()
        self.assertIn('appleBudget=Duration(seconds:46)',viewport)
        self.assertIn(': attempt<_legacyAttempts',viewport)
        self.assertIn('if (!_isApple) return read()',viewport)
        self.assertIn('return read().then<T?>((value)=>value).timeout(remaining,onTimeout:()=>null)',viewport)
        probe=(ROOT/'packaging/apple/tests/GuidedVisualContractProbe.swift').read_text()
        for marker in ('!noResponse.acceptResponse(at: 112)','!progress.acceptResponse(at: 112)',
                       '!progress.beginInitialization(at: 135)','!ready.beginInitialization(at: 135)',
                       '!stalled.acceptInitialization(at: 142)','direct.stop()'):
            self.assertIn(marker,probe)
        proof=(ROOT/'packaging/apple/apple_guided_host_test.dart.template').read_text()
        for marker in ("expect(m['colors'],greaterThanOrEqualTo(12))","expect(m['nonDark'],greaterThanOrEqualTo(32))",
                       'qualificationPixelWitness','privateDesignRestored','ordinaryModuleControls','flutterLifecycle'):
            self.assertIn(marker,proof)

    def test_webkit_offline_filter_avoids_unsupported_disjunction(self):
        source=(ROOT/MODULE.HOST).read_text()
        raw=re.search(r'let encoded = #"(\[.*?\])"#',source).group(1)
        rules=json.loads(raw)
        self.assertEqual({r['trigger']['url-filter'] for r in rules}, {'^http:', '^https:', '^ftp:', '^file:', '^ws:', '^wss:'})
        self.assertTrue(all(r['action']=={'type':'block'} for r in rules))
        old=r'^(https?|ftp|file|ws|wss):'
        for url in ['http://example.invalid','HTTPS://example.invalid','ftp://example.invalid','file:///private','ws://example.invalid','wss://example.invalid','ocf-guided://document','data:image/png;base64,AA==']:
            self.assertEqual(bool(re.match(old,url,re.I)),any(re.match(r['trigger']['url-filter'],url,re.I) for r in rules))
        self.assertIn('OCF-Guided-Offline-v2',source)
        self.assertIn('self.rule = error == nil ? list : nil',source)
        self.assertIn('GUIDED_APPLE_CHECK native capability and offline rule-list availability',(ROOT/'packaging/apple/apple_guided_host_test.dart.template').read_text())

    def test_platform_sources_and_typed_bridge_wired(self):
        for target in ('ios','macos'):
            project=(ROOT/f'{target}/Runner.xcodeproj/project.pbxproj').read_text()
            for native in ('GuidedVisualHost','GuidedVisualContract','GuidedVisualDocuments'):
                self.assertEqual(project.count(f'{native}.swift in Sources'),2)
                self.assertIn(f'../native/apple/{native}.swift',project)
        source=(ROOT/MODULE.HOST).read_text()
        self.assertIn('private let guidedAppleQualification = false',source)
        self.assertIn('WKURLSchemeHandler',source)
        self.assertIn('websiteDataStore = .nonPersistent()',source)
        self.assertIn('allowsContentJavaScript = true',source)
        self.assertIn('compileContentRuleList',source)
        self.assertIn('webViewWebContentProcessDidTerminate',source)
        self.assertIn('guard guidedAppleHostProof, ready',source)
        self.assertIn('takeSnapshot(with:',source)
        self.assertNotIn('loadFileURL(',source)
        self.assertNotIn('addScriptMessageHandler(',source)
        viewport=(ROOT/'lib/guided_native_viewport.dart').read_text()
        for name in ('UiKitView','AppKitView','PlatformViewLink'):
            self.assertIn(name,viewport)
        for page in ('guided_native_practice','energy_bar_labs','light_box_labs','paths_surface','stillwater_labs'):
            self.assertIn('GuidedNativeViewport(', (ROOT/f'lib/{page}.dart').read_text())

if __name__=='__main__':unittest.main()
