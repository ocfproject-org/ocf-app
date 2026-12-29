#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Patch disposable pinned upstream sources only for an iOS GLES3 proof."""
import pathlib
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
# Keep the exact upstream patches visible in hosted proof logs.
subprocess.run(["git", "-C", str(root), "-c", "core.whitespace=blank-at-eol,blank-at-eof,space-before-tab,cr-at-eol", "diff", "--check"], check=True)
subprocess.run(["git", "-C", str(root), "diff"], check=True)
