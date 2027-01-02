import ApplicationServices
import ScreenCaptureKit
import SwiftUI

enum PreviewProblem {
    case permission, unavailable

    var message: String {
        switch self {
        case .permission:
            tr(
                "Önizleme için ekran kaydı izni gerekli", "Screen recording permission required",
                "Permite la grabación de pantalla")
        case .unavailable:
            tr("Pencere görüntüsü alınamadı", "Window preview unavailable", "Vista previa no disponible")
        }
    }
}

enum PeekPlacement {
    static func match(_ frame: CGRect, name: String, in candidates: [(String, CGRect)]) -> Int? {
        let close = candidates.indices.filter { index in
            let other = candidates[index].1
            return abs(frame.minX - other.minX) < 4 && abs(frame.minY - other.minY) < 4
                && abs(frame.width - other.width) < 4 && abs(frame.height - other.height) < 4
        }
        let named = candidates.indices.filter { !name.isEmpty && name == candidates[$0].0 }
        let exact = close.filter { named.contains($0) }
        if exact.count == 1 { return exact[0] }
        if named.count == 1 { return named[0] }
        return close.count == 1 ? close[0] : nil
    }
}

struct WindowCard: Identifiable {
    let id: CGWindowID
    let name: String
    let frame: CGRect
    let feed: WindowFeed

    func label(for application: String) -> String {
        let app = application.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if app.isEmpty { return title.isEmpty ? tr("Pencere", "Window", "Ventana") : title }
        if title.isEmpty || title == app { return app }
        return app + " · " + title
    }

    @MainActor
    init(id: CGWindowID, name: String, frame: CGRect, image: CGImage?, source: SCWindow? = nil) {
        self.id = id
        self.name = name
        self.frame = frame
        self.feed = WindowFeed(source: source, sample: image)
    }
}

@MainActor
final class WindowPeek {
    private var panel: NSPanel?
    private var expansion: Expansion?
    private weak var junction: LiquidJunction?
    private var style = PanelStyle.joined
    private var hovered: UUID?
    private var task: Task<Void, Never>?
    private var dismissal: Task<Void, Never>?
    private var active = false
    #if DEBUG
        private(set) weak var testFeed: WindowFeed?
        var testPanel: NSPanel? { isOpen ? panel : nil }
    #endif
    var isOpen: Bool { active && panel?.isVisible == true }

    func close(animated: Bool = false) {
        task?.cancel()
        task = nil
        dismissal?.cancel()
        dismissal = nil
        hovered = nil
        active = false
        guard let panel else { return }
        self.panel = nil
        let closing = expansion
        expansion = nil
        panel.ignoresMouseEvents = true
        let finish = { [weak junction] in
            if junction?.state === closing { junction?.state = nil }
            panel.orderOut(nil)
            panel.contentView = nil
        }
        if animated, closing?.open == true {
            closing?.open = false
            DispatchQueue.main.asyncAfter(deadline: .now() + style.closeDuration + 0.02) { finish() }
        } else {
            finish()
        }
    }

    func leave(_ pin: Pin) {
        guard hovered == pin.id else { return }
        if !isOpen {
            close(animated: true)
            return
        }
        dismissal?.cancel()
        dismissal = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(240)) } catch { return }
                guard let self, let window = self.panel else { return }
                if !window.frame.insetBy(dx: -3, dy: -3).contains(NSEvent.mouseLocation) {
                    self.close(animated: true)
                    return
                }
            }
        }
    }

    func enter(_ pin: Pin, store: Store, localTile: CGRect? = nil) {
        guard store.popover == nil, NSEvent.pressedMouseButtons == 0,
            let dock = store.panelFrame?(),
            let screen = NSScreen.screens.first(where: {
                $0.frame.contains(CGPoint(x: dock.midX, y: dock.midY))
            })
        else { return }
        if hovered == pin.id {
            dismissal?.cancel()
            return
        }
        let switching = isOpen
        close()
        hovered = pin.id
        let point = NSEvent.mouseLocation
        let tile =
            localTile.flatMap { TileBounds.screenRect($0, dock: dock) }
            ?? CGRect(x: point.x - 20, y: point.y - 20, width: 40, height: 40)
        let style = store.config.panelStyle ?? .joined
        let junction = store.cards.junction
        let area = screen.visibleFrame
        let theme = store.config.active.theme
        let edge = store.config.edge
        let mode = store.config.hoverMode
        let transparency = store.config.active.transparency
        let delay = store.config.previewDelay ?? .normal
        let timing = delay.timing(switching: switching)
        let entered = ContinuousClock.now
        let reveal = entered + .milliseconds(timing.reveal)
        task = Task { [weak self] in
            do {
                // Skip fly-by icons, then overlap capture startup with the remaining hover delay.
                // Starting the task can be delayed by layout on the main thread.
                // Count that time toward the hover instead of waiting twice.
                try await Self.wait(until: entered + .milliseconds(timing.lookup))
                guard let self, self.hovered == pin.id, NSEvent.pressedMouseButtons == 0 else { return }
                @MainActor func showLabel(_ message: String) async throws {
                    try await Self.wait(until: reveal)
                    guard self.hovered == pin.id, NSEvent.pressedMouseButtons == 0 else { return }
                    let label = Text(message).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        .foregroundStyle(theme.ink).padding(.horizontal, 12).padding(.vertical, 7)
                        .fixedSize()
                    self.show(
                        label, tile: tile, dock: dock, screen: area, edge: edge, theme: theme,
                        style: style, junction: junction, interactive: false, transparency: transparency)
                }
                guard mode != .off, pin.isApp, let app = Self.runningApp(for: pin.url) else {
                    if store.config.hoverTitles != false { try await showLabel(pin.title) }
                    return
                }
                // Open the preview once, without flashing an interim title bubble.
                guard !app.isTerminated, NSEvent.pressedMouseButtons == 0 else { return }
                guard CGPreflightScreenCaptureAccess() else {
                    try await showLabel(PreviewProblem.permission.message)
                    return
                }
                let cards: [WindowCard]
                do {
                    cards = try await Self.windows(for: app)
                } catch {
                    if !Task.isCancelled { try await showLabel(PreviewProblem.unavailable.message) }
                    return
                }
                try Task.checkCancellation()
                guard self.hovered == pin.id, NSEvent.pressedMouseButtons == 0 else { return }
                guard !cards.isEmpty else {
                    try await showLabel(
                        pin.title
                            + tr(
                                " · Görünür pencere yok", " · No visible windows", " · Sin ventanas visibles")
                    )
                    return
                }
                let room = edge == .bottom ? area.width - 50 : area.width - dock.width - 60
                let fit = max(1, Int(room / 178))
                let columns = min(fit, cards.count, 4)
                try await WindowFeed.prepare(cards, columns: columns, mode: mode, reveal: reveal)
                guard self.hovered == pin.id, NSEvent.pressedMouseButtons == 0, !app.isTerminated
                else { return }
                #if DEBUG
                    self.testFeed = cards.first?.feed
                #endif
                let view = PeekCards(
                    app: app, cards: cards, theme: theme, columns: columns, mode: mode
                ) {
                    [weak self] in self?.close()
                }
                self.show(
                    view, tile: tile, dock: dock, screen: area, edge: edge, theme: theme,
                    style: style, junction: junction, interactive: true, transparency: transparency)
            } catch { /* The pointer left the tile while waiting for a preview. */  }
        }
    }

    func show<V: View>(
        _ view: V, tile: CGRect, dock: CGRect, screen: CGRect, edge: Edge,
        theme: Theme, style: PanelStyle, junction: LiquidJunction, interactive: Bool,
        transparency: Double = 0.68
    ) {
        self.style = style
        self.junction = junction
        let state = expansion ?? Expansion()
        state.edge = edge
        state.sourceSpan = edge == .bottom ? tile.width : tile.height
        expansion = state
        let window =
            panel
            ?? NSPanel(
                contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
                defer: false)
        panel = window
        active = interactive
        window.ignoresMouseEvents = !interactive
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = style != .liquid
        window.animationBehavior = .none
        window.level = .popUpMenu
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        let host = DockHost(
            rootView:
                view
                .modifier(PanelChrome(expansion: state, style: style, theme: theme, hover: true))
                .environment(\.dockTransparency, transparency)
                .environment(\.colorScheme, theme == .frost ? .light : .dark))
        let size = host.fittingSize
        host.sizingOptions = []
        window.contentView = host
        state.place(window, size: size, tile: tile, dock: dock, screen: screen, style: style)
        junction.state = style == .liquid ? state : nil
        window.orderFrontRegardless()
        window.displayIfNeeded()
        DispatchQueue.main.async { [weak self, weak state] in
            if self?.expansion === state { state?.open = true }
        }
    }

    private static func wait(until deadline: ContinuousClock.Instant) async throws {
        if ContinuousClock.now < deadline {
            try await Task.sleep(until: deadline, clock: .continuous)
        }
        try Task.checkCancellation()
    }

    static func runningApp(for url: URL) -> NSRunningApplication? {
        let apps = NSWorkspace.shared.runningApplications
        if let app = apps.first(where: { $0.bundleURL == url && !$0.isTerminated }) {
            return app
        }
        let path = url.standardizedFileURL.path
        if let exact = apps.first(where: {
            $0.bundleURL?.standardizedFileURL.path == path && !$0.isTerminated
        }) {
            return exact
        }
        guard let id = Bundle(url: url.resolvingSymlinksInPath())?.bundleIdentifier else { return nil }
        let candidates = apps.filter { $0.bundleIdentifier == id && !$0.isTerminated }
        return candidates.count == 1 ? candidates.first : nil
    }

    private static func windows(for app: NSRunningApplication) async throws -> [WindowCard] {
        let shareable = try await SCShareableContent.excludingDesktopWindows(
            true, onScreenWindowsOnly: true)
        let candidates = shareable.windows.filter {
            $0.owningApplication?.processID == app.processIdentifier && $0.windowLayer == 0
                && $0.frame.width >= 90
                && $0.frame.height >= 60 && $0.isOnScreen
        }
        return candidates.prefix(8).map { window in
            WindowCard(
                id: window.windowID, name: window.title ?? "", frame: window.frame,
                image: nil, source: window)
        }
    }
}

struct PeekCards: View {
    let app: NSRunningApplication
    let cards: [WindowCard]
    let theme: Theme
    let columns: Int
    var mode: PreviewMode = .off
    @State private var visible: [CGWindowID]?
    let close: () -> Void
    @State private var focused: CGWindowID?
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                if let icon = app.icon { Image(nsImage: icon).resizable().frame(width: 26, height: 26) }
                Text(app.localizedName ?? "").font(.system(size: 15, weight: .semibold, design: theme.design))
                    .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.8)
                Spacer(minLength: 2)
                Button(action: close) {
                    Image(systemName: "xmark.circle.fill").font(.title3).opacity(0.65)
                        .accessibilityLabel(tr("Kapat", "Close", "Cerrar"))
                }.buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: cards.count > columns) {
                HStack(spacing: 8) {
                    ForEach(cards) { card in
                        Button {
                            close()
                            app.activate()
                            if AXIsProcessTrusted() { Self.raise(card, in: app) }
                        } label: {
                            VStack(spacing: 6) {
                                WindowThumbnail(
                                    feed: card.feed,
                                    mode: VisibleWindows.mode(
                                        for: card.id,
                                        visible: visible ?? cards.prefix(columns).map(\.id),
                                        preferred: focused, setting: mode
                                    )
                                ) {
                                    Image(systemName: "macwindow").font(.largeTitle)
                                }.frame(width: 158, height: 98).reportVisibleWindow(card.id)
                                Text(card.name.isEmpty ? app.localizedName ?? "" : card.name).lineLimit(
                                    1
                                )
                                .font(.caption).frame(width: 154)
                            }.padding(6).background(
                                theme.ink.opacity(focused == card.id ? 0.23 : 0.09),
                                in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: card.label(for: app.localizedName ?? "")))
                            .onHover { focused = $0 ? card.id : nil }
                            .contextMenu { WindowCommands(card: card, app: app, close: close) }
                    }
                }
            }.frame(height: 144).coordinateSpace(name: "previewViewport")
                .onPreferenceChange(VisibleWindows.self) { visible = $0 }
            if cards.count > 1 && !AXIsProcessTrusted() {
                Text(
                    tr(
                        "Pencere seçimi için Erişilebilirlik izni gerekir.",
                        "Allow Accessibility to select individual windows.",
                        "Permite Accesibilidad para elegir ventanas individuales.")
                )
                .font(.caption).opacity(0.78).fixedSize(horizontal: false, vertical: true)
            }
        }.frame(width: CGFloat(columns * 178 - 8)).padding(14).foregroundStyle(theme.ink)
    }

    static func raise(_ card: WindowCard, in app: NSRunningApplication) {
        _ = perform(nil, card: card, in: app)
    }
    @MainActor static func perform(_ action: WindowAction?, card: WindowCard, in app: NSRunningApplication)
        -> Bool
    {
        guard AXIsProcessTrusted(), !app.isTerminated else { return false }
        let owner = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(owner, 0.15)
        func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
            var item: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, name as CFString, &item) == .success else {
                return nil
            }
            return item
        }
        guard let windows = value(owner, kAXWindowsAttribute) as? [AXUIElement] else { return false }
        let candidates = windows.map { element -> (String, CGRect) in
            let title = value(element, kAXTitleAttribute) as? String ?? ""
            var origin = CGPoint.zero
            var size = CGSize.zero
            if let point = value(element, kAXPositionAttribute), CFGetTypeID(point) == AXValueGetTypeID() {
                AXValueGetValue(point as! AXValue, .cgPoint, &origin)
            }
            if let dimensions = value(element, kAXSizeAttribute),
                CFGetTypeID(dimensions) == AXValueGetTypeID()
            {
                AXValueGetValue(dimensions as! AXValue, .cgSize, &size)
            }
            return (title, CGRect(origin: origin, size: size))
        }
        guard let i = PeekPlacement.match(card.frame, name: card.name, in: candidates) else { return false }
        if let action {
            guard candidates[i].1.equalTo(card.frame), card.name.isEmpty || candidates[i].0 == card.name
            else { return false }
            return action.apply(windows[i], frame: card.frame)
        }
        return AXUIElementPerformAction(windows[i], kAXRaiseAction as CFString) == .success
    }
}

struct PreviewOptions: View {
    @ObservedObject var store: Store
    @State private var granted = false
    @State private var trusted = false
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(
                tr("Pencere önizlemeleri", "Window previews", "Vistas previas de ventanas"),
                systemImage: "macwindow.on.rectangle"
            )
            .font(.headline)
            picker(
                tr("Dock simgesinin üzerinde", "On Dock icon hover", "Al pasar sobre el icono del Dock"),
                mode: $store.config.hoverMode)
            if store.config.hoverMode != .off || store.config.hoverTitles != false {
                Picker(
                    tr("İmleç bekleme süresi", "Hover delay", "Espera del cursor"),
                    selection: Binding(
                        get: { store.config.previewDelay ?? .normal },
                        set: { store.config.previewDelay = $0 })
                ) {
                    ForEach(HoverDelay.allCases, id: \.self) { option in Text(option.label).tag(option) }
                }.pickerStyle(.segmented)
            }
            picker(
                tr("Pencere değiştiricide", "In window switcher", "En el selector de ventanas"),
                mode: $store.config.switcherMode)
            if store.config.hoverMode == .live || store.config.switcherMode == .live {
                Text(
                    tr(
                        "Yeşil noktalı pencereler canlıdır. Aynı anda en fazla dört pencere güncellenir. Ses alınmaz, görüntüler kaydedilmez.",
                        "A green dot marks a live window. Up to four streams run at once. No audio is captured or images saved.",
                        "Un punto verde indica una ventana en directo. Hasta cuatro a la vez. No se graba audio ni se guardan imágenes."
                    )
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if store.config.switcherMode != .off {
                HStack {
                    Button(
                        tr("Pencere değiştiriciyi aç", "Open window switcher", "Abrir selector de ventanas")
                    ) {
                        store.showCard?(.windows)
                    }
                    if (store.config.windowLayout ?? .list).selectedPreviewHeight(
                        store.config.switcherMode) != nil
                    {
                        Text(
                            tr(
                                "Seçili pencerenin önizlemesi gösterilir.", "Shows the selected window.",
                                "Muestra la ventana seleccionada.")
                        )
                        .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            if store.config.hoverMode != .off || store.config.switcherMode != .off {
                if !granted {
                    Label(
                        tr(
                            "Ekran kaydı izni olmadan önizleme gösterilemez. İzni verdikten sonra gerekirse DockDock’u yeniden aç.",
                            "Window previews require Screen Recording permission. Reopen DockDock after granting access if needed.",
                            "Para ver las ventanas, permite la grabación de pantalla. Vuelve a abrir DockDock si es necesario."
                        ),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    if !granted {
                        Button(
                            tr(
                                "Ekran kaydı izni iste", "Request screen recording access",
                                "Solicitar acceso a la grabación de pantalla")
                        ) {
                            CGRequestScreenCaptureAccess()
                            refresh()
                        }
                        Button(tr("İzinleri aç", "Open permissions", "Abrir permisos")) {
                            privacy("ScreenCapture")
                        }
                    } else {
                        Label(
                            tr(
                                "Önizleme izni var", "Screen capture allowed",
                                "Grabación de pantalla permitida"),
                            systemImage: "checkmark.circle.fill"
                        )
                        .foregroundStyle(.green)
                    }
                    if !trusted {
                        Button(
                            tr(
                                "Pencere seçimi için Erişilebilirlik…",
                                "Accessibility for window selection…", "Accesibilidad para elegir ventanas…")
                        ) {
                            privacy("Accessibility")
                        }
                    }
                }
            }
        }.padding(16).background(Color.panel, in: RoundedRectangle(cornerRadius: 12))
            .onChange(of: store.config.hoverMode) { refresh() }
            .onChange(of: store.config.switcherMode) { refresh() }
            .onAppear { refresh() }.onReceive(
                NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            ) { _ in refresh() }
    }
    private func picker(_ title: String, mode: Binding<PreviewMode>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Picker(title, selection: mode) {
                ForEach(PreviewMode.allCases, id: \.self) { item in
                    Text(item.label).tag(item)
                }
            }.labelsHidden().pickerStyle(.segmented).frame(width: 290)
        }
    }
    private func refresh() {
        guard store.config.windowPreviews == true || store.config.switcherImages == true else { return }
        granted = CGPreflightScreenCaptureAccess()
        trusted = AXIsProcessTrusted()
    }
    private func privacy(_ pane: String) {
        NSWorkspace.shared.open(
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane)!)
    }
}
