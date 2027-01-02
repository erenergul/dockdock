import SwiftUI

struct DesktopButton: View {
    @ObservedObject private var desktop = DesktopWindows.shared
    let store: Store
    let size: CGFloat
    @State private var hovered = false

    private var title: String {
        desktop.canRestore
            ? tr("Pencereleri geri getir", "Restore windows", "Restaurar ventanas")
            : tr("Tüm pencereleri küçült", "Minimize all windows", "Minimizar todas las ventanas")
    }

    var body: some View {
        Button {
            store.peek.close()
            store.popover = nil
            Task { await desktop.toggle() }
        } label: {
            Capsule()
                .fill(
                    hovered || desktop.canRestore
                        ? store.config.active.theme.tint : store.config.active.theme.ink.opacity(0.75)
                )
                .frame(width: size * (hovered ? 0.76 : 0.59), height: hovered ? 6 : 4)
                .frame(width: size, height: 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(desktop.busy)
        .accessibilityLabel(title)
        .help(title)
        .onHover { hovered = $0 }
    }
}

@MainActor
final class DesktopWindows: ObservableObject {
    static let shared = DesktopWindows()
    @Published private(set) var busy = false
    @Published private(set) var canRestore = false

    private struct Change {
        let app: NSRunningApplication
        var windows: [AXUIElement] = []
        var hidden = false
    }
    private var changes: [Change] = []
    private var previous: NSRunningApplication?

    // The CG and AX frames below both use global, top-left coordinates.
    static func visible() -> [pid_t: [CGRect]] {
        let list =
            CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        return group(list)
    }

    nonisolated static func group(_ list: [[String: Any]]) -> [pid_t: [CGRect]] {
        var result: [pid_t: [CGRect]] = [:]
        for info in list {
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                info[kCGWindowLayer as String] as? Int == 0,
                (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                let rect = CGRect(dictionaryRepresentation: bounds),
                rect.width >= 90, rect.height >= 60
            else { continue }
            result[pid, default: []].append(rect)
        }
        return result
    }

    private static func frame(_ window: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard let point = AppIconClick.attribute(window, kAXPositionAttribute),
            CFGetTypeID(point) == AXValueGetTypeID(),
            AXValueGetValue(point as! AXValue, .cgPoint, &origin),
            let extent = AppIconClick.attribute(window, kAXSizeAttribute),
            CFGetTypeID(extent) == AXValueGetTypeID(),
            AXValueGetValue(extent as! AXValue, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    nonisolated static func matches(_ frame: CGRect, _ visible: CGRect) -> Bool {
        abs(frame.minX - visible.minX) <= 2 && abs(frame.minY - visible.minY) <= 2
            && abs(frame.width - visible.width) <= 2 && abs(frame.height - visible.height) <= 2
    }

    // Selecting an app while the desktop is clear restores only its own windows.
    func restoreApp(_ app: NSRunningApplication) -> Bool {
        guard !busy, let index = changes.firstIndex(where: { $0.app == app && !$0.app.isTerminated })
        else { return false }
        let change = changes.remove(at: index)
        canRestore = !changes.isEmpty || !editors.isEmpty
        var restored = false
        if change.hidden && app.isHidden {
            app.unhide()
            restored = true
        }
        for window in change.windows where AppIconClick.restore(window) { restored = true }
        if restored { app.activate() }
        return restored
    }

    func toggle() async {
        guard !busy else { return }
        busy = true
        defer {
            canRestore = !changes.isEmpty || !editors.isEmpty
            busy = false
        }
        if !changes.isEmpty || !editors.isEmpty {
            for change in changes.reversed() where !change.app.isTerminated {
                if change.hidden { change.app.unhide() }
                for window in change.windows {
                    _ = AppIconClick.restore(window)
                    await Task.yield()
                }
            }
            for window in editors { window.orderFront(nil) }
            editors.removeAll()
            if let previous, !previous.isTerminated, !previous.isHidden { previous.activate() }
            previous = nil
            changes.removeAll()
            return
        }
        let visible = Self.visible()
        let trusted = AXIsProcessTrusted()
        previous = NSWorkspace.shared.frontmostApplication
        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            guard app.activationPolicy == .regular, !app.isHidden, !app.isTerminated,
                pid != ProcessInfo.processInfo.processIdentifier, let frames = visible[pid]
            else { continue }
            var change = Change(app: app)
            if trusted {
                let owner = AXUIElementCreateApplication(pid)
                AXUIElementSetMessagingTimeout(owner, 0.15)
                let windows = AppIconClick.attribute(owner, kAXWindowsAttribute) as? [AXUIElement] ?? []
                for window in windows {
                    AXUIElementSetMessagingTimeout(window, 0.15)
                    guard let frame = Self.frame(window), frames.contains(where: { Self.matches(frame, $0) }),
                        AppIconClick.minimize(window)
                    else { continue }
                    change.windows.append(window)
                    await Task.yield()
                }
            }
            if change.windows.count < frames.count {
                change.hidden = AppIconClick.hide(app)
            }
            if change.hidden || !change.windows.isEmpty { changes.append(change) }
            await Task.yield()
        }
        if changes.contains(where: { !$0.hidden && !$0.windows.isEmpty }) {
            try? await Task.sleep(for: .milliseconds(460))
            let remaining = Self.visible()
            for i in changes.indices {
                let app = changes[i].app
                guard !changes[i].hidden, !app.isTerminated, !app.isHidden,
                    let frames = remaining[app.processIdentifier],
                    changes[i].windows.contains(where: { window in
                        guard AppIconClick.attribute(window, kAXMinimizedAttribute) as? Bool != true,
                            let frame = Self.frame(window)
                        else { return false }
                        return frames.contains { Self.matches(frame, $0) }
                    })
                else { continue }
                changes[i].hidden = AppIconClick.hide(app)
            }
        }
        // Keep the DockDock panel available while dismissing its own settings window.
        for window in NSApp.windows
        where window.isVisible && window.styleMask.contains(.titled)
            && !(window is NSPanel) && window.attachedSheet == nil
        {
            window.orderOut(nil)
            editors.append(window)
        }
    }
    private var editors: [NSWindow] = []
}
