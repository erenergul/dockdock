import AppKit

enum VisibilityRule: CaseIterable {
    case always, overlap, automatic
    var label: String {
        switch self {
        case .always: tr("Hep göster", "Always show", "Siempre visible")
        case .overlap: tr("Çakışınca gizle", "Dodge windows", "Evitar ventanas")
        case .automatic: tr("Otomatik gizle", "Auto-hide", "Ocultar automáticamente")
        }
    }
}

extension Configuration {
    var hidesInFullScreen: Bool { hideFullScreen != false }
    var togglesActiveWindow: Bool { hideFrontOnClick != false }
    var dockBehavior: NSWindow.CollectionBehavior {
        hidesInFullScreen
            ? [.canJoinAllSpaces, .fullScreenNone, .ignoresCycle]
            : [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }
    var visibility: VisibilityRule {
        get { intelligentHide == true ? .overlap : (autoHide ? .automatic : .always) }
        set {
            autoHide = newValue == .automatic
            intelligentHide = newValue == .overlap
        }
    }
}

enum Obstruction {
    // Full-screen windows may leave only the camera strip uncovered. A zoomed
    // desktop window stops at the menu bar or system Dock instead.
    static func fillsDisplay(_ bounds: CGRect, screen: CGRect, inset: CGFloat, primaryHeight: CGFloat) -> Bool
    {
        let top = primaryHeight - screen.maxY
        let bottom = primaryHeight - screen.minY
        return abs(bounds.minX - screen.minX) < 1 && abs(bounds.maxX - screen.maxX) < 1
            && abs(bounds.maxY - bottom) < 1
            && (abs(bounds.minY - top) < 1 || abs(bounds.minY - top - inset) < 1)
    }

    @MainActor static func fullScreenDisplays() -> [CGRect] {
        let screens = NSScreen.screens
        guard let height = screens.first?.frame.height,
            let windows = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]]
        else { return [] }
        return screens.compactMap { screen in
            let frame = screen.frame
            let inset = screen.safeAreaInsets.top
            let full = windows.contains { item in
                guard item[kCGWindowLayer as String] as? Int == 0,
                    let pid = item[kCGWindowOwnerPID as String] as? pid_t,
                    pid != ProcessInfo.processInfo.processIdentifier,
                    (item[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                    let dictionary = item[kCGWindowBounds as String] as? NSDictionary,
                    let bounds = CGRect(dictionaryRepresentation: dictionary),
                    fillsDisplay(bounds, screen: frame, inset: inset, primaryHeight: height)
                else { return false }
                return NSRunningApplication(processIdentifier: pid)?.activationPolicy == .regular
            }
            return full ? frame : nil
        }
    }

    static func intersects(_ bounds: CGRect, dock: CGRect, primaryHeight: CGFloat) -> Bool {
        // Window Server coordinates start at the top left of the primary display.
        let appKit = CGRect(
            x: bounds.minX, y: primaryHeight - bounds.maxY, width: bounds.width, height: bounds.height)
        let common = appKit.intersection(dock)
        return !common.isNull && common.width > 2 && common.height > 2
    }

    @MainActor static func frontmostOverlaps(_ dock: CGRect) -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication,
            app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return false }
        return overlaps(dock, pid: app.processIdentifier)
    }

    @MainActor static func overlaps(_ dock: CGRect, pid: pid_t) -> Bool {
        guard let height = NSScreen.screens.first?.frame.height,
            let windows = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]]
        else { return false }
        return windows.contains { item in
            guard item[kCGWindowOwnerPID as String] as? Int32 == pid,
                item[kCGWindowLayer as String] as? Int == 0,
                (item[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                let dictionary = item[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: dictionary),
                bounds.width >= 90, bounds.height >= 60
            else { return false }
            return intersects(bounds, dock: dock, primaryHeight: height)
        }
    }

    static func zone(for dock: CGRect, within screen: CGRect, edge: Edge, hidden: Bool) -> CGRect {
        let extra: CGFloat = hidden ? 0 : 8
        let padded = dock.insetBy(dx: -extra, dy: -extra)
        switch edge {
        case .bottom:
            let y = hidden ? min(screen.maxY, screen.minY + 6) : padded.maxY
            return CGRect(x: padded.minX, y: screen.minY, width: padded.width, height: y - screen.minY)
        case .left:
            let x = hidden ? min(screen.minX + 6, screen.maxX) : padded.maxX
            return CGRect(x: screen.minX, y: padded.minY, width: x - screen.minX, height: padded.height)
        case .right:
            let x = hidden ? max(screen.maxX - 6, screen.minX) : padded.minX
            return CGRect(x: x, y: padded.minY, width: screen.maxX - x, height: padded.height)
        }
    }
}
