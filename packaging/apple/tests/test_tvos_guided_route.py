# SPDX-License-Identifier: Apache-2.0
"""Source-only opt-in native qualification routing and staging guards."""
import re
import hashlib
import json
from pathlib import Path
import unittest
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[3]
class GuidedRoute(unittest.TestCase):
    def test_native_box_focus_uses_fresh_hierarchy_not_stale_positional_element(self):
        source=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text()
        snapshot=source.split('private func focusedControlSnapshot()',1)[1].split('private func focusDirectionPlan(',1)[0]
        plan=source.split('private func focusDirectionPlan(',1)[1].split('private func assertBoxFocusDirectionRegression()',1)[0]
        deterministic=source.split('private func assertBoxFocusDirectionRegression()',1)[1].split('private func focusViaRemote(',1)[0]
        helper=source.split('private func focusViaRemote(',1)[1].split('private func waitLabel(',1)[0]
        self.assertIn('(node.elementType == .button || node.elementType == .textField) && node.hasFocus',snapshot)
        self.assertIn('matches.append((node.identifier, node.frame))',snapshot)
        self.assertIn('for child in node.children { collect(child) }',snapshot)
        self.assertIn('collect(try app.snapshot())',snapshot)
        self.assertIn('guard matches.count <= 1',snapshot)
        self.assertNotIn('allElementsBoundByIndex',helper)
        self.assertNotIn('current.hasFocus',helper)
        self.assertIn('for _ in 0..<12',helper)
        self.assertIn('let firstVisit = visited.insert(current.identifier).inserted',helper)
        self.assertIn('if preferVertical && firstVisit && abs(dy) > 20',plan)
        self.assertIn('else if abs(dx) > 110 || (preferVertical && !firstVisit && abs(dx) > 20)',plan)
        self.assertIn('target.waitForExistence(timeout: 8)',helper)
        self.assertIn('guard appeared else { return }',helper)
        self.assertIn('guard target.exists else { XCTFail',helper)
        self.assertIn('if target.hasFocus { return }',helper)
        self.assertIn('remote.press(plan.primary)',helper)
        self.assertIn('try focusedControlSnapshot()?.identifier == current.identifier',helper)
        self.assertIn('remote.press(fallback)',helper)
        self.assertIn('guard let current = try focusedControlSnapshot(), !current.identifier.isEmpty',helper)
        self.assertIn('XCTAssertEqual(item.primary, .up)',deterministic)
        self.assertIn('XCTAssertEqual(tray.primary, .down)',deterministic)
        self.assertIn('XCTAssertEqual(revisit.primary, .left)',deterministic)
        self.assertIn('waitFocus(target)',helper)
        self.assertIn('XCTFail("Unable to capture actual native focus:',helper)
        test=source.split('func testHeldGuidedOriginalSceneRemoteSmoke()',1)[1]
        self.assertIn('assertBoxFocusDirectionRegression()\n        app.launchArguments.append("-ocf-tv-guided-clock-witness")\n        app.launch()',test)
        self.assertIn('XCTAssertFalse(duplicate.isEnabled)',test)
        self.assertIn('focusViaRemote(add,preferVertical:true);waitFocus(add)',test)
        self.assertIn('XCTAssertFalse(duplicate.hasFocus',test)
        self.assertIn('screenshot("guided-native-box-new-focus");remote.press(.select)',test)
        self.assertIn('remote.press(.menu);waitFocus(app.buttons["boxEditor-commit"])',test)
        self.assertIn('focusViaRemote(done,preferVertical:true);waitFocus(done)',test)
        self.assertIn('screenshot("guided-native-box-done-focus");remote.press(.select)',test)
        self.assertIn('guided-box-synthetic-personal-object-return',test)
        self.assertIn('guided-native-mode-return-after-done',test)
        self.assertIn('guided-native-mode-return-after-menu',test)

    def test_paths_metal_present_uses_current_clock_and_explicit_draw(self):
        ui=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
        present=ui.split('@MainActor static func present(_ view:MTKView)',1)[1].split('private final class TVGuidedAuroraRenderer',1)[0]
        self.assertIn('view.window != nil',present)
        self.assertIn('view.draw()',present)
        self.assertEqual(ui.count('TVPathsQuality.present(view)'),4)
        for family in ('Aurora','Falls','Sea','Woods'):
            surface=ui.split(f'private struct TVGuided{family}Surface:UIViewRepresentable',1)[1].split('\n}',1)[0]
            self.assertIn('v.isPaused=true',surface)
            self.assertIn('TVPathsQuality.present(view)',surface)
        remote=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text()
        self.assertIn('XCTAssertNotEqual(startTime.0,activeTime.0',remote)
        self.assertIn('XCTAssertGreaterThan(afterWind,beforeWind',remote)
        self.assertIn('XCTAssertGreaterThan(afterDistance,beforeDistance',remote)
        self.assertIn('XCTAssertEqual(time.label,held',remote)
        self.assertIn('.task(id:motionConfig) { [config=motionConfig] in',ui)
        self.assertIn('syncWind(before,config:config)',ui)
        self.assertIn('XCTAssertNotEqual(before,after',remote)
        self.assertIn('[0,2,4,6,7,8,9,10,11,12,13].contains(i)',remote)

    def test_paths_surface_identity_follows_actual_renderer_not_clock_or_family(self):
        ui=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
        manual=ui.split('struct TVGuidedManualView:View',1)[1].split('private enum TVPathsQuality',1)[0]
        host=ui.split('struct TVPathsSceneHost:View',1)[1].split('private struct TVGuidedPathsStudio:View',1)[0]
        for family in ('Aurora','Falls','Sea','Woods'):
            renderer=family.lower()
            self.assertEqual(manual.count(f'.id(ObjectIdentifier({renderer})).accessibilityIdentifier("manualPaths{family}Surface")'),1)
            case=next(line for line in host.splitlines() if f'case .{renderer}(let r):TVGuided{family}Surface(' in line)
            self.assertTrue(case.endswith('.id(ObjectIdentifier(r))'),case)
            surface=ui.split(f'private struct TVGuided{family}Surface:UIViewRepresentable',1)[1].split('\n}',1)[0]
            self.assertIn('v.delegate=renderer',surface)
        # The real remote regression checks all same-family switches plus the
        # original independent clock, walking, pause and moving-scene checks.
        remote=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text()
        self.assertIn('[8,9,11,13].contains(i)',remote)
        self.assertIn('XCTAssertNotEqual(previous,before',remote)
        self.assertIn('previousPausedPathScene=pausedCrop',remote)

    def test_official_bed_catalog_equals_ordinary_pins_and_uses_real_picker(self):
        transfer=(ROOT/'tvos/product/TVRecordingTransfer.swift').read_text()
        native=(ROOT/'tvos/product/TVGuidedNativeData.swift').read_text()
        ui=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
        beds=json.loads((ROOT/'assets/focus/official-beds.json').read_text())['beds']
        presets=json.loads((ROOT/'assets/focus/farfield-presets.json').read_text())
        expected=[(r['sha256'],str(r['bytes']),str(r['seconds']),r['tag'],f"ocf-focus-{r['level']}-farfield.flac") for r in beds]
        expected += [(r['sha256'],str(r['bytes']),str(r['seconds']),presets['tag'],r['asset']) for r in presets['presets']]
        actual=re.findall(r'\.init\(sha: "([a-f0-9]{64})", bytes: ([0-9]+), seconds: ([0-9]+), tag: "([a-z0-9.-]+)", filename: "([a-z0-9.-]+)"\)',transfer)
        self.assertEqual(len(set(actual)),17); self.assertEqual(actual,expected)
        self.assertIn('TVOfficialBedCatalog.resolve($0)',native)
        self.assertIn('TVOfficialBedCache.defaultRoot?.appendingPathComponent(row.key)',native)
        self.assertIn('try await cache.fetch(item)',ui)
        self.assertIn('try await cache.remove(item)',ui)
        self.assertIn('bedDownload?.cancel()',ui)
        self.assertIn('allAvailable',ui)
        self.assertIn('TVVisualAudioLibrary.verify(local',ui)
        self.assertIn('player.startGuidedMix(verified',ui)
        self.assertIn('downloadPinnedAsset(url: offer.url',transfer)
        self.assertIn('guard try matches(part,item)',transfer)
        self.assertIn('try fm.moveItem(at: part, to: target)',transfer)

    def test_manual_guided_audio_control_has_contiguous_remote_route(self):
        ui=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
        manual=ui.split('struct TVGuidedManualView:View',1)[1].split('private enum TVPathsQuality',1)[0]
        self.assertEqual(manual.count('"manualVisualAudio"'),1)
        self.assertEqual(manual.count('"manualDetailedClose"'),1)
        # Audio and Return share the leading row directly above the mode
        # controls, below the non-focusable renderer rather than across it.
        surface=manual.index('"manualDetailedSurface"')
        audio=manual.index('"manualVisualAudio"')
        close=manual.index('"manualDetailedClose"')
        section=manual.index('}.focusSection()',close)
        mode=manual.index('"manualDetailedMode"')
        self.assertLess(surface,audio); self.assertLess(audio,close)
        self.assertLess(close,section); self.assertLess(section,mode)
        test=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text().split('func testHeldGuidedOriginalSceneRemoteSmoke()',1)[1]
        self.assertIn('continueAfterFailure = false',test)
        self.assertIn('remote.press(.up);waitFocus(audioSettings)',test)
        self.assertIn('guided-native-audio-control-focus',test)
        self.assertIn('Audio settings must actually open',test)
        self.assertLess(test.index('waitFocus(audioSettings)'),test.index('guidedAudio-source-0'))
        self.assertIn('XCTAssertFalse(audioPlay.isEnabled',test)
        self.assertIn('XCTAssertNotEqual(before,after',test)

    def test_audio_panel_done_stays_above_first_source_row(self):
        ui=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
        panel=ui.split('private struct TVGuidedAudioPanel:View',1)[1]
        header=next(line for line in panel.splitlines() if 'control(label("done"),"close",action:close)' in line)
        # The actual failing accessibility tree placed Done at x1626 while
        # source and gain buttons occupied x376–1011: require a leading,
        # sectioned header rather than an isolated trailing action.
        self.assertLess(header.index('control(label("done")'),header.index('Spacer()'))
        self.assertIn('}.focusSection()',header)
        self.assertIn('.disabled(bedDownload != nil || busy)',header)
        self.assertIn('else if canSelect && (!selection(0).isEmpty || prefs.key(0) != nil){focus="source-0"}',panel)
        self.assertIn('if invalid{focus="reset"}',panel)
        self.assertIn('else{focus="close"}',panel)
        test=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text().split('func testHeldGuidedOriginalSceneRemoteSmoke()',1)[1]
        self.assertIn('waitFocus(bed)\n        remote.press(.up);waitFocus(done)',test)
        self.assertIn('remote.press(.down);waitFocus(bed)',test)
        self.assertIn('remote.press(.up);waitFocus(done);remote.press(.select)\n        waitFocus(mode)',test)

    def test_audio_panel_reentry_has_scoped_default_focus_and_real_remote_regression(self):
        ui=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
        manual=ui.split('struct TVGuidedManualView:View',1)[1].split('private enum TVPathsQuality',1)[0]
        paths=ui.split('private struct TVGuidedPathsStudio:View',1)[1].split('private struct TVGuidedAudioPanel:View',1)[0]
        # Native evidence after Done showed Mode present but Choose audio
        # focused. Declare a preference on the returned route, not the panel,
        # and include reentry from actual user navigation.
        for route,target in ((manual,'1'),(paths,'"mode"')):
            self.assertIn('if audioPresented {',route)
            self.assertIn('close:{audioPresented=false}',route)
            self.assertEqual(route.count('.defaultFocus($focus,'),1)
            self.assertIn(f'.defaultFocus($focus, {target}, priority: .userInitiated)',route)
            self.assertLess(route.index('if audioPresented {'),route.index('.defaultFocus($focus,'))
        test=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text().split('func testHeldGuidedOriginalSceneRemoteSmoke()',1)[1]
        self.assertIn('guided-native-mode-return-after-done',test)
        self.assertIn('remote.press(.down);waitFocus(mode)',test)
        self.assertIn('remote.press(.menu);waitFocus(mode)',test)
        self.assertIn('guided-native-mode-return-after-menu',test)
        self.assertLess(test.index('guided-native-mode-return-after-done'),test.index('guided-native-mode-return-after-menu'))
        self.assertLess(test.index('guided-native-mode-return-after-menu'),test.index('let transport='))

    def test_no_unspaced_enum_comparison_operators_in_native_tv(self):
        # Real device Swift compilation failed on `==.` despite grammar-only
        # preflight. Reject this exact lexical ambiguity across product/tests.
        files=list((ROOT/'tvos/product').glob('*.swift'))+list((ROOT/'tvos/product/Tests').rglob('*.swift'))
        for source in files:
            self.assertNotRegex(source.read_text(),r'(?:==|!=)\.(?=[A-Za-z_])',str(source))

    def test_exact_current_head_draft_route(self):
        s=(ROOT/'.github/workflows/apple-tvos-guided-native-rehearsal.yml').read_text()
        self.assertIn("github.event.pull_request.head.ref == 'supervisor/tvos-recording-cache-proof'",s)
        self.assertIn("github.event.pull_request.head.repo.full_name == github.repository",s)
        self.assertIn("github.base_ref == 'main'",s)
        self.assertIn('github.event.pull_request.draft == true',s)
        self.assertIn("format('<!-- ocf-tvos-guided-proof: queue {0} -->', github.event.pull_request.head.sha)",s)
        self.assertIn("!contains(github.event.pull_request.body, '<!-- ocf-tvos-recording-proof: queue -->')",s)
        self.assertIn('contents: read',s);self.assertNotIn('workflow_dispatch:',s);self.assertNotIn('  push:',s)
        self.assertIn('needs: source-projection',s);self.assertIn('macos-26',s);self.assertIn('Xcode 26.5',s);self.assertIn('17F42',s)
        self.assertIn('16.14.2',s);self.assertIn('ae9b586f34a8443573f82ef57c3bf914a908cbf7',s)
        self.assertIn('retention-days: 1',s);self.assertIn('retention-days: 7',s)
    def test_actual_staging_order_and_frameworks(self):
        s=(ROOT/'packaging/apple/tvos-guided-native-rehearsal.sh').read_text()
        self.assertLess(s.index('tvos-recording-cache-rehearsal.sh'),s.index('guided-model-test'))
        self.assertIn('appletvos appletvsimulator',s)
        for f in ('SceneKit','Metal','MetalKit','JavaScriptCore','ImageIO','UIKit','SwiftUI'):self.assertIn(f,s)
        for f in ('Paths-Aurora.metal','Paths-Falls.metal','Paths-Sea.metal','Paths-Woods.metal'):self.assertIn(f,s)
        self.assertIn('OCF_TV_RECORDING_DEV OCF_TV_GUIDED_DEV OCF_TV_GUIDED_TEST',s)
        self.assertIn('OCF_GUIDED_VISUAL_AUDIO=1',s)
        self.assertLess(s.index('build-for-testing >'),s.rindex('stage_guided_development_payload.py'))
        self.assertLess(s.rindex('stage_guided_development_payload.py'),s.rindex('xcodebuild test-without-building'))
        self.assertIn('UITargetAppPath',s);self.assertEqual(s.count('ENABLE_DEBUG_DYLIB=NO'),2)
        self.assertEqual(s.count('verify-tvos-guided-executable.sh'),2)
        self.assertIn('CODE_SIGNING_ALLOWED=NO',s);self.assertNotIn('codesign ',s)
    def test_actual_executable_receipt_rejects_stub_and_missing_symbols(self):
        # Mock only the platform-native nm output; the shell admission and
        # required-symbol checks run exactly as on the Apple host.
        script=ROOT/'packaging/apple/verify-tvos-guided-executable.sh'
        with tempfile.TemporaryDirectory() as temp:
            import os
            root=Path(temp); app=root/'OCFTVProduct.app'; app.mkdir()
            binary=app/'OCFTVProduct'; receipt=root/'receipt.txt'; nm=root/'nm'
            env=dict(os.environ,PATH=f"{root}:{os.environ['PATH']}")
            def run():
                return subprocess.run(['bash',str(script),str(app),str(receipt)],env=env,capture_output=True,text=True)
            self.assertNotEqual(run().returncode,0)
            self.assertIn('Missing/empty',receipt.read_text())
            binary.write_bytes(b'fixture')
            nm.write_text('#!/bin/sh\nprintf "%s\\n" "00000000 T _ocf_play_recording" "00000001 T _ocf_track_seek" "00000002 T _ocf_play_guided_visual_mix_v1" "00000003 T _ocf_guided_visual_mix_gain_v1"\n')
            nm.chmod(0o755)
            self.assertEqual(run().returncode,0)
            self.assertEqual(len(receipt.read_text().splitlines()),4)
            for stub in ('OCFTVProduct.debug.dylib','__preview.dylib'):
                path=app/stub;path.write_bytes(b'split')
                self.assertNotEqual(run().returncode,0)
                self.assertIn('Unexpected split',receipt.read_text())
                path.unlink()
            nm.write_text('#!/bin/sh\necho 00000000 T _ocf_play_recording\n')
            self.assertNotEqual(run().returncode,0)
            self.assertIn('Missing actual executable export: ocf_track_seek',receipt.read_text())

    def test_actual_swift_parse_guard_and_reduced_motion_binding(self):
        script=(ROOT/'packaging/apple/tvos-guided-native-rehearsal.sh').read_text()
        parser=script.split('# Real pinned Xcode Swift parser preflight',1)[1].split('# Preserve the original native product',1)[0]
        self.assertIn('appletvos appletvsimulator',parser)
        self.assertIn('target=arm64-apple-tvos17.0',parser)
        self.assertIn('target+=-simulator',parser)
        self.assertIn('swiftc -frontend -parse -swift-version 5 -sdk "$sdkroot" -target "$target"',parser)
        self.assertIn('-D DEBUG -D OCF_TV_RECORDING_DEV -D OCF_TV_GUIDED_DEV -D OCF_TV_GUIDED_TEST',parser)
        self.assertIn('/tvos/product/*.swift',parser)
        for name in ('TVRemoteTests.swift','Guided/main.swift','RecordingCache/main.swift'):
            self.assertIn(name,parser)
        self.assertIn('tail -100 "$log"; exit 1',parser)
        self.assertLess(script.index('swiftc -frontend -parse'),script.index('tvos-recording-cache-rehearsal.sh'))
        overlay=(ROOT/'tvos/product/TVGuidedOverlay.swift').read_text()
        self.assertNotRegex(overlay,r'(?<![=!<>])=!(?!=)')
        self.assertIn('let recipe = map.view(slot)\n                        let motion = !(reduceMotion || map.reduced)\n                        let light = recipe.resolvedLight(slot,guide:payload.paths.guide).0',overlay)
        self.assertIn('seconds:motion ? player.elapsed*recipe.flow:0,distance:motion ? player.elapsed*recipe.speed:0',overlay)
        self.assertIn('sway:motion && map.sway && recipe.speed>0',overlay)
        self.assertIn('.animation(motion ? .easeInOut(duration:0.85):nil',overlay)

    def test_aurora_metal_entry_avoids_reserved_quad_and_matches_lookup(self):
        # Same source extraction used by the real Metal compile preflight.
        # Xcode 26.5's metal_types reserves `quad` as a typedef. Keep the
        # original source byte-for-byte except the exact vertex entry name.
        s=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
        part=s[s.index('private final class TVGuidedAuroraRenderer'):]
        a=part.index('static let source="""')+len('static let source="""')
        b=part.index('"""',a)
        shader=part[a:b]
        self.assertEqual(re.findall(r'\b(vertex|fragment)\s+\w+\s+(\w+)\s*\(',shader),
                         [('vertex','ocfAuroraFullscreenVertex'),('fragment','sky')])
        self.assertEqual(re.findall(r'makeFunction\(name:"([^"]+)"\)',part[:a]),
                         ['ocfAuroraFullscreenVertex','sky'])
        self.assertNotRegex(shader,r'\bquad\b')
        self.assertEqual(shader.count('ocfAuroraFullscreenVertex'),1)
        original=shader.replace('ocfAuroraFullscreenVertex','quad')
        self.assertEqual(hashlib.sha256(original.encode()).hexdigest(),
                         '4d1bc67265f2ed59d7f73f4e575dd8672ef150664f3bd1904518f2a96037d58e')

    def test_guided_payload_box_shape_and_static_digest_dispatch(self):
        source=(ROOT/'tvos/product/TVGuidedNativeData.swift').read_text()
        box=source.split('    struct Box: Decodable {',1)[1].split('    struct SystemArtwork:Decodable {',1)[0]
        self.assertIn('let box: BoxAsset; let tokens: BoxAsset;',box)
        self.assertNotIn('struct PersonalBox:',box)
        self.assertNotIn('PersonalBoxAsset',source)
        self.assertEqual(source.count('struct PersonalBox:Decodable {'),1)
        self.assertIn('let personalBox:PersonalBox',source)
        instance=source.split('    func buffer(_ name: String, root: URL) -> Data? {',1)[1].split('    func reviewed(_ offer:',1)[0]
        self.assertNotRegex(instance,r'(?<!Self\.)\bdigest\(')
        self.assertEqual(instance.count('Self.digest('),17)

    def test_default_remote_target_and_explicit_smoke(self):
        t=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text();self.assertIn('#if OCF_TV_GUIDED_TEST',t);self.assertIn('testHeldGuidedOriginalSceneRemoteSmoke',t)
        p=(ROOT/'tvos/product/OCFTVProduct.xcodeproj/project.pbxproj').read_text()
        for f in ('TVGuidedNativeData.swift','TVGuidedRenderer.swift','TVGuidedOverlay.swift','TVGuidedManual.swift'):self.assertIn(f,p)
        self.assertIn('OCF_GUIDED_VISUAL_AUDIO',p)
        self.assertNotIn('OCF_TV_GUIDED_DEV $(inherited)',p)
