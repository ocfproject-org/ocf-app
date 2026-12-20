// SPDX-License-Identifier: Apache-2.0
#include "../../runner/eyes_open_wgl_surface.h"

#include <array>
#include <cstring>
#include <filesystem>
#include <iostream>
#include <string_view>
#include <vector>

namespace {
std::filesystem::path ModulePath(HMODULE module) {
  std::array<wchar_t, 32768> path{};
  if (!module) return {};
  const DWORD n = GetModuleFileNameW(module, path.data(),
                                     static_cast<DWORD>(path.size()));
  if (!n || n >= path.size()) return {};
  return std::wstring(path.data(), n);
}

template <class Signature>
Signature FindExport(HMODULE module, const char* name) {
  const FARPROC symbol = GetProcAddress(module, name);
  if (!symbol) return nullptr;
  static_assert(sizeof(Signature) == sizeof(symbol));
  Signature pointer = nullptr;
  std::memcpy(&pointer, &symbol, sizeof(pointer));
  return pointer;
}

bool LocalMesa(ocf::WindowsEyesOpenWglSurface::BootstrapPixelFormat& bootstrap) {
  const auto executable = ModulePath(GetModuleHandleW(nullptr));
  const auto driver = GetModuleHandleW(L"opengl32.dll");
  const auto gallium = GetModuleHandleW(L"libgallium_wgl.dll");
  const auto driver_path = ModulePath(driver);
  const auto gallium_path = ModulePath(gallium);
  if (executable.empty() || driver_path.empty() || gallium_path.empty()) return false;
  const auto directory = executable.parent_path();
  std::error_code error;
  if (!std::filesystem::equivalent(driver_path, directory / L"opengl32.dll", error) ||
      !std::filesystem::equivalent(gallium_path, directory / L"libgallium_wgl.dll", error)) {
    return false;
  }
  bootstrap.choose = FindExport<decltype(bootstrap.choose)>(driver, "wglChoosePixelFormat");
  bootstrap.describe = FindExport<decltype(bootstrap.describe)>(driver, "wglDescribePixelFormat");
  bootstrap.set = FindExport<decltype(bootstrap.set)>(driver, "wglSetPixelFormat");
  return bootstrap.choose && bootstrap.describe && bootstrap.set;
}
}  // namespace

int main(int argc, char* argv[]) {
  const bool software = argc == 2 && std::string_view(argv[1]) == "--expect-mesa-llvmpipe";
  if (argc != 1 && !software) return 64;
  constexpr int kWidth = 256;
  constexpr int kHeight = 144;
  ocf::WindowsEyesOpenWglSurface surface;
  ocf::WindowsEyesOpenWglSurface::BootstrapPixelFormat bootstrap;
  if (software && !LocalMesa(bootstrap)) {
    std::cerr << "Required app-local Mesa WGL modules/exports were not loaded\n";
    return 4;
  }
  if (!surface.Open(kWidth, kHeight, "square", bootstrap)) {
    if (const auto* unavailable = surface.Unavailable()) {
      std::cout << "WGL_UNAVAILABLE: " << unavailable << '\n';
      return 77;
    }
    std::cerr << "Unexpected WGL/projectM initialization failure\n";
    return 1;
  }
  if (software) {
    const auto* renderer = reinterpret_cast<const char*>(glGetString(GL_RENDERER));
    if (!renderer || std::string_view(renderer).rfind("llvmpipe (", 0) != 0) {
      std::cerr << "Expected the Mesa llvmpipe software renderer\n";
      return 5;
    }
    std::cout << "WGL_LLVMPIPE: " << renderer << '\n';
  }
  std::array<float, 1024> pcm{};
  std::vector<uint8_t> frame(kWidth * kHeight * 4), prior;
  bool color_seen = false, changed = false;
  for (size_t i = 0; i < 24; ++i) {
    for (size_t sample = 0; sample < pcm.size(); ++sample) {
      pcm[sample] = (sample + i) % 16 < 8 ? 0.06f : -0.06f;
    }
    if (!surface.Frame(kWidth, kHeight, pcm.data(), 512, frame.data())) {
      std::cerr << "WGL final composite readback failed\n";
      return 2;
    }
    for (size_t j = 0; j < frame.size(); j += 4) {
      if (frame[j] != frame[j + 1] || frame[j + 1] != frame[j + 2]) {
        color_seen = true;
        break;
      }
    }
    changed = changed || (!prior.empty() && prior != frame);
    prior = frame;
    Sleep(33);
  }
  if (!(color_seen && changed)) {
    std::cerr << "Built-in Drifting Squares composite did not visibly animate\n";
    return 3;
  }
  std::cout << "WGL_RENDERED: colored, changing built-in preset composites\n";
  return 0;
}
