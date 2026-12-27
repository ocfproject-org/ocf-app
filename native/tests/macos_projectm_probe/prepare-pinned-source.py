#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Apply explicit offscreen output-target support to disposable pinned source."""
import pathlib
import subprocess
import sys

root = pathlib.Path(sys.argv[1]).resolve()
def git(*args, path=root):
    return subprocess.check_output(["git", "-C", str(path), *args], text=True).strip()
assert git("rev-parse", "HEAD") == "4967dc003e5206d7df3ff447287f7609c47d2343"
assert git("rev-parse", "HEAD:vendor/projectm-eval") == "e8c311e86f4d8c082e96e02b6a33525034eee6d4"
assert git("rev-parse", "HEAD", path=root / "vendor/projectm-eval") == "e8c311e86f4d8c082e96e02b6a33525034eee6d4"
assert not git("status", "--porcelain")

path = root / "src/libprojectM/ProjectM.cpp"
raw = path.read_bytes()
newline = b"\r\n" if b"\r\n" in raw else b"\n"
for before, after in (
    ("void ProjectM::RenderFrame()\n{",
     "void ProjectM::RenderFrame()\n{\n"
     "    GLint ocfHostFramebuffer = 0;\n"
     "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &ocfHostFramebuffer);"),
    ("glBindFramebuffer(GL_DRAW_FRAMEBUFFER, 0);",
     "glBindFramebuffer(GL_DRAW_FRAMEBUFFER, static_cast<GLuint>(ocfHostFramebuffer));"),
    ("GLenum backBuf = GL_BACK;",
     "GLenum backBuf = ocfHostFramebuffer ? GL_COLOR_ATTACHMENT0 : GL_BACK;"),
):
    old = before.encode().replace(b"\n", newline)
    new = after.encode().replace(b"\n", newline)
    if raw.count(old) != 1:
        raise RuntimeError("Offscreen-render target anchor changed")
    raw = raw.replace(old, new)
path.write_bytes(raw)
subprocess.run(["git", "-C", str(root), "-c", "core.whitespace=blank-at-eol,blank-at-eof,space-before-tab,cr-at-eol", "diff", "--check"], check=True)
subprocess.run(["git", "-C", str(root), "diff"], check=True)
