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
    def test_default_remote_target_and_explicit_smoke(self):
        t=(ROOT/'tvos/product/Tests/TVRemoteTests.swift').read_text();self.assertIn('#if OCF_TV_GUIDED_TEST',t);self.assertIn('testHeldGuidedOriginalSceneRemoteSmoke',t)
        p=(ROOT/'tvos/product/OCFTVProduct.xcodeproj/project.pbxproj').read_text()
        for f in ('TVGuidedNativeData.swift','TVGuidedRenderer.swift','TVGuidedOverlay.swift','TVGuidedManual.swift'):self.assertIn(f,p)
        self.assertIn('OCF_GUIDED_VISUAL_AUDIO',p)
        self.assertNotIn('OCF_TV_GUIDED_DEV $(inherited)',p)
