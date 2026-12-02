import AppKit
import CoreGraphics

struct TrackedWindow {
    let id: CGWindowID
    /// Scene coordinates: bottom-left origin of the overlay screen.
    let frame: CGRect
}

enum WindowTracker {
    /// Snow surfaces, front to back: normal app windows first, then desktop widgets (which sit just above the desktop icons).
    static func snapshot(screenFrame: CGRect, mainHeight: CGFloat) -> [TrackedWindow] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let desktopList = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        let me = getpid()
        let iconLevel = Int(CGWindowLevelForKey(.desktopIconWindow))
        var result: [TrackedWindow] = []
        var seen = Set<CGWindowID>()

        func add(_ info: [String: Any], allowFullWidth: Bool, requireLayer: (Int) -> Bool) {
            guard let layer = info[kCGWindowLayer as String] as? Int, requireLayer(layer),
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != me,
                  let id = info[kCGWindowNumber as String] as? CGWindowID, !seen.contains(id),
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let cg = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { return }
            if let alpha = info[kCGWindowAlpha as String] as? Double, alpha < 0.05 { return }
            if cg.width < 80 || cg.height < 50 { return }
            // Full-width app windows (a maximised browser or chat) must count, or snow from the windows behind them
            // shows through. Only system strips (Window Server, Dock) and full-screen desktop layers are skipped.
            let owner = info[kCGWindowOwnerName as String] as? String ?? ""
            if owner == "Window Server" || owner == "Dock" { return }
            if !allowFullWidth, cg.width > screenFrame.width * 0.9 { return }
            let cocoa = CGRect(x: cg.minX, y: mainHeight - cg.maxY, width: cg.width, height: cg.height)
            let local = cocoa.offsetBy(dx: -screenFrame.minX, dy: -screenFrame.minY)
            guard local.intersects(CGRect(origin: .zero, size: screenFrame.size)) else { return }
            seen.insert(id)
            result.append(TrackedWindow(id: id, frame: local))
        }

        for info in list { add(info, allowFullWidth: true) { $0 == 0 } }
        // Desktop widgets live a level or two above the desktop icons.
        for info in desktopList { add(info, allowFullWidth: false) { $0 > iconLevel && $0 <= iconLevel + 4 } }
        return result
    }
}

/// The Dock doesn't publish its bounds, so estimate them from its preferences and the running apps.
enum DockGeometry {
    static let surfaceID = CGWindowID(UInt32.max)

    static func frame(for screen: NSScreen) -> CGRect? {
        let height = screen.visibleFrame.minY - screen.frame.minY
        guard height > 20 else { return nil } // Hidden, or on the side.

        func pref(_ key: String) -> Any? { CFPreferencesCopyAppValue(key as CFString, "com.apple.dock" as CFString) }
        let tile = CGFloat((pref("tilesize") as? NSNumber)?.doubleValue ?? 64)
        let apps = (pref("persistent-apps") as? [[String: Any]]) ?? []
        let others = (pref("persistent-others") as? [Any])?.count ?? 0
        let pinned = Set(apps.compactMap { (($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String)?.lowercased() })
        let extraRunning = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.bundleIdentifier?.lowercased() != "com.apple.finder"
                && !pinned.contains($0.bundleIdentifier?.lowercased() ?? "")
        }.count
        let items = 1 + apps.count + extraRunning + others + 1 // Finder … apps … stacks … Trash
        let width = CGFloat(items) * (tile + 4.3) + 20 + 24
        let top = height - 5
        return CGRect(x: screen.frame.width / 2 - width / 2, y: top - 1, width: width, height: 1)
    }
}
