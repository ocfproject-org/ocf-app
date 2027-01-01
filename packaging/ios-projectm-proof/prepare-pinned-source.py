#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Patch disposable pinned upstream sources only for an iOS GLES3 proof."""
import pathlib
import re
import subprocess
import sys

root = pathlib.Path(sys.argv[1]).resolve()
def git(*args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()
assert git("rev-parse", "HEAD") == "4967dc003e5206d7df3ff447287f7609c47d2343"
assert git("rev-parse", "HEAD:vendor/projectm-eval") == "e8c311e86f4d8c082e96e02b6a33525034eee6d4"
assert subprocess.check_output(["git", "-C", str(root / "vendor/projectm-eval"),
                               "rev-parse", "HEAD"], text=True).strip() == "e8c311e86f4d8c082e96e02b6a33525034eee6d4"
assert not git("status", "--porcelain")

def replace(path, before, after):
    path = root / path
    raw = path.read_bytes()
    newline = b"\r\n" if b"\r\n" in raw else b"\n"
    old = before.encode().replace(b"\n", newline)
    new = after.encode().replace(b"\n", newline)
    if raw.count(old) != 1:
        raise RuntimeError(f"Unexpected pinned upstream anchor: {path}")
    path.write_bytes(raw.replace(old, new))

# iOS exports GLES3 from Apple's OpenGLES framework, not EGL or desktop GL.
replace("CMakeLists.txt",
        "if(ENABLE_GLES)\n        message(STATUS",
        "if(ENABLE_GLES AND CMAKE_SYSTEM_NAME STREQUAL iOS)\n"
        "        find_library(OCF_IOS_GLES OpenGLES REQUIRED)\n"
        "        set(PROJECTM_OPENGL_LIBRARIES \"${OCF_IOS_GLES}\")\n"
        "        set(USE_GLES ON)\n"
        "    elseif(ENABLE_GLES)\n        message(STATUS")
replace("src/libprojectM/projectM-opengl.h",
        "#ifdef __APPLE__\n# include <OpenGL/gl3.h>",
        "#if defined(__APPLE__) && defined(USE_GLES)\n"
        "# include <OpenGLES/ES3/gl.h>\n"
        "# include <OpenGLES/ES3/glext.h>\n"
        "#elif defined(__APPLE__)\n# include <OpenGL/gl3.h>")
# Keep SOIL2's automatic mobile header branch but use ES3 consistently.
replace("vendor/SOIL2/SOIL2.c",
        "#if defined( SOIL_GLES3 )\n    #include <GLES3/gl3.h>",
        "#if defined( SOIL_GLES3 )\n"
        "    #ifdef SOIL_PLATFORM_IOS\n"
        "        #include <OpenGLES/ES3/gl.h>\n"
        "        #include <OpenGLES/ES3/glext.h>\n"
        "    #else\n"
        "        #include <GLES3/gl3.h>\n"
        "    #endif")
replace("vendor/SOIL2/SOIL2.c", "<OpenGLES/ES2/gl.h>", "<OpenGLES/ES3/gl.h>")
replace("vendor/SOIL2/SOIL2.c", "<OpenGLES/ES2/glext.h>", "<OpenGLES/ES3/glext.h>")
# EAGL needs an explicit framebuffer; framebuffer zero is not drawable.
replace("src/libprojectM/ProjectM.cpp",
        "void ProjectM::RenderFrame()\n{",
        "void ProjectM::RenderFrame()\n{\n"
        "    GLint ocfHostFramebuffer = 0;\n"
        "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &ocfHostFramebuffer);")
replace("src/libprojectM/ProjectM.cpp",
        "glBindFramebuffer(GL_DRAW_FRAMEBUFFER, 0);",
        "glBindFramebuffer(GL_DRAW_FRAMEBUFFER, static_cast<GLuint>(ocfHostFramebuffer));")
replace("src/libprojectM/ProjectM.cpp",
        "GLenum backBuf = GL_BACK;",
        "GLenum backBuf = ocfHostFramebuffer ? GL_COLOR_ATTACHMENT0 : GL_BACK;")
# GLES framebuffer draw-buffer routing must not target a detached texture.
# The pinned RemoveAttachment method refreshed the draw-buffer list before
# removing the attachment from its map. Presets that remove the motion-vector
# target could then draw with the stale color attachment enabled (native
# simulator frame GL_INVALID_FRAMEBUFFER_OPERATION, 0x0506). Update the real
# attachment map first; retain all underlying texture/rendering logic.
replace("src/libprojectM/Renderer/Framebuffer.cpp",
        "glFramebufferTexture2D(GL_FRAMEBUFFER, attachmentType, GL_TEXTURE_2D, 0, 0);\n"
        "    UpdateDrawBuffers(framebufferIndex);\n\n"
        "    m_attachments.at(framebufferIndex).erase(attachmentType);",
        "glFramebufferTexture2D(GL_FRAMEBUFFER, attachmentType, GL_TEXTURE_2D, 0, 0);\n"
        "    m_attachments.at(framebufferIndex).erase(attachmentType);\n"
        "    UpdateDrawBuffers(framebufferIndex);")
# BlurTexture::Update must capture the caller's split read/draw ownership
# BEFORE AllocateTextures, because Framebuffer::SetSize binds its own FBO
# and explicitly unbinds to 0 on first allocation or resize. Saving afterward
# restores 0 and subsequent custom shapes/waves draw to the nondrawable EAGL
# default framebuffer. Preserve the original render and GL-error gate; only
# move the existing binding snapshot, not the allocation, passes or restore.
replace("src/libprojectM/MilkdropPreset/BlurTexture.cpp",
        "    AllocateTextures(sourceTexture);",
        "    // Remember caller FBOs before allocation may unbind both.\n"
        "    GLint origReadFramebuffer;\n"
        "    GLint origDrawFramebuffer;\n"
        "    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &origReadFramebuffer);\n"
        "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &origDrawFramebuffer);\n\n"
        "    AllocateTextures(sourceTexture);")
replace("src/libprojectM/MilkdropPreset/BlurTexture.cpp",
        "    // Remember previously bound framebuffer\n"
        "    GLint origReadFramebuffer;\n"
        "    GLint origDrawFramebuffer;\n"
        "    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &origReadFramebuffer);\n"
        "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &origDrawFramebuffer);\n\n",
        "")
# A fixed, numeric, lock-free terminal witness from the isolated proof-only
# framework. No render behavior, callback, preset data or audio is changed.
# Role 100 = active preset, 200 = transitioning preset. Marks inside the
# MilkDrop renderer identify the next operation, not that it completed.
replace("src/libprojectM/ProjectM.cpp", "#include <Audio/PCM.hpp>",
        "#include <Audio/PCM.hpp>\n#include <atomic>")
replace("src/libprojectM/ProjectM.cpp", "namespace libprojectM {\n\nProjectM::ProjectM()",
        "namespace libprojectM {\n\n"
        "static_assert(ATOMIC_INT_LOCK_FREE == 2, \"Proof stage requires lock-free int atomic\");\n"
        "static std::atomic<int> ocfProofStage{0};\n"
        "static thread_local int ocfProofRole = 0;\n"
        "extern \"C\" __attribute__((visibility(\"default\"))) int ocf_projectm_proof_render_stage() noexcept\n"
        "{ return ocfProofStage.load(std::memory_order_relaxed); }\n"
        "void ocfProofRenderMark(int stage) noexcept\n"
        "{ ocfProofStage.store(ocfProofRole + stage, std::memory_order_relaxed); }\n\n"
        "ProjectM::ProjectM()")
replace("src/libprojectM/ProjectM.cpp", "    // Update FPS and other timer values.",
        "    ocfProofRole = 0;\n    ocfProofRenderMark(1);\n    // Update FPS and other timer values.")
replace("src/libprojectM/ProjectM.cpp", "    // Update and retrieve audio data",
        "    ocfProofRenderMark(2);\n    // Update and retrieve audio data")
replace("src/libprojectM/ProjectM.cpp", "            m_transitioningPreset->RenderFrame(audioData, renderContext);",
        "            ocfProofRole = 200;\n            ocfProofRenderMark(0);\n"
        "            m_transitioningPreset->RenderFrame(audioData, renderContext);")
replace("src/libprojectM/ProjectM.cpp", "    m_activePreset->RenderFrame(audioData, renderContext);",
        "    ocfProofRole = 100;\n    ocfProofRenderMark(0);\n"
        "    m_activePreset->RenderFrame(audioData, renderContext);\n"
        "    ocfProofRole = 0;\n    ocfProofRenderMark(300);")
replace("src/libprojectM/ProjectM.cpp", "        m_transition->Draw(*m_activePreset, *m_transitioningPreset, renderContext, audioData);",
        "        ocfProofRenderMark(310);\n"
        "        m_transition->Draw(*m_activePreset, *m_transitioningPreset, renderContext, audioData);")
replace("src/libprojectM/ProjectM.cpp", "        m_textureCopier->Draw(m_activePreset->OutputTexture(), false, false);",
        "        ocfProofRenderMark(320);\n"
        "        m_textureCopier->Draw(m_activePreset->OutputTexture(), false, false);")
replace("src/libprojectM/ProjectM.cpp", "    m_previousFrameVolume = audioData.vol;",
        "    m_previousFrameVolume = audioData.vol;\n    ocfProofRenderMark(400);")
replace("src/libprojectM/MilkdropPreset/MilkdropPreset.cpp", "namespace libprojectM {\nnamespace MilkdropPreset {",
        "namespace libprojectM {\nvoid ocfProofRenderMark(int stage) noexcept;\nnamespace MilkdropPreset {")
for anchor, mark in [
    ("    // Update framebuffer and u/v texture size if needed", 1),
    ("    PerFrameUpdate();", 2),
    ("    // y-flip the previous frame and assign the flipped texture as", 3),
    ("    m_perPixelMesh.Draw(m_state, m_perFrameContext, m_perPixelContext);", 4),
    ("    // Update blur textures", 5),
    ("    // Draw audio-data-related stuff", 6),
    ("    // y-flip the image for final compositing again", 7),
    ("    m_finalComposite.Draw(m_state, m_perFrameContext);", 8),
    ("    // Swap framebuffer IDs for the next frame.", 9),
]:
    replace("src/libprojectM/MilkdropPreset/MilkdropPreset.cpp", anchor,
            f"    ocfProofRenderMark({mark});\n" + anchor)

# Exact native ordinal 487 reached outer mark 108. Refine the actual
# composite call without changing any operation or GL synchronization.
replace("src/libprojectM/MilkdropPreset/FinalComposite.cpp",
        "namespace libprojectM {\nnamespace MilkdropPreset {",
        "namespace libprojectM {\nvoid ocfProofRenderMark(int stage) noexcept;\nnamespace MilkdropPreset {")
for anchor, mark in [
    ("        InitializeMesh(presetState);", 20),
    ("        ApplyHueShaderColors(presetState);", 21),
    ("        glDisable(GL_BLEND);", 22),
    ("        glBufferSubData(GL_ARRAY_BUFFER, 0, sizeof(MeshVertex) * vertexCount, m_vertices.data());", 23),
    ("        m_compositeShader->LoadVariables(presetState, perFrameContext);", 24),
    ("        glDrawElements(GL_TRIANGLES, indexCount, GL_UNSIGNED_INT, nullptr);", 25),
    ("        // Apply old-school filters", 26),
    ("            m_filters->Draw();", 27),
    ("    glBindVertexArray(0);\n    Renderer::Shader::Unbind();", 28),
    ("    Renderer::Shader::Unbind();", 29),
]:
    indent=anchor[:len(anchor)-len(anchor.lstrip())]
    replace("src/libprojectM/MilkdropPreset/FinalComposite.cpp", anchor,
            f"{indent}ocfProofRenderMark({mark});\n" + anchor)
replace("src/libprojectM/MilkdropPreset/MilkdropPreset.cpp",
        "    m_finalComposite.Draw(m_state, m_perFrameContext);",
        "    m_finalComposite.Draw(m_state, m_perFrameContext);\n    ocfProofRenderMark(30);")
replace("src/libprojectM/MilkdropPreset/MilkdropPreset.cpp",
        "        // Flip texture again in \"previous\" framebuffer as old-school effects are still upside down.",
        "        ocfProofRenderMark(31);\n        // Flip texture again in \"previous\" framebuffer as old-school effects are still upside down.")

# Source-bound invariant: these two renderer source files differ only by
# diagnostic calls/declarations, not native control, math, GL or preset data.
for filename in ("src/libprojectM/MilkdropPreset/FinalComposite.cpp",
                 "src/libprojectM/MilkdropPreset/MilkdropPreset.cpp"):
    baseline=subprocess.check_output(["git","-C",str(root),"show",f"HEAD:{filename}"])
    prepared=(root/filename).read_bytes()
    stripped=re.sub(rb"^[ \t]*(?:void ocfProofRenderMark\(int stage\) noexcept;|ocfProofRenderMark\(\d+\);)\r?\n",b"",prepared,flags=re.M)
    if stripped!=baseline:
        raise RuntimeError("Composite diagnostic changed a native operation")

# Keep the exact upstream patches visible in hosted proof logs.
subprocess.run(["git", "-C", str(root), "-c", "core.whitespace=blank-at-eol,blank-at-eof,space-before-tab,cr-at-eol", "diff", "--check"], check=True)
subprocess.run(["git", "-C", str(root), "diff"], check=True)
