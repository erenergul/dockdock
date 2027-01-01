import SwiftUI

enum WindowAction: CaseIterable {
    case minimize, left, right, maximize, center
    var label: String {
        switch self {
        case .minimize: tr("Simge durumuna küçült", "Minimize", "Minimizar")
        case .left: tr("Sol yarı", "Left half", "Mitad izquierda")
        case .right: tr("Sağ yarı", "Right half", "Mitad derecha")
        case .maximize: tr("Ekrana sığdır", "Fill screen", "Ajustar a la pantalla")
        case .center: tr("Ortala", "Center", "Centrar")
        }
    }
    func frame(in area: CGRect, current: CGRect) -> CGRect {
        switch self {
        case .left: return area.divided(atDistance: floor(area.width / 2), from: .minXEdge).slice
        case .right: return area.divided(atDistance: floor(area.width / 2), from: .minXEdge).remainder
        case .maximize: return area
        case .center:
            let w = min(area.width, current.width)
            let h = min(area.height, current.height)
            return CGRect(x: area.midX - w / 2, y: area.midY - h / 2, width: w, height: h)
        case .minimize: return current
        }
    }
    @MainActor func apply(_ window: AXUIElement, frame: CGRect) -> Bool {
        if self == .minimize {
            return AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
                == .success
        }
        guard let height = NSScreen.screens.first?.frame.height else { return false }
        let areas = NSScreen.screens.map { screen in
            let r = screen.visibleFrame
            return CGRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height)
        }
        func overlap(_ rect: CGRect) -> CGFloat {
            let shared = rect.intersection(frame)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        guard let area = areas.max(by: { overlap($0) < overlap($1) }), overlap(area) > 0 else { return false }
        let target = self.frame(in: area, current: frame)
        var size = target.size
        var origin = target.origin
        guard let dim = AXValueCreate(.cgSize, &size), let pos = AXValueCreate(.cgPoint, &origin) else {
            return false
        }
        if target.size != frame.size
            && AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, dim) != .success
        {
            return false
        }
        return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, pos) == .success
    }
}
struct WindowCommands: View {
    let card: WindowCard
    let app: NSRunningApplication
    let close: () -> Void
    var body: some View {
        if AXIsProcessTrusted() {
            ForEach(WindowAction.allCases, id: \.self) { action in
                Button(action.label) {
                    close()
                    if !PeekCards.perform(action, card: card, in: app) { NSSound.beep() }
                }
            }
        } else {
            Button(
                tr(
                    "Pencere işlemleri için Erişilebilirlik…", "Enable Accessibility for window actions…",
                    "Permitir Accesibilidad para gestionar ventanas…")
            ) {
                close()
                NSWorkspace.shared.open(
                    URL(
                        string:
                            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            }
        }
    }
}

extension Store {
    func clickIcon(_ pin: Pin, tile: CGRect? = nil) {
        popover = nil
        if pin.isApp, config.togglesActiveWindow, let app = WindowPeek.runningApp(for: pin.url),
            AppIconClick.toggle(app, trace: { MinimizeTrace(app: app, tile: tile, store: self) })
        {
            return
        }
        open(pin)
    }
}

@MainActor
enum AppIconClick {
    // All displays share the same last window. Never unminimize unrelated windows.
    private static var minimized: [pid_t: AXUIElement] = [:]

    static func toggle(_ app: NSRunningApplication, trace: () -> MinimizeTrace? = { nil }) -> Bool {
        guard !app.isTerminated else { return false }
        let pid = app.processIdentifier
        let trusted = AXIsProcessTrusted()
        if let window = minimized.removeValue(forKey: pid), trusted,
            attribute(window, kAXMinimizedAttribute) as? Bool == true,
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                == .success
        {
            if app.isHidden { app.unhide() }
            app.activate()
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
            return true
        }
        guard app.isActive, !app.isHidden else { return false }
        let effect = trace()
        guard lower(app) else { return false }
        effect?.play()
        return true
    }

    static func lower(_ app: NSRunningApplication) -> Bool {
        let pid = app.processIdentifier
        if AXIsProcessTrusted() {
            let owner = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(owner, 0.15)
            if let value = attribute(owner, kAXFocusedWindowAttribute)
                ?? attribute(owner, kAXMainWindowAttribute),
                CFGetTypeID(value) == AXUIElementGetTypeID()
            {
                let window = value as! AXUIElement
                AXUIElementSetMessagingTimeout(window, 0.2)
                if attribute(window, kAXMinimizedAttribute) as? Bool == true { return false }
                if WindowAction.minimize.apply(window, frame: .zero) {
                    minimized[pid] = window
                    return true
                }
            }
        }
        // Reopen an app with no visible window instead of hiding it (e.g. Finder).
        guard NSScreen.screens.contains(where: { Obstruction.overlaps($0.frame, pid: pid) }) else {
            return false
        }
        // Hide can complete asynchronously even if AppKit initially returns false.
        // Consume this click so the launcher doesn't immediately reopen the app.
        app.hide()
        return true
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    static func forget(_ app: NSRunningApplication) {
        minimized[app.processIdentifier] = nil
    }
}
