# SPDX-License-Identifier: Apache-2.0
"""Portable source guards; real Swift/GLES execution remains native proof."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class InitialSelectionPolicyTest(unittest.TestCase):
    def test_initial_cut_does_not_disable_later_transition_or_pcm(self):
        bridge = (ROOT/'ios/Runner/OcfProjectMBridge.swift').read_text()
        self.assertIn('var presentedOriginal = false', bridge)
        self.assertIn('let smoothOriginalTransition = call.method == "setPackPreset" && session.presentedOriginal', bridge)
        self.assertIn('animate: smoothOriginalTransition', bridge)
        self.assertIn('if call.method == "setPackPreset", selected && frame >= 0, !session.presentedOriginal', bridge)
        self.assertIn('session.firstOriginalSmoothTransition = smoothOriginalTransition', bridge)
        self.assertIn('session.presentedOriginal = true', bridge)
        self.assertIn('session.animate = foreground && (args["animate"] as? Bool == true)', bridge)
        self.assertIn('guard foreground && session.animate && !session.busy && !session.selecting', bridge)
        self.assertIn('session.acceptedPCMFrames += samples.count / 8', bridge)
        self.assertIn('guard id >= 0', bridge)

    def test_actual_integrator_keeps_full_witness_and_adds_transition_assertions(self):
        test = (ROOT/'packaging/ios-projectm-proof/product-route.dart.in').read_text()
        for witness in ["expect(initialSelection?['firstOriginalAccepted'], true)",
                        "expect(initialSelection?['firstOriginalSmoothTransition'], false)",
                        "expect(selection?['smoothTransition'], true)",
                        'return (await pcmFrames()) > 512',
                        "'actual Flutter texture and passive engine PCM', seconds: 45",
                        "'real changing presented native pixels'", 'hasLength(552)',
                        'rendererStage']:
            self.assertIn(witness, test)

    def test_diagnostic_is_bounded_and_only_in_disposable_proof_source(self):
        renderer = (ROOT/'ios/Runner/OcfProjectMRenderer.mm').read_text()
        self.assertIn('#if defined(OCF_IOS_PROJECTM_PROOF) && OCF_IOS_PROJECTM_PROOF\n// Diagnostic numbers only', renderer)
        self.assertIn('@"rendererStage": @(ocf_projectm_proof_render_stage())', renderer)
        upstream = (ROOT/'packaging/ios-projectm-proof/prepare-pinned-source.py').read_text()
        self.assertIn('ATOMIC_INT_LOCK_FREE == 2', upstream)
        self.assertIn('std::memory_order_relaxed', upstream)
        self.assertIn('ocfProofRole = 100', upstream)
        self.assertIn('ocfProofRole = 200', upstream)
        self.assertIn('ocfProofRenderMark(400)', upstream)
        self.assertIn('m_transition->Draw(*m_activePreset, *m_transitioningPreset, renderContext, audioData)', upstream)
        self.assertIn('Composite diagnostic changed a native operation',upstream)
        for mark in ('InitializeMesh(presetState);','ApplyHueShaderColors(presetState);','glBufferSubData(GL_ARRAY_BUFFER','m_compositeShader->LoadVariables','glDrawElements(GL_TRIANGLES','m_filters->Draw','ocfProofRenderMark(30)','ocfProofRenderMark(31)'):
            self.assertIn(mark,upstream)


if __name__ == '__main__': unittest.main()
