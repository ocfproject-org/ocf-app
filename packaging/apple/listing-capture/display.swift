// Actual ephemeral hosted Mac only; mode change enlarges the real compositor.
// No synthetic display or scaling of screenshot pixels.
import AppKit
import CoreGraphics
import Foundation
let screen = CGMainDisplayID()
if let current = CGDisplayCopyDisplayMode(screen) {
    print("Actual hosted display: \(current.width)x\(current.height) points, \(current.pixelWidth)x\(current.pixelHeight) pixels")
    if current.width < 1500 || current.height < 1000 {
        let modes = CGDisplayCopyAllDisplayModes(screen, nil) as? [CGDisplayMode] ?? []
        let candidates = modes.filter { $0.width >= 1500 && $0.height >= 1000 }
            .sorted { ($0.width * $0.height, $0.pixelWidth * $0.pixelHeight) < ($1.width * $1.height, $1.pixelWidth * $1.pixelHeight) }
        if let mode = candidates.first {
            let outcome = CGDisplaySetDisplayMode(screen, mode, nil)
            print("Requested actual native display mode \(mode.width)x\(mode.height), result \(outcome.rawValue)")
        } else {
            print("No larger native display mode available; the actual native window size gate still applies.")
        }
    }
} else {
    print("No CG display mode available; native window compositor required and capture will fail if unavailable.")
}

// Apple's CGDisplaySetDisplayMode restores the previous mode when this process
// exits. Keep the exact real mode active only for the isolated capture job.
Thread.sleep(forTimeInterval: 1.0)
guard CommandLine.arguments.count == 2, let actual = CGDisplayCopyDisplayMode(screen) else { exit(2) }
let ready = URL(fileURLWithPath: CommandLine.arguments[1])
let visible = NSScreen.main?.visibleFrame ?? .zero
let info = "Actual usable frame: \(visible.width)x\(visible.height) points\nActual active display: \(actual.width)x\(actual.height) points, \(actual.pixelWidth)x\(actual.pixelHeight) pixels\n"
// The system menu and Dock reduce usable space; never use a clipped window.
guard visible.width >= 1280, visible.height >= 800 else { fputs(info, stderr); exit(3) }
try info.write(to: ready, atomically: true, encoding: .utf8)
// The shell trap terminates this helper as soon as screenshot work ends.
Thread.sleep(forTimeInterval: 3000)
