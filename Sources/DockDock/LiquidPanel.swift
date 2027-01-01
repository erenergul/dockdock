import SwiftUI

/// Distances along the dock, in SwiftUI's top-left coordinate system.
struct PanelJoin: Equatable {
    var start: CGFloat = 0
    var length: CGFloat = 0
    var dockLength: CGFloat = 0
    var inset: CGFloat = 0

    init() {}

    init(frame: CGRect, dock: CGRect, edge: Edge) {
        start = edge == .bottom ? frame.minX - dock.minX : dock.maxY - frame.maxY
        length = edge == .bottom ? frame.width : frame.height
        dockLength = edge == .bottom ? dock.width : dock.height
        let thickness = edge == .bottom ? dock.height : dock.width
        inset = min(dockLength / 4, max(0, (thickness - 18) * 0.4))
    }

    // A wide preview may overhang a short dock. Keep its feet on the flat part of the rim.
    func contact(_ width: CGFloat) -> ClosedRange<CGFloat> {
        guard dockLength > 0 else { return 0...width }
        let lo = max(0, inset - start)
        let hi = min(width, dockLength - inset - start)
        return hi > lo ? lo...hi : 0...width
    }
}

/// One open contour runs from the dock to the crest and back. The fill
/// implicitly closes the base, so a stroke never cuts across the join.
struct LiquidContour: Shape {
    let phase: Double
    let edge: Edge
    let pivot: CGFloat
    let sourceSpan: CGFloat
    let miniature: Bool
    var join = PanelJoin()
    static let clearance: CGFloat = 16

    static func ease(_ t: Double, _ start: Double, _ end: Double) -> Double {
        let x = min(1, max(0, (t - start) / (end - start)))
        return x * x * (3 - 2 * x)
    }

    /// Rise from the source, rebound once, then settle within the transparent margin.
    static func travel(_ t: Double, depth: CGFloat, clearance: CGFloat) -> CGFloat {
        let progress = ease(t, 0, 0.59)
        let rebound = sin(.pi * ease(t, 0.42, 0.94)) * min(clearance * 0.8, depth * 0.035)
        return depth * progress + rebound
    }

    private var spread: CGFloat { Self.ease(phase, 0.13, 0.435) }

    func footprint(length: CGFloat) -> ClosedRange<CGFloat> {
        let bounds = join.contact(length)
        let span = min(
            bounds.upperBound - bounds.lowerBound,
            min(length * 0.86, max(length * 0.08, sourceSpan)))
        let center = min(
            bounds.upperBound - span / 2,
            max(bounds.lowerBound + span / 2, pivot * length))
        let left = bounds.lowerBound + max(0, center - span / 2 - bounds.lowerBound) * (1 - spread)
        let right = bounds.upperBound - max(0, bounds.upperBound - center - span / 2) * (1 - spread)
        return left...max(left, right)
    }

    func path(in rect: CGRect) -> Path {
        guard phase > 0, rect.width > 0, rect.height > 0 else { return Path() }
        let w = edge == .bottom ? rect.width : rect.height
        let h = edge == .bottom ? rect.height : rect.width
        let margin = min(h * 0.4, miniature ? 2 : Self.clearance)
        let rise = Self.travel(phase, depth: h - margin, clearance: margin)
        let top = h - rise
        let base = footprint(length: w)
        let flare = min(miniature ? 2 : 12, rise * 0.32, (base.upperBound - base.lowerBound) * 0.16)
        let radius = min(miniature ? 6 : 22, rise * 0.48, (base.upperBound - base.lowerBound) / 2 - flare)
        let contact = join.contact(w)
        let left = base.lowerBound - contact.lowerBound * spread + flare
        let right = base.upperBound + (w - contact.upperBound) * spread - flare

        // A quarter circle meets the dock tangentially. Only overhanging cards
        // need a horizontal underside, outside the shared region.
        func side(_ sign: CGFloat, foot: CGFloat, wall: CGFloat) -> [CGPoint] {
            let leg = foot - sign * flare
            let overhang = abs(leg - wall)
            let turn = min(16, overhang / 2, max(0, rise - radius - flare) / 2)
            let k: CGFloat = 0.552285
            let lower = h - flare - turn
            let inner = leg + sign * turn
            let outer = wall - sign * turn
            return [
                CGPoint(x: foot, y: h),
                CGPoint(x: foot - sign * flare * k, y: h),
                CGPoint(x: leg, y: h - flare + flare * k),
                CGPoint(x: leg, y: h - flare),
                CGPoint(x: leg, y: lower + turn * (1 - k)),
                CGPoint(x: inner - sign * turn * k, y: lower),
                CGPoint(x: inner, y: lower),
                CGPoint(x: outer, y: lower),
                CGPoint(x: outer + sign * turn * k, y: lower),
                CGPoint(x: wall, y: lower - turn * (1 - k)),
                CGPoint(x: wall, y: lower - turn),
                CGPoint(x: wall, y: top + radius),
                CGPoint(x: wall, y: top + radius * (1 - k)),
                CGPoint(x: wall - sign * radius * (1 - k), y: top),
                CGPoint(x: wall - sign * radius, y: top),
            ]
        }
        let a = side(-1, foot: base.lowerBound, wall: left)
        let b = side(1, foot: base.upperBound, wall: right)
        var path = Path()
        path.move(to: a[0])
        path.addCurve(to: a[3], control1: a[1], control2: a[2])
        path.addCurve(to: a[6], control1: a[4], control2: a[5])
        path.addLine(to: a[7])
        path.addCurve(to: a[10], control1: a[8], control2: a[9])
        path.addLine(to: a[11])
        path.addCurve(to: a[14], control1: a[12], control2: a[13])
        path.addLine(to: b[14])
        path.addCurve(to: b[11], control1: b[13], control2: b[12])
        path.addLine(to: b[10])
        path.addCurve(to: b[7], control1: b[9], control2: b[8])
        path.addLine(to: b[6])
        path.addCurve(to: b[3], control1: b[5], control2: b[4])
        path.addCurve(to: b[0], control1: b[2], control2: b[1])
        switch edge {
        case .bottom: break
        case .left: path = path.applying(.init(a: 0, b: 1, c: -1, d: 0, tx: h, ty: 0))
        case .right: path = path.applying(.init(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0))
        }
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

struct LiquidReveal: ViewModifier, Animatable {
    var phase: Double
    let edge: Edge
    let anchor: UnitPoint
    let sourceSpan: CGFloat
    let theme: Theme
    var join = PanelJoin()
    var miniature = false
    var reduced = false
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func body(content: Content) -> some View {
        let progress = reduced ? 1 : phase
        let pivot = edge == .bottom ? anchor.x : anchor.y
        let contour = LiquidContour(
            phase: progress, edge: edge, pivot: pivot, sourceSpan: sourceSpan,
            miniature: miniature, join: join)
        let ink = LiquidContour.ease(progress, 0.385, 0.54)
        let move = (1 - ink) * (miniature ? 2 : 7)
        let gloss = 1 - LiquidContour.ease(progress, 0.18, 0.72)
        let start: UnitPoint = edge == .bottom ? .top : edge == .left ? .trailing : .leading
        let end: UnitPoint = edge == .bottom ? .bottom : edge == .left ? .leading : .trailing
        let margin: CGFloat = miniature ? 2 : LiquidContour.clearance
        let outerEdge: SwiftUI.Edge.Set = edge == .bottom ? .top : edge == .left ? .trailing : .leading
        content
            .opacity(ink)
            .offset(x: edge == .bottom ? 0 : edge == .left ? -move : move, y: edge == .bottom ? move : 0)
            .padding(outerEdge, margin)
            .background {
                if miniature {
                    Color.white.opacity(0.28)
                } else {
                    LiquidSurface(theme: theme, edge: edge, join: join)
                }
                if theme != .black || miniature {
                    LinearGradient(
                        colors: [.white.opacity(0.055 + gloss * 0.22), .clear],
                        startPoint: start, endPoint: end)
                }
            }
            .clipShape(contour)
            .overlay {
                contour.stroke(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.53 + gloss * 0.32),
                            theme.ink.opacity(0.13), theme.ink.opacity(0.25),
                        ], startPoint: start, endPoint: end),
                    lineWidth: miniature ? 0.6 : 1
                )
                .allowsHitTesting(false)
            }
            .opacity(reduced ? phase : LiquidContour.ease(progress, 0, 0.075))
    }
}

@MainActor final class LiquidJunction: ObservableObject {
    @Published var state: Expansion?
}

struct LiquidRimMask: View {
    @ObservedObject var junction: LiquidJunction
    var body: some View {
        if let state = junction.state {
            RimCutout(state: state)
        } else {
            Color.white
        }
    }
}

private struct RimCutout: View {
    @ObservedObject var state: Expansion
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let style = PanelStyle.liquid
        let phase = state.sample ?? (state.open ? 1.0 : 0)
        let pivot = state.edge == .bottom ? state.anchor.x : state.anchor.y
        Gap(
            phase: phase, pivot: pivot, sourceSpan: state.sourceSpan, join: state.join, edge: state.edge
        )
        .fill(.white, style: FillStyle(eoFill: true))
        .animation(
            reduced ? nil : style.motion(opening: state.open),
            value: state.open)
    }

    struct Gap: Shape {
        var phase: Double
        let pivot: CGFloat
        let sourceSpan: CGFloat
        let join: PanelJoin
        let edge: Edge
        var animatableData: Double {
            get { phase }
            set { phase = newValue }
        }
        func path(in rect: CGRect) -> Path {
            var result = Path(rect)
            guard phase > 0.03, join.length > 0 else { return result }
            let range = LiquidContour(
                phase: phase, edge: edge, pivot: pivot, sourceSpan: sourceSpan,
                miniature: false, join: join
            ).footprint(length: join.length)
            let low = join.start + range.lowerBound
            let span = range.upperBound - range.lowerBound
            let cut: CGRect
            switch edge {
            case .bottom: cut = CGRect(x: low, y: 0, width: span, height: 3)
            case .left: cut = CGRect(x: rect.width - 3, y: low, width: 3, height: span)
            case .right: cut = CGRect(x: 0, y: low, width: 3, height: span)
            }
            if rect.intersects(cut) { result.addRect(rect.intersection(cut)) }
            return result
        }
    }
}

/// Match the colour at the contact line, including off-centre cards on gradient docks.
private struct LiquidSurface: View {
    let theme: Theme
    let edge: Edge
    let join: PanelJoin

    var body: some View {
        let outer: UnitPoint = edge == .bottom ? .top : edge == .left ? .trailing : .leading
        let base: UnitPoint = edge == .bottom ? .bottom : edge == .left ? .leading : .trailing
        switch theme {
        case .black:
            Color(hex: 0x060608)
        case .liquidGlass:
            GlassPane(shape: Rectangle(), panel: true)
        case .glass, .frost:
            Backdrop()
            (theme == .glass ? Color.black.opacity(0.34) : Color.white.opacity(0.76))
            if edge == .bottom {
                LinearGradient(colors: [.clear, .white.opacity(0.13)], startPoint: outer, endPoint: base)
            } else {
                dockGradient([.white.opacity(0.13), .clear, .white.opacity(0.06)])
            }
        case .pixel:
            Surface(theme: theme, radius: 0).padding(-10)
        case .studio:
            let colors = [Color(hex: 0x5a3b2e), Color(hex: 0x2b1b19)]
            if edge == .bottom {
                LinearGradient(colors: colors, startPoint: base, endPoint: outer)
            } else {
                dockGradient(colors)
            }
        default:
            let colors = [theme.palette[4], theme.palette[5]]
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            dockGradient(colors)
                .mask(LinearGradient(colors: [.clear, .white, .white], startPoint: .center, endPoint: base))
        }
    }

    private func dockGradient(_ colors: [Color]) -> LinearGradient {
        let start = -join.start / max(1, join.length)
        let end = (join.dockLength - join.start) / max(1, join.length)
        return LinearGradient(
            colors: colors,
            startPoint: edge == .bottom ? UnitPoint(x: start, y: 0) : UnitPoint(x: 0, y: start),
            endPoint: edge == .bottom ? UnitPoint(x: end, y: 0) : UnitPoint(x: 0, y: end))
    }
}
