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
