#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Archive pinned local ProjectM sources and patch only the private copy.
No network request, no changes to the original checkout."""
from pathlib import Path
import subprocess
import shutil
from pathlib import PurePosixPath
import sys
import tarfile

RENDERER = "4967dc003e5206d7df3ff447287f7609c47d2343"
EVALUATOR = "e8c311e86f4d8c082e96e02b6a33525034eee6d4"


def git(path, *args):
    return subprocess.check_output(["git", "-C", str(path), *args]).decode().strip()


def require(condition, reason):
    if not condition:
        raise RuntimeError(reason)


def archive(path, destination):
    destination.mkdir(parents=True, exist_ok=True)
    process = subprocess.Popen(["git", "-C", str(path), "archive", "HEAD"],
                               stdout=subprocess.PIPE)
    with tarfile.open(fileobj=process.stdout, mode="r|") as source:
        for member in source:
            relative = PurePosixPath(member.name)
            require(not relative.is_absolute() and ".." not in relative.parts,
                    "archive path escapes source")
            target = destination / relative
            if member.isdir():
                target.mkdir(parents=True, exist_ok=True)
            elif member.isfile():
                target.parent.mkdir(parents=True, exist_ok=True)
                with source.extractfile(member) as data, target.open("xb") as output:
                    shutil.copyfileobj(data, output)
                target.chmod(member.mode & 0o777)
            else:
                raise RuntimeError("unexpected link or special archive entry")
    require(process.wait() == 0, "git archive failed")


def replace(root, filename, before, after):
    path = root / filename
    raw = path.read_bytes()
    newline = b"\r\n" if b"\r\n" in raw else b"\n"
    old = before.encode().replace(b"\n", newline)
    new = after.encode().replace(b"\n", newline)
    require(raw.count(old) == 1, f"Unexpected pinned upstream anchor: {filename}")
    path.write_bytes(raw.replace(old, new))


def prepare(source, destination):
    evaluator = source / "vendor/projectm-eval"
    require(git(source, "rev-parse", "HEAD") == RENDERER, "wrong ProjectM commit")
    require(git(source, "rev-parse", "HEAD:vendor/projectm-eval") == EVALUATOR,
            "wrong evaluator gitlink")
    require(git(evaluator, "rev-parse", "HEAD") == EVALUATOR, "wrong evaluator commit")
    require(not git(source, "status", "--porcelain") and
            not git(evaluator, "status", "--porcelain"), "dirty source")
    require(not destination.exists(), "use a new private build directory")
    archive(source, destination)
    archive(evaluator, destination / "vendor/projectm-eval")
    # A headless CGL context has no default drawable. Preserve the framebuffer
    # supplied by the caller, following the already-tested iOS candidate fix.
    f = "src/libprojectM/ProjectM.cpp"
    replace(destination, f, "void ProjectM::RenderFrame()\n{",
            "void ProjectM::RenderFrame()\n{\n"
            "    GLint ocfHostFramebuffer = 0;\n"
            "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &ocfHostFramebuffer);")
    replace(destination, f, "glBindFramebuffer(GL_DRAW_FRAMEBUFFER, 0);",
            "glBindFramebuffer(GL_DRAW_FRAMEBUFFER, static_cast<GLuint>(ocfHostFramebuffer));")
    replace(destination, f, "#ifdef USE_GLES\n    // On WebGL2",
            "    if (ocfHostFramebuffer) {\n"
            "        GLenum target = GL_COLOR_ATTACHMENT0;\n"
            "        glDrawBuffers(1, &target);\n"
            "    }\n\n#ifdef USE_GLES\n    // On WebGL2")
    replace(destination, f, "GLenum backBuf = GL_BACK;",
            "GLenum backBuf = ocfHostFramebuffer ? GL_COLOR_ATTACHMENT0 : GL_BACK;")
    # Keep existing framebuffer lifecycle fixes from the iOS route.
    replace(destination, "src/libprojectM/Renderer/Framebuffer.cpp",
            "glFramebufferTexture2D(GL_FRAMEBUFFER, attachmentType, GL_TEXTURE_2D, 0, 0);\n"
            "    UpdateDrawBuffers(framebufferIndex);\n\n"
            "    m_attachments.at(framebufferIndex).erase(attachmentType);",
            "glFramebufferTexture2D(GL_FRAMEBUFFER, attachmentType, GL_TEXTURE_2D, 0, 0);\n"
            "    m_attachments.at(framebufferIndex).erase(attachmentType);\n"
            "    UpdateDrawBuffers(framebufferIndex);")
    blur = "src/libprojectM/MilkdropPreset/BlurTexture.cpp"
    replace(destination, blur, "    AllocateTextures(sourceTexture);",
            "    GLint origReadFramebuffer;\n"
            "    GLint origDrawFramebuffer;\n"
            "    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &origReadFramebuffer);\n"
            "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &origDrawFramebuffer);\n\n"
            "    AllocateTextures(sourceTexture);")
    replace(destination, blur,
            "    // Remember previously bound framebuffer\n"
            "    GLint origReadFramebuffer;\n"
            "    GLint origDrawFramebuffer;\n"
            "    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &origReadFramebuffer);\n"
            "    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &origDrawFramebuffer);\n\n", "")
    (destination / "OCF_PROJECTM_PATCH_SOURCE").write_text(f"{RENDERER}\n{EVALUATOR}\n")
    require(not git(source, "status", "--porcelain") and
            not git(evaluator, "status", "--porcelain"), "original checkout changed")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: prepare_pinned_source.py SOURCE NEW_DESTINATION")
    prepare(Path(sys.argv[1]).resolve(strict=True), Path(sys.argv[2]).resolve())
