# SPDX-License-Identifier: Apache-2.0
"""Portable static and arithmetic checks; never a native test."""
from pathlib import Path
import re
import unittest

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
WORKFLOW=ROOT/'.github/workflows/ios-projectm-intel-diagnostic.yml'

class ContinuousBudget(unittest.TestCase):
    def test_measured_budget_is_bounded_and_ordered(self):
        # Fixed exact artifact 18156438630, measured completed counts.
        catalog_us=327246665+541737939+467025+58959
        aggregate_seconds=1082.496
        estimated_seconds=catalog_us/1e6/142*552+aggregate_seconds-catalog_us/1e6
        self.assertGreater(estimated_seconds,3500)
        self.assertLess(estimated_seconds,3650)
        self.assertGreater(85*60,estimated_seconds+180)
        self.assertLess(85*60,5220);self.assertLess(5220,5400);self.assertLess(5400,5520)
        self.assertGreater(170*60,26*60+5520+2*1140+5*60)

    def test_exact_dormant_marker_and_no_catalog_weakening(self):
        wf=WORKFLOW.read_text()
        self.assertIn('ocf-ios-projectm-intel-diagnostic: queue',wf)
        self.assertIn('ocf-ios-projectm-intel-continuous: queue',wf)
        self.assertIn("&& 170 || 60",wf)
        self.assertIn('&& "$phase" == first',wf)
        for marker in ('wrapper_seconds=1140','wrapper_seconds=5520','cli_seconds=900',
                       'cli_seconds=5400','OCF_IOS_PROJECTM_RESPONSE_SECONDS=1200',
                       'OCF_IOS_PROJECTM_RESPONSE_SECONDS=5220','for phase in first cold corrupt',
                       'git rev-parse HEAD','OCF_CATALOG_SCOPE: exhaustive','verify-receipt',
                       'if [[ "$drive_status" != 0 ]]; then exit "$drive_status"; fi'):
            self.assertIn(marker,wf)
        arm=(ROOT/'.github/workflows/ios-projectm-product-proof.yml').read_text()
        self.assertNotIn('CONTINUOUS_INTEL',arm)
        route=(HERE/'product-route.dart.in').read_text()
        for marker in ('continuousIntelProof ? 85 : 35','for (final index in catalogOrder) {',
                       "'proofPCMSeries'", "expect(series?['frames'], 8)", 'expect(rendered, catalogOrder.length)',
                       "expect(verifiedPack['proofTextureCount'], 67)",
                       'selectedSequence + 8','beforePCM + 8*512',"progress.addCatalogMicros('pcm',duration)"):
            self.assertIn(marker,route)
        bridge=(ROOT/'ios/Runner/OcfProjectMBridge.swift').read_text()
        self.assertIn('for _ in 0..<8',bridge)
        self.assertIn('guard status == 1 else { break }',bridge)
        self.assertIn('session.acceptedPCMFrames += durations.count * 512',bridge)
        driver=(HERE/'intel-continuous-driver.dart.in').read_text()
        self.assertIn("configured!='1200' && configured!='5220'",driver)
        self.assertIn('integrationDriver(timeout:',driver)

if __name__=='__main__':unittest.main()
