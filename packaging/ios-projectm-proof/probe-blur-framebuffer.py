#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Source-bound portable red/green ownership probe; no OpenGL/GPU/preset IO.

Run on the disposable pinned ProjectM source after prepare-pinned-source.py.
Extract the actual order of binding snapshot/allocation/restore from HEAD and
patched Update. Compile those exact statements against a minimal mock of the
pinned Framebuffer::SetSize unbind side effect; this is not an Apple render.
"""
import argparse
from pathlib import Path
import subprocess
import tempfile

PIN='4967dc003e5206d7df3ff447287f7609c47d2343'
BLUR='src/libprojectM/MilkdropPreset/BlurTexture.cpp'
FB='src/libprojectM/Renderer/Framebuffer.cpp'
MILK='src/libprojectM/MilkdropPreset/MilkdropPreset.cpp'


def git(root,*args):
    return subprocess.check_output(['git','-C',str(root),*args],text=True)


def extract_update(source):
    start=source.index('void BlurTexture::Update(')
    end=source.index('void BlurTexture::Bind(',start)
    body=source[start:end]
    expected=('GLint origReadFramebuffer;', 'GLint origDrawFramebuffer;',
        'glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &origReadFramebuffer);',
        'glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &origDrawFramebuffer);',
        'AllocateTextures(sourceTexture);', 'glBindFramebuffer(GL_READ_FRAMEBUFFER, origReadFramebuffer);',
        'glBindFramebuffer(GL_DRAW_FRAMEBUFFER, origDrawFramebuffer);')
    for token in expected:
        assert body.count(token)==1, token
    # Actual order from the source is the operation under test. Other blur
    # processing is unchanged by the patch and not simulated as native GL.
    return '\n'.join('  '+token for token in sorted(expected,key=body.index))


def extract_resize_unbind(source):
    start=source.index('bool Framebuffer::SetSize(')
    end=source.index('auto Framebuffer::Width()',start)
    body=source[start:end]
    assert body.count('glBindFramebuffer(GL_FRAMEBUFFER, 0);')==1
    assert '(width == m_width && height == m_height)' in body
    return 'glBindFramebuffer(GL_FRAMEBUFFER, 0);'


def probe(root):
    assert git(root,'rev-parse','HEAD').strip()==PIN
    original=git(root,'show',f'HEAD:{BLUR}')
    patched=(root/BLUR).read_text()
    snapshot=("    GLint origReadFramebuffer;\n"
              "    GLint origDrawFramebuffer;\n"
              "    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &origReadFramebuffer);\n"
              "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &origDrawFramebuffer);\n\n")
    assert original.count("    // Remember previously bound framebuffer\n"+snapshot)==1
    assert original.count("    AllocateTextures(sourceTexture);")==1
    assert patched==original.replace("    // Remember previously bound framebuffer\n"+snapshot, "").replace(
        "    AllocateTextures(sourceTexture);", "    // Remember caller FBOs before allocation may unbind both.\n"+snapshot+"    AllocateTextures(sourceTexture);")
    fb=(root/FB).read_text(); milk=(root/MILK).read_text()
    unbind=extract_resize_unbind(fb)
    assert 'm_blurFramebuffer.SetSize(width2, height2);' in patched
    assert milk.index('m_state.blurTexture.Update(*warpedImage, m_perFrameContext);') < milk.index('    for (auto& shape : m_customShapes)')
    old,new=extract_update(original),extract_update(patched)
    assert old.index('AllocateTextures') < old.index('glGetIntegerv')
    assert new.index('glGetIntegerv') < new.index('AllocateTextures')
    # Neither resize behavior nor restore targets changed; exercise separate
    # read/draw, first allocation, resized and unchanged-size cases.
    cpp='''#include <cassert>\n#include <iostream>\nusing GLint=int;\nenum { GL_READ_FRAMEBUFFER_BINDING, GL_DRAW_FRAMEBUFFER_BINDING, GL_READ_FRAMEBUFFER, GL_DRAW_FRAMEBUFFER, GL_FRAMEBUFFER };\nint readFbo=0, drawFbo=0; bool resize=false;\nvoid glGetIntegerv(int target, GLint* out) {*out=target==GL_READ_FRAMEBUFFER_BINDING?readFbo:drawFbo;}\nvoid glBindFramebuffer(int target,int id) { if(target==GL_FRAMEBUFFER||target==GL_READ_FRAMEBUFFER) readFbo=id; if(target==GL_FRAMEBUFFER||target==GL_DRAW_FRAMEBUFFER) drawFbo=id; }\nvoid AllocateTextures(int sourceTexture) { (void)sourceTexture; if(resize) { '''+unbind+''' } }\nvoid oldUpdate(int sourceTexture) {\n'''+old+'''\n}\nvoid newUpdate(int sourceTexture) {\n'''+new+'''\n}\nint main() {\n  for(bool changed : {true,false,true}) {\n    resize=changed;readFbo=17;drawFbo=29;oldUpdate(1);\n    if(changed) { assert(readFbo==0 && drawFbo==0); } else { assert(readFbo==17 && drawFbo==29); }\n    readFbo=17;drawFbo=29;newUpdate(1);assert(readFbo==17 && drawFbo==29);\n  }\n  std::cout << "PINNED_BLUR_FBO_OWNERSHIP_RED_GREEN_PASS (portable mock; no actual GL)\\n";\n}\n'''
    with tempfile.TemporaryDirectory(prefix='ocf-blur-fbo-probe-') as folder:
        path=Path(folder);(path/'probe.cpp').write_text(cpp)
        subprocess.run(['c++','-std=c++14','-Wall','-Wextra','-Werror',str(path/'probe.cpp'),'-o',str(path/'probe')],check=True)
        subprocess.run([str(path/'probe')],check=True)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('upstream',type=Path)
    probe(p.parse_args().upstream)
