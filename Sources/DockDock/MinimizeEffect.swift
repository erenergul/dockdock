import SwiftUI

enum MinimizeEffect: String, Codable, CaseIterable {
    case system, scale, funnel

    var label: String {
        switch self {
        case .system: tr("macOS", "macOS", "macOS")
        case .scale: tr("Ölçek", "Scale", "Escala")
        case .funnel: tr("Huni", "Funnel", "Embudo")
        }
    }

    // Work in AppKit coordinates. A strip nearest the Dock reaches the target first.
    func point(_ unit: CGPoint, from source: CGRect, to target: CGRect, edge: Edge, progress: CGFloat)
        -> CGPoint
    {
        let t = min(1, max(0, progress))
        let near: CGFloat
        switch edge {
        case .bottom: near = 1 - unit.y
        case .left: near = 1 - unit.x
        case .right: near = unit.x
        }
        let curve = near * near * (3 - 2 * near)
        let bend = self == .funnel ? (curve - 0.5) * 1.9 * t * (1 - t) : 0
        let p = t + bend
        let progressX = edge == .bottom ? p : t
        let progressY = edge == .bottom ? t : p
        func mix(_ a: CGFloat, _ b: CGFloat, _ f: CGFloat) -> CGFloat { a + (b - a) * f }
        return CGPoint(
            x: mix(source.minX + source.width * unit.x, target.minX + target.width * unit.x, progressX),
            y: mix(source.minY + source.height * unit.y, target.minY + target.height * unit.y, progressY))
    }

    func outline(from source: CGRect, to target: CGRect, edge: Edge, progress: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let corners = [CGPoint.zero, CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]
        for (index, corner) in corners.enumerated() {
            let end = corners[(index + 1) % 4]
            for step in 0..<16 {
                let t = CGFloat(step) / 16
                let unit = CGPoint(x: corner.x + t * (end.x - corner.x), y: corner.y + t * (end.y - corner.y))
                let v = point(unit, from: source, to: target, edge: edge, progress: progress)
                if index == 0 && step == 0 { path.move(to: v) } else { path.addLine(to: v) }
            }
        }
        path.closeSubpath()
        return path
    }
}

struct MinimizePicker: View {
    @ObservedObject var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker(
                tr("Küçültme efekti", "Minimize effect", "Efecto al minimizar"),
                selection: Binding(
                    get: { store.config.minimizeEffect ?? .system },
                    set: { store.config.minimizeEffect = $0 })
            ) {
                ForEach(MinimizeEffect.allCases, id: \.self) { Text($0.label).tag($0) }
            }.pickerStyle(.segmented)
            if (store.config.minimizeEffect ?? .system) != .system {
                Text(
                    tr(
                        "Pencere çerçevesi simgeye doğru küçülür. Ekran görüntüsü alınmaz.",
                        "The outline shrinks into the icon. No screenshot is taken.",
                        "El contorno se reduce hacia el icono sin capturar la pantalla.")
                )
                .font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

@MainActor
struct MinimizeTrace {
    let effect: MinimizeEffect
    let source: CGRect
    let target: CGRect
    let edge: Edge
    let color: NSColor

    init?(app: NSRunningApplication, tile: CGRect?, store: Store) {
        guard let effect = store.config.minimizeEffect, effect != .system,
            !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
            let tile, let dock = store.panelFrame?(),
            let target = TileBounds.screenRect(tile, dock: dock),
            let screen = NSScreen.screens.first(where: { $0.frame.intersects(target) }),
            let height = NSScreen.screens.first?.frame.height,
            let list = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]]
        else { return nil }
        // Ignore other displays rather than drawing across unrelated desktops.
        for info in list where info[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier {
            guard info[kCGWindowLayer as String] as? Int == 0,
                (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                let rect = CGRect(dictionaryRepresentation: bounds), rect.width >= 90, rect.height >= 60
            else { continue }
            let visible = CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
                .intersection(screen.frame)
            guard visible.width >= 90, visible.height >= 60 else { return nil }
            source = visible
            self.effect = effect
            self.target = target
            edge = store.config.edge
            color = NSColor(store.config.active.theme.tint)
            return
        }
        return nil
    }

    func play() {
        let bounds = source.union(target).insetBy(dx: -3, dy: -3).integral
        let panel = NSPanel(
            contentRect: bounds, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.isOpaque = false
        panel.hasShadow = false
        panel.backgroundColor = .clear
        panel.level = .floating
        panel.animationBehavior = .none
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.transient, .ignoresCycle]
        let canvas = NSView(frame: CGRect(origin: .zero, size: bounds.size))
        canvas.wantsLayer = true
        panel.contentView = canvas
        let glass = CAShapeLayer()
        glass.frame = canvas.bounds
        glass.lineJoin = .round
        glass.strokeColor = color.withAlphaComponent(0.85).cgColor
        glass.fillColor = color.withAlphaComponent(0.13).cgColor
        glass.lineWidth = 2
        let a = source.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
        let b = target.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
        let motion = CAKeyframeAnimation(keyPath: "path")
        motion.values = (0...40).map {
            effect.outline(from: a, to: b, edge: edge, progress: CGFloat($0) / 40)
        }
        motion.timingFunction = CAMediaTimingFunction(controlPoints: 0.26, 0.04, 0.25, 1)
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, 1, 0.95, 0]
        fade.keyTimes = [0, 0.1, 0.74, 1]
        let group = CAAnimationGroup()
        group.duration = effect == .scale ? 0.25 : 0.34
        motion.duration = group.duration
        fade.duration = group.duration
        group.animations = [motion, fade]
        canvas.layer?.addSublayer(glass)
        panel.orderFrontRegardless()
        glass.add(group, forKey: "minimize")
        DispatchQueue.main.asyncAfter(deadline: .now() + group.duration + 0.05) {
            panel.orderOut(nil)
            panel.contentView = nil
        }
    }
}
