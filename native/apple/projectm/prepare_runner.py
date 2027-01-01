#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bind the held macOS renderer to a disposable ordinary Flutter app source.
Refuses Git checkouts. Never modifies a shipping repository or signs a build."""
from pathlib import Path
import sys


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def patch(root, path, old, new, expected=1):
    path = root / path
    raw = path.read_text()
    require(raw.count(old) == expected, f"unexpected source anchor in {path}")
    path.write_text(raw.replace(old, new))


def prepare(root):
    require(not (root / ".git").exists(), "refusing a Git checkout")
    require((root / ".ocf-mac-projectm-disposable").is_file(), "disposable marker missing")
    # Native package integration is only inserted into the private candidate.
    patch(root, "macos/Runner/DebugProfile.entitlements",
          "\t<key>com.apple.security.network.server</key>\n\t<true/>",
          "\t<key>com.apple.security.network.server</key>\n\t<true/>\n"
          "\t<key>com.apple.security.network.client</key>\n\t<true/>")
    window = "macos/Runner/MainFlutterWindow.swift"
    patch(root, window, "class MainFlutterWindow: NSWindow {",
          "class MainFlutterWindow: NSWindow {\n"
          "  private var projectMProofBridge: OcfMacProjectMBridge?")
    patch(root, window, "    RegisterGeneratedPlugins(registry: flutterViewController)",
          "    RegisterGeneratedPlugins(registry: flutterViewController)\n"
          "    projectMProofBridge = OcfMacProjectMBridge(registrar:\n"
          '      flutterViewController.registrar(forPlugin: "OCFMacProjectMProof"))')
    pbx = "macos/Runner.xcodeproj/project.pbxproj"
    for filename, ref, source, kind in [
        ("OcfMacProjectMRenderer.mm", "A10100000000000000000001", "A10100000000000000000002", "sourcecode.cpp.objcpp"),
        ("OcfMacProjectMBridge.swift", "A10100000000000000000003", "A10100000000000000000004", "sourcecode.swift"),
        ("OcfOriginalPack.swift", "A10100000000000000000005", "A10100000000000000000006", "sourcecode.swift"),
    ]:
        patch(root, pbx, "/* Begin PBXBuildFile section */",
              "/* Begin PBXBuildFile section */\n"
              f"\t\t{source} /* {filename} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref}; }};")
        patch(root, pbx, "/* Begin PBXFileReference section */",
              "/* Begin PBXFileReference section */\n"
              f'\t\t{ref} /* {filename} */ = {{isa = PBXFileReference; lastKnownFileType = {kind}; path = "../native/apple/projectm/{filename}"; sourceTree = SOURCE_ROOT; }};')
        patch(root, pbx, "\t\t\t\t33CC11132044BFA00003C045 /* MainFlutterWindow.swift in Sources */,",
              f"\t\t\t\t{source} /* {filename} in Sources */,\n"
              "\t\t\t\t33CC11132044BFA00003C045 /* MainFlutterWindow.swift in Sources */,")
    patch(root, pbx, 'OTHER_LDFLAGS = "$(inherited) $(OCF_APPLE_AUDIO_LDFLAGS)";',
          'OTHER_LDFLAGS = "$(inherited) $(OCF_APPLE_AUDIO_LDFLAGS) '
          '-L$(DERIVED_FILE_DIR)/ocf-mac-projectm -lprojectM-4 -framework CoreVideo -framework OpenGL -framework IOKit -framework IOSurface -lz";\n'
          '\t\t\t\tSWIFT_OBJC_BRIDGING_HEADER = "$(SRCROOT)/Runner/OcfMacProjectMProof-Bridging-Header.h";\n'
          '\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = "$(inherited) OCF_MAC_PROJECTM_PROOF";\n'
          '\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = "$(inherited) OCF_MAC_PROJECTM_PROOF=1";\n'
          '\t\t\t\tHEADER_SEARCH_PATHS = "$(inherited) $(DERIVED_FILE_DIR)/ocf-mac-projectm/include";\n'
          '\t\t\t\tCLANG_CXX_LANGUAGE_STANDARD = "c++17";', 3)
    patch(root, pbx, 'shellScript = "bash \\"$SRCROOT/../packaging/build-apple-audio.sh\\"";',
          'shellScript = "bash \\"$SRCROOT/../packaging/build-apple-audio.sh\\" && bash \\"$SRCROOT/../native/apple/projectm/build_mac_candidate.sh\\"";')
    (root / "macos/Runner/OcfMacProjectMProof-Bridging-Header.h").write_text(
        '#import "../../native/apple/projectm/OcfMacProjectMRenderer.h"\n')
    # Only the exact disposable candidate links passive PCM and measured
    # diagnostics; ordinary shipping builds are untouched.
    patch(root, "packaging/build-apple-audio.sh", "-DOCF_APPLE_STATIC_ENGINE=ON",
          "-DOCF_APPLE_STATIC_ENGINE=ON -DOCF_LABS_VISUAL_AUDIO=ON -DOCF_LABS_CONTINUOUS_ANALYSIS=ON")
    patch(root, "lib/labs_measured_stereo.dart",
          "    regularLinuxMeasuredAnalysisEnabled;",
          "    regularLinuxMeasuredAnalysisEnabled ||\n"
          "    (bool.fromEnvironment('OCF_MAC_PROJECTM_PROOF') &&\n"
          "     bool.fromEnvironment('OCF_MAC_PROJECTM_ANALYSIS_PROOF') &&\n"
          "     bool.fromEnvironment('OCF_EXPERIMENTAL_VISUAL_SOURCES') &&\n"
          "     bool.fromEnvironment('OCF_LABS_ORIGINAL_MOTION'));")
    # Use the existing actual playback view; native availability is necessary,
    # not sufficient, and must never admit another platform.
    visual = "lib/labs_projectm_session.dart"
    patch(root, visual, "const _renderer = MethodChannel",
          "const macProjectMProofEnabled = bool.fromEnvironment('OCF_MAC_PROJECTM_PROOF');\n"
          "bool macProjectMProofAvailable = false;\n"
          "Future<void> detectMacProjectMProof() async {\n"
          "  if (!macProjectMProofEnabled) return;\n"
          "  try {\n"
          "    macProjectMProofAvailable = await _renderer.invokeMethod<bool>('available')\n"
          "      .timeout(const Duration(seconds: 2)) == true;\n"
          "  } on Object { macProjectMProofAvailable = false; }\n"
          "}\nconst _renderer = MethodChannel")
    patch(root, visual, "  bool hasLinuxBackend = false,",
          "  bool hasLinuxBackend = false,\n  bool hasMacProofBackend = false,")
    patch(root, visual, "((enabled && isAndroid) || hasLinuxBackend)",
          "((enabled && isAndroid) || hasLinuxBackend || (macProjectMProofEnabled && hasMacProofBackend))")
    patch(root, "lib/main.dart", "Future<void> main() async {\n  WidgetsFlutterBinding.ensureInitialized();",
          "Future<void> main() async {\n  WidgetsFlutterBinding.ensureInitialized();\n"
          "  if (Platform.isMacOS) await detectMacProjectMProof();")
    patch(root, "lib/main.dart", "      hasLinuxBackend: Platform.isLinux && mainLinuxEyesOpen,",
          "      hasLinuxBackend: Platform.isLinux && mainLinuxEyesOpen,\n"
          "      hasMacProofBackend: Platform.isMacOS && macProjectMProofAvailable,")
    print("MAC_PROJECTM_DISPOSABLE_RUNNER_BOUND: native texture + ordinary playback PCM only")


if __name__ == "__main__":
    require(len(sys.argv) == 2, "usage: prepare_runner.py DISPOSABLE_APP_ROOT")
    prepare(Path(sys.argv[1]).resolve(strict=True))
