// Hosted review only: select the one actual production-identity OCF window.
import AppKit
import CoreGraphics
import Foundation
let running = NSRunningApplication.runningApplications(withBundleIdentifier: "org.ocfproject.ocf")
guard running.count == 1, let app = running.first, !app.isHidden else { exit(2) }
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
let matches = all.filter { row in
    (row[kCGWindowOwnerPID as String] as? Int32) == app.processIdentifier &&
    (row[kCGWindowLayer as String] as? Int) == 0 &&
    (row[kCGWindowAlpha as String] as? Double ?? 0) > 0 &&
    ((row[kCGWindowBounds as String] as? [String: Any])?["Width"] as? Double ?? 0) >= 1200
}
guard matches.count == 1, let id = matches.first?[kCGWindowNumber as String] as? Int else { exit(3) }
print(id)
