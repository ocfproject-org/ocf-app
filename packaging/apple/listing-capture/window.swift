// Hosted review only: select the one actual production-identity OCF window.
import AppKit
import CoreGraphics
import Foundation
let running = NSRunningApplication.runningApplications(withBundleIdentifier: "org.ocfproject.ocf")
guard running.count == 1, let app = running.first else {
    fputs("OCF running application count: \(running.count)\n", stderr); exit(2)
}
if app.isHidden { app.unhide() }
app.activate(options: [])
Thread.sleep(forTimeInterval: 0.25)
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
let owned = all.filter { row in
    (row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == app.processIdentifier
}
let candidates = owned.filter { row in
    guard let bounds = row[kCGWindowBounds as String] as? [String: Any],
          let width = bounds["Width"] as? NSNumber, let height = bounds["Height"] as? NSNumber else { return false }
    return (row[kCGWindowLayer as String] as? NSNumber)?.intValue == 0 && width.doubleValue >= 300 && height.doubleValue >= 300
}
guard candidates.count == 1, let id = (candidates.first?[kCGWindowNumber as String] as? NSNumber)?.intValue else {
    for row in owned {
        if let b = row[kCGWindowBounds as String] as? [String: Any] {
            fputs("OCF-owned native window bounds width=\(b["Width"] ?? "?") height=\(b["Height"] ?? "?") layer=\(row[kCGWindowLayer as String] ?? "?")\n", stderr)
        }
    }
    fputs("OCF-owned visible window count: \(owned.count); candidate count: \(candidates.count)\n", stderr)
    exit(3)
}
if let bounds = candidates.first?[kCGWindowBounds as String] as? [String: Any] {
    fputs("Actual OCF window bounds width=\(bounds["Width"] ?? "?") height=\(bounds["Height"] ?? "?")\n", stderr)
}
print(id)
