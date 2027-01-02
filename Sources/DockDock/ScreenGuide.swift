import ScreenCaptureKit
import SwiftUI

struct GuideWindow: Identifiable {
    let window: SCWindow
    var id: CGWindowID { window.windowID }
    var title: String {
        [window.owningApplication?.applicationName, window.title].compactMap { $0 }.filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
    static func available() async throws -> [Self] {
        guard CGPreflightScreenCaptureAccess() else {
            throw UtilityError.message(
                tr("Ekran Kaydı izni gerekiyor.", "Allow Screen Recording.", "Permite grabar la pantalla."))
        }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        return content.windows.compactMap { window in
            guard window.isOnScreen, window.windowLayer == 0, window.frame.width >= 100,
                window.frame.height >= 80, let app = window.owningApplication,
                app.processID != ProcessInfo.processInfo.processIdentifier
            else { return nil }
            return Self(window: window)
        }
    }
    func still() async throws -> Data {
        let config = SCStreamConfiguration()
        let size = window.frame.size
        let factor = min(1.5, 1280 / max(size.width, size.height))
        config.width = max(2, Int(size.width * factor))
        config.height = max(2, Int(size.height * factor))
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.capturesAudio = false
        let image = try await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: config)
        guard
            let jpeg = NSBitmapImageRep(cgImage: image).representation(
                using: .jpeg, properties: [.compressionFactor: 0.82])
        else { throw UtilityError.unavailable }
        return jpeg
    }
    private func absolute(_ point: CGPoint) -> CGPoint {
        let f = window.frame
        return CGPoint(x: f.minX + point.x * f.width, y: f.minY + point.y * f.height)
    }
    @MainActor func indicate(_ point: CGPoint) async throws {
        let location = absolute(point)
        guard let height = NSScreen.screens.first?.frame.height else { throw UtilityError.unavailable }
        let mark = NSPanel(
            contentRect: CGRect(x: location.x - 26, y: height - location.y - 26, width: 52, height: 52),
            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        mark.ignoresMouseEvents = true
        mark.level = .statusBar
        mark.isOpaque = false
        mark.backgroundColor = .clear
        mark.hasShadow = false
        mark.contentView = NSHostingView(
            rootView: Circle().strokeBorder(.cyan, lineWidth: 4).padding(5).shadow(color: .black, radius: 3))
        mark.orderFrontRegardless()
        defer {
            mark.orderOut(nil)
            mark.contentView = nil
        }
        try await Task.sleep(for: .seconds(2))
    }
    // Never translate model output to keystrokes. Require an identifiable
    // accessibility control in this window and a separate user click.
    @MainActor func target(at point: CGPoint) throws -> GuideTarget {
        guard AXIsProcessTrusted(), let pid = window.owningApplication?.processID else {
            throw UtilityError.message(
                tr(
                    "Erişilebilirlik izni gerekiyor.", "Accessibility access required.",
                    "Permite Accesibilidad."))
        }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        let p = absolute(point)
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(app, Float(p.x), Float(p.y), &element) == .success, let element
        else { throw UtilityError.unavailable }
        func value(_ item: AXUIElement, _ key: String) -> CFTypeRef? {
            var value: CFTypeRef?
            return AXUIElementCopyAttributeValue(item, key as CFString, &value) == .success ? value : nil
        }
        guard let owner = value(element, kAXWindowAttribute), CFGetTypeID(owner) == AXUIElementGetTypeID()
        else { throw UtilityError.unavailable }
        let parent = owner as! AXUIElement
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard let pos = value(parent, kAXPositionAttribute), CFGetTypeID(pos) == AXValueGetTypeID(),
            let dim = value(parent, kAXSizeAttribute), CFGetTypeID(dim) == AXValueGetTypeID(),
            AXValueGetValue(pos as! AXValue, .cgPoint, &origin),
            AXValueGetValue(dim as! AXValue, .cgSize, &size),
            CGRect(origin: origin, size: size) == window.frame,
            (window.title ?? "").isEmpty || value(parent, kAXTitleAttribute) as? String == window.title,
            let role = value(element, kAXRoleAttribute) as? String,
            [kAXButtonRole, kAXCheckBoxRole, kAXRadioButtonRole, kAXPopUpButtonRole, "AXLink"].contains(role),
            let name = [kAXTitleAttribute, kAXDescriptionAttribute].compactMap({
                value(element, $0) as? String
            }).first(where: { !$0.isEmpty })
        else { throw UtilityError.unavailable }
        return GuideTarget(element: element, label: name, point: point)
    }
    @MainActor func press(_ target: GuideTarget) async throws {
        guard let current = try await Self.available().first(where: { $0.id == id }),
            current.window.frame == window.frame,
            current.window.owningApplication?.processID == window.owningApplication?.processID
        else { throw UtilityError.unavailable }
        try Task.checkCancellation()
        let checked = try current.target(at: target.point)
        guard checked.label == target.label, CFEqual(checked.element, target.element),
            AXUIElementPerformAction(checked.element, kAXPressAction as CFString) == .success
        else { throw UtilityError.unavailable }
    }
}
struct GuideTarget {
    let element: AXUIElement
    let label: String
    let point: CGPoint
}
