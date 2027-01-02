import SwiftUI

enum PanelStyle: String, Codable, CaseIterable {
    case joined, liquid, floating
    var title: String {
        switch self {
        case .joined: tr("Bitişik", "Joined", "Unido")
        case .liquid: tr("Sıvı", "Liquid", "Líquido")
        case .floating: tr("Yüzen kart", "Floating", "Flotante")
        }
    }
    var duration: Double {
        switch self {
        case .joined: 0.26
        case .liquid: 0.48
        case .floating: 0.19
        }
    }

    var closeDuration: Double { self == .liquid ? 0.22 : 0.14 }

    func motion(opening: Bool) -> Animation {
        if self == .liquid && !opening {
            return .timingCurve(0.36, 0.81, 0.62, 0.84, duration: closeDuration)
        }
        return .linear(duration: opening ? duration : closeDuration)
    }

    // Liquid panels reveal fixed-size content through an animated contour.
    func dimensions(at phase: Double) -> (width: Double, height: Double) {
        let p = min(1, max(0, phase))
        let eased = 1 - pow(1 - p, 3)
        switch self {
        case .joined: return (0.38 + 0.62 * eased, 0.06 + 0.94 * eased)
        case .floating: return (0.91 + 0.09 * eased, 0.89 + 0.11 * eased)
        case .liquid: return (1, 1)
        }
    }
}

struct PanelPlacement {
    let frame: CGRect
    let anchor: UnitPoint
    init(tile: CGRect, dock: CGRect, screen: CGRect, size: CGSize, edge: Edge, style: PanelStyle) {
        let gap: CGFloat = style == .floating ? 8 : -1
        let vertical = edge != .bottom
        let length = vertical ? size.height : size.width
        let center = vertical ? tile.midY : tile.midX
        let start = vertical ? dock.minY : dock.minX
        let end = vertical ? dock.maxY : dock.maxX
        let inset = min(18, max(0, (end - start - length) / 2))
        var along = center - length / 2
        if style != .floating && length <= end - start {
            along = min(max(along, start + inset), end - length - inset)
        } else if style == .liquid {
            along = (start + end - length) / 2
        }
        var origin: CGPoint
        switch edge {
        case .bottom: origin = CGPoint(x: along, y: dock.maxY + gap)
        case .left: origin = CGPoint(x: dock.maxX + gap, y: along)
        case .right: origin = CGPoint(x: dock.minX - size.width - gap, y: along)
        }
        origin.x = max(screen.minX + 5, min(origin.x.rounded(), screen.maxX - size.width - 5))
        origin.y = max(screen.minY + 5, min(origin.y.rounded(), screen.maxY - size.height - 5))
        frame = CGRect(origin: origin, size: size)
        let fraction = (center - (vertical ? origin.y : origin.x)) / max(1, length)
        let pivot = min(0.96, max(0.04, fraction))
        anchor =
            vertical ? UnitPoint(x: edge == .left ? 0 : 1, y: 1 - pivot) : UnitPoint(x: pivot, y: 1)
    }
}

// The two concave shoulders meet the dock. Rotate only the outline, never the content.
struct PanelOutline: Shape {
    let edge: Edge
    let joined: Bool
    var radius: CGFloat = 18
    func path(in rect: CGRect) -> Path {
        guard joined else {
            return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)
        }
        let w = edge == .bottom ? rect.width : rect.height
        let h = edge == .bottom ? rect.height : rect.width
        let r = min(radius, w / 5, h / 3)
        let s = r * 0.65
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h))
        path.addQuadCurve(to: CGPoint(x: s, y: h - s), control: CGPoint(x: s, y: h))
        path.addLine(to: CGPoint(x: s, y: r))
        path.addQuadCurve(to: CGPoint(x: s + r, y: 0), control: CGPoint(x: s, y: 0))
        path.addLine(to: CGPoint(x: w - s - r, y: 0))
        path.addQuadCurve(to: CGPoint(x: w - s, y: r), control: CGPoint(x: w - s, y: 0))
        path.addLine(to: CGPoint(x: w - s, y: h - s))
        path.addQuadCurve(to: CGPoint(x: w, y: h), control: CGPoint(x: w - s, y: h))
        switch edge {
        case .bottom: return path
        case .left: return path.applying(.init(a: 0, b: 1, c: -1, d: 0, tx: h, ty: 0))
        case .right: return path.applying(.init(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: w))
        }
    }
}

struct ExpansionFrame: ViewModifier, Animatable {
    var phase: Double
    let style: PanelStyle
    let anchor: UnitPoint
    let reduced: Bool
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    func body(content: Content) -> some View {
        let scale = style.dimensions(at: phase)
        let bottom = anchor.y == 1
        content.scaleEffect(
            x: reduced ? 1 : bottom ? scale.width : scale.height,
            y: reduced ? 1 : bottom ? scale.height : scale.width, anchor: anchor
        )
        .opacity(reduced ? phase : min(1, phase * 3))
    }
}

private struct PanelMotion: ViewModifier {
    let style: PanelStyle
    let anchor: UnitPoint
    let expanded: Bool
    var edge: Edge = .bottom
    var span: CGFloat = 29
    var join = PanelJoin()
    var theme: Theme = .glass
    var miniature = false
    var sample: Double?
    var hover = false
    @Environment(\.accessibilityReduceMotion) var reduced
    func body(content: Content) -> some View {
        let phase = sample ?? (expanded ? 1.0 : 0.0)
        let still = reduced && sample == nil
        Group {
            if style == .liquid {
                content.modifier(
                    LiquidReveal(
                        phase: phase, edge: edge, anchor: anchor,
                        sourceSpan: span, theme: theme, join: join, miniature: miniature, reduced: still))
            } else {
                content.modifier(
                    ExpansionFrame(phase: phase, style: style, anchor: anchor, reduced: still))
            }
        }
        .animation(
            still
                ? .linear(duration: 0.09)
                : style.motion(opening: expanded).speed(hover && expanded ? 1.6 : 1), value: expanded)
    }
}

struct PanelChoices: View {
    @ObservedObject var store: Store
    @State private var replay: PanelStyle?
    @Environment(\.accessibilityReduceMotion) var reduced
    private func animate(_ style: PanelStyle) {
        guard !reduced else { return }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { replay = style }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
            if replay == style { replay = nil }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(
                tr(
                    "Widget ve önizleme açılışı", "Widget and preview opening",
                    "Apertura de widgets y vistas previas")
            ).font(.headline)
            HStack(spacing: 10) {
                ForEach(PanelStyle.allCases, id: \.self) { style in
                    let selected = (store.config.panelStyle ?? .joined) == style
                    Button {
                        store.config.panelStyle = style
                        animate(style)
                    } label: {
                        VStack(spacing: 8) {
                            VStack(spacing: style == .floating ? 4 : 0) {
                                VStack(alignment: .leading, spacing: 3) {
                                    ForEach([21, 35, 28], id: \.self) { n in
                                        Capsule().fill(.white.opacity(0.7)).frame(
                                            width: CGFloat(n), height: 3)
                                    }
                                }
                                .frame(width: 59, height: 34)
                                .background {
                                    if style != .liquid {
                                        PanelOutline(
                                            edge: .bottom, joined: style != .floating, radius: 6
                                        )
                                        .fill(.white.opacity(0.28))
                                    }
                                }
                                .modifier(
                                    PanelMotion(
                                        style: style, anchor: .bottom, expanded: replay != style,
                                        miniature: true)
                                )
                                .offset(x: style == .liquid ? 0 : 16)
                                HStack(spacing: 3) {
                                    ForEach(0..<3, id: \.self) { _ in
                                        RoundedRectangle(cornerRadius: 3).fill(.white.opacity(0.45))
                                            .frame(width: 10)
                                    }
                                    RoundedRectangle(cornerRadius: 3).fill(Color.iris).frame(width: 29)
                                }.frame(height: 10).padding(3).background(
                                    .white.opacity(0.28), in: RoundedRectangle(cornerRadius: 6))
                            }.frame(height: 55, alignment: .bottom)
                            Text(style.title).font(.callout.weight(.medium))
                            Text(
                                style == .joined
                                    ? tr("Dock ile birleşir", "Grows from the dock", "Crece desde el Dock")
                                    : style == .liquid
                                        ? tr(
                                            "Dock’tan yükselir", "Flows from the dock", "Fluye desde el Dock")
                                        : tr(
                                            "Ayrı bir kart açılır", "Floats above the dock",
                                            "Flota sobre el Dock")
                            )
                            .font(.caption).foregroundStyle(.secondary)
                        }.padding(10).frame(maxWidth: .infinity)
                            .background(
                                Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12).stroke(
                                    selected ? Color.iris : .clear, lineWidth: 1.5))
                    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                        .onHover { if $0 { animate(style) } }
                }
            }
        }
    }
}

private final class CardWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    var escape: (() -> Void)?
    override func cancelOperation(_ sender: Any?) { escape?() }
}

@MainActor final class Expansion: ObservableObject {
    @Published var join = PanelJoin()
    var edge: Edge = .bottom
    @Published var anchor = UnitPoint.bottom
    @Published var open = false
    @Published var sample: Double?
    var sourceSpan: CGFloat = 0

    func place(
        _ panel: NSPanel, size: CGSize, tile: CGRect, dock: CGRect, screen: CGRect,
        style: PanelStyle
    ) {
        let placement = PanelPlacement(
            tile: tile, dock: dock, screen: screen,
            size: CGSize(width: ceil(size.width), height: ceil(size.height)), edge: edge, style: style)
        if style == .liquid {
            let next = PanelJoin(frame: placement.frame, dock: dock, edge: edge)
            if join != next { join = next }
        }
        if anchor != placement.anchor { anchor = placement.anchor }
        if panel.frame != placement.frame { panel.setFrame(placement.frame, display: true) }
    }
}

/// Both click and hover panels use the same outline, material and expansion.
struct PanelChrome: ViewModifier {
    @ObservedObject var expansion: Expansion
    let style: PanelStyle
    let theme: Theme
    var hover = false
    func body(content: Content) -> some View {
        let edge = expansion.edge
        let joined = style != .floating
        let shape = PanelOutline(edge: edge, joined: joined)
        content
            .padding(edge == .bottom ? .horizontal : .vertical, joined ? 12 : 0)
            .background {
                if style != .liquid {
                    if theme == .liquidGlass {
                        GlassPane(shape: shape, panel: true)
                    } else {
                        Surface(theme: theme, radius: 0).padding(-4).clipShape(shape)
                    }
                    shape.stroke(theme.ink.opacity(0.18), lineWidth: 1)
                }
            }
            .fixedSize()
            .modifier(
                PanelMotion(
                    style: style, anchor: expansion.anchor, expanded: expansion.open,
                    edge: edge, span: expansion.sourceSpan, join: expansion.join,
                    theme: theme, sample: expansion.sample, hover: hover)
            ).fixedSize()
    }
}

private struct CardRoot: View {
    @ObservedObject var store: Store
    let expansion: Expansion
    let widget: Widget
    let style: PanelStyle
    let resize: (CGSize) -> Void
    var body: some View {
        Details(store: store, widget: widget)
            .modifier(
                PanelChrome(
                    expansion: expansion, style: style,
                    theme: widget == .tool(.assistant) ? .liquidGlass : store.config.active.theme)
            )
            .environment(\.dockTransparency, store.config.active.transparency)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onChange(of: proxy.size, initial: true) { _, size in resize(size) }
                }
            }
            // Measure the complete card at its ideal size, independent of the current NSPanel bounds.
            .fixedSize()

    }
}

struct TileBounds: PreferenceKey {
    static var defaultValue: [Widget: CGRect] = [:]
    static func reduce(value: inout [Widget: CGRect], nextValue: () -> [Widget: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }

    // Named SwiftUI coordinates start at the top left, AppKit uses the bottom left.
    static func screenRect(_ local: CGRect, dock: CGRect) -> CGRect? {
        let rect = CGRect(
            x: dock.minX + local.minX, y: dock.maxY - local.maxY,
            width: local.width, height: local.height
        ).intersection(dock)
        return rect.isEmpty || rect.isNull ? nil : rect
    }
}

@MainActor
final class WidgetPanel {
    private(set) var sources: [Widget: CGRect] = [:]
    func update(_ frames: [Widget: CGRect], store: Store) {
        defer { sources = frames }
        guard let key = store.popover, let active = Widget(rawValue: key), active != .tool(.assistant),
            let before = sources[active]
        else { return }
        if let after = frames[active], abs(after.midX - before.midX) <= 1,
            abs(after.midY - before.midY) <= 1
        {
            return
        }
        DispatchQueue.main.async { [weak store] in
            if store?.popover == key { store?.popover = nil }
        }
    }
    func tile(_ key: Widget, dock: CGRect) -> CGRect? {
        sources[key].flatMap { TileBounds.screenRect($0, dock: dock) }
    }
    let junction = LiquidJunction()
    private var closeDuration = 0.14
    #if DEBUG
        func renderPhase(_ sample: Double?) {
            expansion?.sample = sample
            card?.contentView?.layoutSubtreeIfNeeded()
            card?.displayIfNeeded()
        }
    #endif
    private var sensitive = false
    private var card: CardWindow?
    private var expansion: Expansion?
    private var local: Any?
    private var global: Any?
    var window: NSPanel? { card }

    func present(_ widget: Widget, store: Store) {
        guard let dock = store.panelFrame?(),
            let screen = NSScreen.screens.first(where: { $0.frame.intersects(dock) })
        else {
            store.popover = nil
            return
        }
        let fallback = CGRect(
            x: dock.midX - dock.height / 2, y: dock.midY - dock.width / 2,
            width: dock.height, height: dock.width)
        let tile = store.folderSource ?? self.tile(widget, dock: dock) ?? fallback
        // Let the old contour retract while the new card rises.
        dismiss(immediately: store.config.panelStyle != .liquid)
        let edge = store.config.edge
        let assistant = widget == .tool(.assistant)
        sensitive =
            [.tool(.git), .tool(.ssh), .tool(.api), .tool(.ocr), .tool(.docker), .tool(.airdrop)].contains(
                widget) || assistant || widget == .tool(.camera) || widget == .tool(.web)
        let style = assistant ? PanelStyle.floating : store.config.panelStyle ?? .joined
        closeDuration = style.closeDuration
        let state = Expansion()
        state.edge = edge
        state.sourceSpan = edge == .bottom ? tile.width : tile.height
        let panel = CardWindow(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        panel.title = store.config.active.creation(widget)?.title ?? widget.title
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = style != .liquid
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.escape = { [weak store] in store?.popover = nil }
        card = panel
        expansion = state
        let place: (CGSize) -> Void = { [weak panel, weak self, weak state] size in
            guard let panel, panel === self?.card, size.width > 0, size.height > 0 else { return }
            if assistant {
                let bounds = screen.visibleFrame
                let frame = CGRect(
                    x: floor(bounds.midX - size.width / 2),
                    y: max(bounds.minY, bounds.maxY - size.height - 72), width: ceil(size.width),
                    height: ceil(size.height))
                if state?.anchor != .top { state?.anchor = .top }
                if panel.frame != frame { panel.setFrame(frame, display: true) }
            } else {
                state?.place(
                    panel, size: size, tile: tile, dock: dock, screen: screen.visibleFrame, style: style)
            }
        }
        let host = DockHost(
            rootView: CardRoot(
                store: store, expansion: state, widget: widget,
                style: style
            ) { size in
                DispatchQueue.main.async { place(size) }
            })
        let size = host.fittingSize
        host.sizingOptions = []
        panel.contentView = host
        place(size)
        junction.state = style == .liquid ? state : nil
        panel.makeKeyAndOrderFront(nil)
        panel.displayIfNeeded()
        DispatchQueue.main.async { [weak self, weak state] in
            if self?.expansion === state { state?.open = true }
        }
        #if DEBUG
            // Unrelated desktop clicks must not dismiss cards during snapshot verification.
            if CommandLine.arguments.contains("--preview") { return }
        #endif
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        local = NSEvent.addLocalMonitorForEvents(matching: [clicks, .keyDown]) {
            [weak self, weak store] event in
            guard let self, let store, let card = self.card else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53, event.window === card {
                    store.popover = nil
                    return nil
                }
            } else if event.window !== card {
                let point = NSEvent.mouseLocation
                let tileClick =
                    event.type == .leftMouseDown
                    && (store.folderSource?.contains(point) == true
                        || self.sources.keys.contains { self.tile($0, dock: dock)?.contains(point) == true })
                if !tileClick && event.window?.parent !== card { store.popover = nil }
            }
            return event
        }
        global = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak store] _ in
            store?.popover = nil
        }
    }

    func dismiss(immediately: Bool = false) {
        if let local { NSEvent.removeMonitor(local) }
        if let global { NSEvent.removeMonitor(global) }
        local = nil
        global = nil
        guard let panel = card else { return }
        let closing = expansion
        expansion?.open = false
        expansion = nil
        card = nil
        panel.ignoresMouseEvents = true
        let finish = { [weak self] in
            if self?.junction.state === closing { self?.junction.state = nil }
            panel.orderOut(nil)
            panel.contentView = nil
        }
        if immediately || sensitive {
            finish()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + closeDuration + 0.02) { finish() }
        }
    }
}
