import Cocoa
import CoreGraphics

enum FrontmostContextReader {
    static func read(excluding ownPID: pid_t = ProcessInfo.processInfo.processIdentifier) -> SourceInfo {
        var app = NSWorkspace.shared.frontmostApplication
        if app?.processIdentifier == ownPID {
            app = NSWorkspace.shared.runningApplications.first {
                $0.activationPolicy == .regular
                    && $0.processIdentifier != ownPID
                    && $0.isActive
            }
        }

        var appName = app?.localizedName ?? ""
        var bundleId = app?.bundleIdentifier
        var windowTitle: String?

        if let list = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] {
            if let pid = app?.processIdentifier {
                for window in list {
                    guard let ownerPID = window[kCGWindowOwnerPID as String] as? pid_t,
                          ownerPID == pid,
                          let layer = window[kCGWindowLayer as String] as? Int,
                          layer == 0 else { continue }
                    if let name = window[kCGWindowName as String] as? String,
                       !name.trimmingCharacters(in: .whitespaces).isEmpty {
                        windowTitle = name
                        break
                    }
                }
            }

            if appName.isEmpty || appName == "Unknown" {
                let ignored = Set([
                    "Window Server",
                    "Dock",
                    "Control Center",
                    "Notification Center",
                    "PinPill"
                ])
                for window in list {
                    guard let ownerPID = window[kCGWindowOwnerPID as String] as? pid_t,
                          ownerPID != ownPID,
                          let layer = window[kCGWindowLayer as String] as? Int,
                          layer == 0,
                          let owner = window[kCGWindowOwnerName as String] as? String,
                          !ignored.contains(owner) else { continue }
                    appName = owner
                    if let name = window[kCGWindowName as String] as? String,
                       !name.trimmingCharacters(in: .whitespaces).isEmpty {
                        windowTitle = name
                    }
                    if let running = NSRunningApplication(processIdentifier: ownerPID) {
                        bundleId = running.bundleIdentifier
                    }
                    break
                }
            }
        }

        if appName.isEmpty {
            appName = "Unknown"
        }
        return SourceInfo(
            app: appName,
            bundleId: bundleId,
            windowTitle: windowTitle,
            url: nil
        )
    }
}
