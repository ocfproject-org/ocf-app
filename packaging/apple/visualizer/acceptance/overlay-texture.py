# SPDX-License-Identifier: Apache-2.0
"""Instrument only the disposable runner copy and only when compiled for QA."""
from pathlib import Path

path = Path("macos/Runner/MainFlutterWindow.swift")
text = path.read_text(encoding="utf-8").replace(
    "  private var current: CVPixelBuffer?\n",
    """  private var current: CVPixelBuffer?
#if OCF_MACOS_EYES_OPEN_ACCEPTANCE
  private var probeCopies = 0
  private var probeHashes: [String] = []

  func acceptanceFrames() -> [String: Any] {
    pixels.lock()
    defer { pixels.unlock() }
    return ["copies": probeCopies, "hashes": probeHashes]
  }
#endif
""",
    1,
)
marker = "    return current.map { Unmanaged.passRetained($0) }"
assert text.count(marker) == 1
text = text.replace(marker, """#if OCF_MACOS_EYES_OPEN_ACCEPTANCE
    // Observe the actual frame delivered when Flutter asks the registered texture.
    if let frame = current, CVPixelBufferLockBaseAddress(frame, .readOnly) == kCVReturnSuccess {
      defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
      if let ptr = CVPixelBufferGetBaseAddress(frame)?.assumingMemoryBound(to: UInt8.self) {
        let length = CVPixelBufferGetDataSize(frame)
        var hash: UInt64 = 14695981039346656037
        for i in stride(from: 0, to: length, by: 1031) {
          hash = (hash ^ UInt64(ptr[i])) &* 1099511628211
        }
        probeCopies += 1
        let hex = String(hash, radix: 16)
        if hex != probeHashes.last {
          probeHashes.append(hex)
          if probeHashes.count > 16 { probeHashes.removeFirst() }
        }
      }
    }
#endif
""" + marker)
marker = '    if call.method == "open" {'
assert text.count(marker) == 1
text = text.replace(marker, """#if OCF_MACOS_EYES_OPEN_ACCEPTANCE
    if call.method == "acceptanceFrames" {
      result(worker?.surface.acceptanceFrames())
      return
    }
#endif
""" + marker)
# Expose only a lock-protected read, never a separate renderer/control endpoint.
marker = "final class EyesOpenMacSurface {\n"
assert text.count(marker) == 1
text = text.replace(marker, marker + """#if OCF_MACOS_EYES_OPEN_ACCEPTANCE
  func acceptanceFrames() -> [String: Any] { texture.acceptanceFrames() }
#endif
""")
assert "private let texture: EyesOpenMacTexture" in text
path.write_text(text, encoding="utf-8")

# Several production catch blocks intentionally keep ordinary audio playing
# and do not print errors. Add bounded, sanitized phase evidence to QA only.
def span(file, start, end, old, new):
    path = Path("lib") / file
    text = path.read_text(encoding="utf-8")
    a = text.index(start)
    b = text.index(end, a + len(start))
    section = text[a:b]
    assert section.count(old) == 1, (file, old)
    path.write_text(text[:a] + section.replace(old, new) + text[b:], encoding="utf-8")


span("labs_projectm_session.dart", "Future<void> _open()", "Future<void> _closeTexture",
     "    } catch (_) {", """    } catch (error) {
      print('OCF_MAC_ACCEPTANCE open_failure type=${error.runtimeType} '
          'nativeOpen=${id != null} blockedGallery=${!_galleryAvailable}');""")
span("labs_projectm_session.dart", "Future<void> _open()", "Future<void> _closeTexture",
     "      _audio = widget.openAudio();", """      print('OCF_MAC_ACCEPTANCE native_registered gallery=$_galleryAvailable');
      _audio = widget.openAudio();""")
span("labs_projectm_session.dart", "Future<void> _startOriginals(", "Future<bool> _selectPack",
     "    _originalSetupFailed = !selected;", """    _originalSetupFailed = !selected;
    print('OCF_MAC_ACCEPTANCE setup_complete catalog=${pack?.names.length ?? 0} '
        'selected=$selected');""")
span("macos_original_gallery_backend.dart", "Future<void> _download()", "Future<Object?> invoke",
     "    } on FormatException {", """    } on FormatException catch (error) {
      const safe = {
        'Unexpected Original archive response',
        'Original archive SHA-256/size mismatch',
        'Invalid Original archive directory bounds',
        'Invalid Original asset entry',
        'Incomplete Original archive',
      };
      final label = safe.contains(error.message) ? error.message : 'other_format';
      print('OCF_MAC_ACCEPTANCE download_failure format=$label bytes=$_progress');""")
span("macos_original_gallery_backend.dart", "Future<void> _download()", "Future<Object?> invoke",
     "    } on Object {", """    } on Object catch (error) {
      final code = error is SocketException ? error.osError?.errorCode : null;
      print('OCF_MAC_ACCEPTANCE download_failure type=${error.runtimeType} '
          'errno=$code bytes=$_progress');""")
span("macos_original_pack_store.dart", "final request = await client.getUrl(uri)", "final input = _BoundedBytes",
     "        if (response.statusCode", """        print('OCF_MAC_ACCEPTANCE archive_response status=${response.statusCode} '
            'length=${response.contentLength} expected=${source.bytes}');
        if (response.statusCode""")

# A verified catalog can still fail to activate its first random preset.
# Report only its index in the pinned catalog and the stage of rejection.
span("labs_projectm_session.dart", "Future<bool> _selectPack", "Future<void> _showFullScreen",
     "    _presetBusy = true;", """    final probeIndex = _packNames.indexOf(name);
    print('OCF_MAC_ACCEPTANCE preset_attempt index=$probeIndex');
    _presetBusy = true;""")
span("labs_projectm_session.dart", "Future<bool> _selectPack", "Future<void> _showFullScreen",
     "        return false;\n      }\n      final accepted", """        print('OCF_MAC_ACCEPTANCE preset_verification_rejected index=$probeIndex '
            'active=${mounted && _texture == id}');
        return false;
      }
      final accepted""")
span("labs_projectm_session.dart", "Future<bool> _selectPack", "Future<void> _showFullScreen",
     "      if (accepted != true || !mounted || _texture != id) return false;",
     """      if (accepted != true || !mounted || _texture != id) {
        print('OCF_MAC_ACCEPTANCE preset_native_rejected index=$probeIndex '
            'accepted=$accepted active=${mounted && _texture == id}');
        return false;
      }""")
span("labs_projectm_session.dart", "Future<bool> _selectPack", "Future<void> _showFullScreen",
     "    } catch (_) {", """    } catch (error) {
      print('OCF_MAC_ACCEPTANCE preset_exception index=$probeIndex type=${error.runtimeType}');""")

# Reproduce the exact fresh-install rejection from run 50592631593 rather
# than hoping the shuffled deck picks index 337 again. Keep cold reopen random.
span("labs_projectm_session.dart", "Future<void> _startOriginals(", "Future<bool> _selectPack",
     "      final first = _packDeck.removeLast();", """      final shuffledFirst = _packDeck.removeLast();
      final first = pack.last == null && _packNames.length == 552
          ? _packNames[337]
          : shuffledFirst;""")

path = Path("native/apple_cgl_projectm.cpp")
text = path.read_text(encoding="utf-8")
a = text.index("  bool original(")
b = text.index(" private:", a)
section = text[a:b]
for original, instrumented in [
    ("    if (!preset || !textureDirectory || !ocf::apple::originalPaths(preset, textureDirectory)) return false;", """    if (!preset || !textureDirectory || !ocf::apple::originalPaths(preset, textureDirectory)) {
      std::fprintf(stderr, "OCF_MAC_ACCEPTANCE native_path_rejected\\n");
      return false;
    }"""),
    ("    const bool success = !rejected_ && glGetError() == GL_NO_ERROR;", """    // Preserve production error evaluation order, including the short circuit.
    unsigned loadError = 0;
    const bool success = !rejected_ && (loadError = glGetError()) == GL_NO_ERROR;
    std::fprintf(stderr, "OCF_MAC_ACCEPTANCE native_original_load rejected=%u gl=0x%x\\n",
                 static_cast<unsigned>(rejected_), loadError);"""),
    ("    return !rejected_ && glGetError() == GL_NO_ERROR;", """    unsigned frameError = 0;
    const bool ok = !rejected_ && (frameError = glGetError()) == GL_NO_ERROR;
    if (!ok) {
      std::fprintf(stderr, "OCF_MAC_ACCEPTANCE native_frame_failed rejected=%u gl=0x%x\\n",
                   static_cast<unsigned>(rejected_), frameError);
    }
    return ok;"""),
]:
    assert section.count(original) == 1, original
    section = section.replace(original, instrumented)
assert "#include <cstdio>" in text
path.write_text(text[:a] + section + text[b:], encoding="utf-8")
