# SPDX-License-Identifier: Apache-2.0
"""Source-only opt-in native qualification routing and staging guards."""
import re
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[3]
class GuidedRoute(unittest.TestCase):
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
        self.assertIn('UITargetAppPath',s);self.assertIn('ocf_play_guided_visual_mix_v1',s);self.assertIn('ocf_guided_visual_mix_gain_v1',s)
        self.assertIn('CODE_SIGNING_ALLOWED=NO',s);self.assertNotIn('codesign ',s)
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
