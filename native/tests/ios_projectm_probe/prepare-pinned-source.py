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
    text = path.read_text()
    if text.count(before) != 1:
        raise RuntimeError(f"Unexpected pinned upstream anchor: {path}")
    path.write_text(text.replace(before, after))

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
# SOIL2 otherwise adds GLES2 headers automatically on iOS, even in GLES3.
replace("vendor/SOIL2/SOIL2.c",
        "!defined( SOIL_GLES1 ) && !defined( SOIL_GLES2 )",
        "!defined( SOIL_GLES1 ) && !defined( SOIL_GLES2 ) && !defined( SOIL_GLES3 )")
replace("vendor/SOIL2/SOIL2.c",
        "#if defined( SOIL_GLES3 )\n    #include <GLES3/gl3.h>",
        "#if defined( SOIL_GLES3 )\n"
        "    #ifdef SOIL_PLATFORM_IOS\n"
        "        #include <OpenGLES/ES3/gl.h>\n"
        "        #include <OpenGLES/ES3/glext.h>\n"
        "    #else\n"
        "        #include <GLES3/gl3.h>\n"
        "    #endif")
# Keep the exact upstream patches visible in hosted proof logs.
subprocess.run(["git", "-C", str(root), "diff", "--check"], check=True)
subprocess.run(["git", "-C", str(root), "diff"], check=True)
