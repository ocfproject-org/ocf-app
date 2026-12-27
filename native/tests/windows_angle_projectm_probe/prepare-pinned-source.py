#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Enable the actual pinned GLES rendering branch with Windows ANGLE."""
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

def replace(name, before, after):
    path = root / name
    raw = path.read_bytes()
    newline = b"\r\n" if b"\r\n" in raw else b"\n"
    old = before.encode().replace(b"\n", newline)
    new = after.encode().replace(b"\n", newline)
    if raw.count(old) != 1:
        raise RuntimeError(f"Unexpected exact upstream anchor: {name}")
    path.write_bytes(raw.replace(old, new))

replace("CMakeLists.txt",
        "if(ENABLE_GLES)\n        message(STATUS",
        "if(ENABLE_GLES AND CMAKE_SYSTEM_NAME STREQUAL Windows)\n"
        "        find_package(unofficial-angle CONFIG REQUIRED)\n"
        "        set(PROJECTM_OPENGL_LIBRARIES unofficial::angle::libGLESv2 unofficial::angle::libEGL)\n"
        "        set(USE_GLES ON)\n"
        "    elseif(ENABLE_GLES)\n        message(STATUS")
replace("src/libprojectM/projectM-opengl.h",
        "#elif defined(_WIN32)\n# define GLM_FORCE_CXX03",
        "#elif defined(_WIN32) && defined(USE_GLES)\n"
        "# include <GLES3/gl3.h>\n"
        "#elif defined(_WIN32)\n# define GLM_FORCE_CXX03")
# Windows GLES3 already includes Khronos headers above; avoid desktop WGL branch.
replace("vendor/SOIL2/SOIL2.c",
        "#if defined( SOIL_GLES2 )\n\t#ifdef SOIL_PLATFORM_IOS",
        "#if defined(SOIL_GLES3) && defined(_WIN32)\n"
        "    /* Use GLES3 headers already included above. */\n"
        "#elif defined( SOIL_GLES2 )\n\t#ifdef SOIL_PLATFORM_IOS")
# This independent Windows qualification adds UTF-8 cache-root support.
# The exact file scanner otherwise constructs a narrow Windows path and the
# image decoder would silently return a placeholder for CJK profile paths.
replace("src/libprojectM/Renderer/FileScanner.cpp",
        "path basePath(currentPath);",
        "auto basePath = u8path(currentPath);")
replace("src/libprojectM/Renderer/FileScanner.cpp",
        "entry.path().extension().string()",
        "entry.path().extension().u8string()")
replace("src/libprojectM/Renderer/FileScanner.cpp",
        "callback(entry.path().string(), entry.path().stem().string());",
        "callback(entry.path().u8string(), entry.path().stem().u8string());")
replace("src/libprojectM/Renderer/TextureManager.cpp",
        "#include <algorithm>",
        "#include <algorithm>\n#include <filesystem>\n#include <fstream>")
replace("src/libprojectM/Renderer/TextureManager.cpp",
        "unsigned int const tex = SOIL_load_OGL_texture(\n"
        "        file.filePath.c_str(),",
        "const auto sourcePath = std::filesystem::u8path(file.filePath);\n"
        "    std::error_code fileError;\n"
        "    if (std::filesystem::symlink_status(sourcePath, fileError).type() != std::filesystem::file_type::regular || fileError) return {};\n"
        "    const auto bytes = std::filesystem::file_size(sourcePath, fileError);\n"
        "    if (fileError || bytes == 0 || bytes > (4u << 20)) return {};\n"
        "    std::vector<unsigned char> input(static_cast<size_t>(bytes));\n"
        "    std::ifstream stream(sourcePath, std::ios::binary);\n"
        "    if (!stream.read(reinterpret_cast<char*>(input.data()), static_cast<std::streamsize>(bytes)) ||\n"
        "        stream.peek() != std::ifstream::traits_type::eof()) return {};\n"
        "    unsigned int const tex = SOIL_load_OGL_texture_from_memory(\n"
        "        input.data(), static_cast<int>(input.size()),")
# The pinned projectM-opengl.h is CRLF. Preserve that existing line ending
# while still checking whitespace and patch correctness.
subprocess.run(["git", "-C", str(root), "-c",
                "core.whitespace=blank-at-eol,blank-at-eof,space-before-tab,cr-at-eol",
                "diff", "--check"], check=True)
subprocess.run(["git", "-C", str(root), "diff"], check=True)
