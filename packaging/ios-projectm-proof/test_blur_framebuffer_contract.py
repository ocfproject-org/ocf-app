# SPDX-License-Identifier: Apache-2.0
"""Portable guard for the source-only blur ownership correction."""
from importlib.util import spec_from_file_location, module_from_spec
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]
HERE=ROOT/'packaging/ios-projectm-proof'
spec=spec_from_file_location('blur_probe',HERE/'probe-blur-framebuffer.py')
probe=module_from_spec(spec); spec.loader.exec_module(probe)


class BlurFramebufferContractTest(unittest.TestCase):
    def test_probe_detects_exact_order_and_rejects_ambiguous_statement(self):
        declare='GLint origReadFramebuffer; GLint origDrawFramebuffer;'
        read='glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &origReadFramebuffer);'
        draw='glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &origDrawFramebuffer);'
        alloc='AllocateTextures(sourceTexture);'
        restore='glBindFramebuffer(GL_READ_FRAMEBUFFER, origReadFramebuffer); glBindFramebuffer(GL_DRAW_FRAMEBUFFER, origDrawFramebuffer);'
        wrap=lambda x: 'void BlurTexture::Update( '+x+' } void BlurTexture::Bind('
        old=probe.extract_update(wrap(' '.join((alloc,declare,read,draw,restore))))
        new=probe.extract_update(wrap(' '.join((declare,read,draw,alloc,restore))))
        self.assertLess(old.index(alloc),old.index(read))
        self.assertLess(new.index(draw),new.index(alloc))
        with self.assertRaises(AssertionError):probe.extract_update(wrap(' '.join((declare,read,draw,alloc,alloc,restore))))

    def test_real_gate_unchanged_and_no_error_clearing_in_blur_patch(self):
        patch=(HERE/'prepare-pinned-source.py').read_text()
        section=patch.split('# BlurTexture::Update must capture',1)[1].split('# A fixed, numeric',1)[0]
        self.assertIn('AllocateTextures(sourceTexture);',section)
        self.assertIn('GL_READ_FRAMEBUFFER_BINDING',section)
        self.assertIn('GL_DRAW_FRAMEBUFFER_BINDING',section)
        self.assertNotIn('glGetError',section)
        renderer=(ROOT/'ios/Runner/OcfProjectMRenderer.mm').read_text()
        self.assertIn('const GLenum error = glGetError();',renderer)
        self.assertIn('frame-gl-error-%u',renderer)
        route=(HERE/'product-route.dart.in').read_text()
        for marker in ('expect(rendered, catalogOrder.length)',"expect(verifiedPack['proofTextureCount'], 67)","expect(catalogSelected, isTrue)","greaterThan(selectedSequence)","greaterThan(beforePCM)"):
            self.assertIn(marker,route)

if __name__=='__main__':unittest.main()
