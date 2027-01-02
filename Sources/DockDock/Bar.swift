import SwiftUI

struct Metrics {
    let size: CGFloat
    let vertical: Bool
    let total: CGFloat
    let padding: Double
    let gap: Double
    let keys: [String]
    let extra: [Pin]
    let overflow: [Pin]
    var thickness: CGFloat { size + 2 * padding }
    func frame(limit: CGFloat) -> CGSize {
        let length = min(total, limit)
        return CGSize(width: vertical ? thickness : length, height: vertical ? length : thickness)
    }

    @MainActor init(_ store: Store, limit: CGFloat, preview: Bool = false) {
        let space = store.config.active
        let upright = !preview && store.config.edge != .bottom
        vertical = upright
        let apps = preview ? [] : store.additional
        let count = store.config.compactRunning == false ? apps.count : min(4, apps.count)
        extra = Array(apps.prefix(count))
        overflow = Array(apps.dropFirst(count))
        let live = count + (apps.count > count ? 1 : 0)
        let trash = space.showTrash == false ? 0 : 1
        let dividers = 1 + (live == 0 ? 0 : 1) + trash
        keys = space.visibleKeys(for: store.developers)
        let tileUnits = keys.compactMap(Widget.init(rawValue:)).reduce(0.0) { $0 + (upright ? 1 : $1.ratio) }
        let units = Double(1 + space.pins.count + live + trash) + tileUnits
        let gaps = keys.count + live + trash + dividers
        padding = preview ? 6 : 9
        gap = preview ? 3 : 4
        let fixed = Double(gaps) * gap + Double(dividers) * 10 + 2 * padding
        size = max(preview ? 21 : 32, min(space.size, floor((limit - fixed) / units)))
        total = ceil(fixed + size * units)
    }
}

struct Launcher: View {
    @ObservedObject var store: Store
    let pin: Pin
    let size: CGFloat
    let pinned: Bool
    var zoom: CGFloat
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var theme: Theme { store.config.active.theme }
    @State private var bounce = false
    @State private var tileFrame: CGRect = .zero
    var body: some View {
        let active = store.running.contains { $0.url == pin.url }
        Button {
            store.peek.close()
            bounce = !reduceMotion
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { bounce = false }
            if pinned, store.config.browseFolders != false, pin.isBrowsable, !preview {
                store.browse(pin, local: tileFrame)
            } else if !preview {
                store.clickIcon(pin, tile: tileFrame)
            } else {
                store.open(pin)
            }
        } label: {
            PinArtwork(pin: pin, theme: theme, size: size, store: store)
                .frame(width: size, height: size).scaleEffect(zoom)
                .offset(
                    x: bounce && store.config.edge != .bottom
                        ? (store.config.edge == .left ? 4 : -4) : 0,
                    y: bounce && store.config.edge == .bottom ? -4 : 0
                ).animation(.spring(duration: 0.23), value: bounce)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.21, dampingFraction: 0.86, blendDuration: 0.09),
                    value: zoom
                ).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(pin.title)
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named("dockSurface"))
        } action: {
            tileFrame = $0
        }
        .onHover { inside in
            guard !preview else { return }
            if inside {
                store.peek.enter(pin, store: store, localTile: tileFrame)
            } else {
                store.peek.leave(pin)
            }
        }
        .onDisappear { if !preview { store.peek.leave(pin) } }
        .overlay {
            if active {
                RunningIndicator(
                    mark: store.config.indicator ?? .theme, theme: theme,
                    edge: preview ? .bottom : store.config.edge, rgb: store.config.indicatorRGB)
            }
        }
        .contextMenu {
            Button(pin.title) { store.open(pin) }
            if pinned, pin.isBrowsable, !preview {
                Button(tr("Dock’ta göz at", "Browse in dock", "Explorar en el Dock")) {
                    store.browse(pin, local: tileFrame)
                }
            }
            if pin.url.isFileURL {
                Button(tr("Finder’da göster", "Reveal in Finder", "Mostrar en Finder")) {
                    NSWorkspace.shared.activateFileViewerSelecting([pin.url])
                }
            }
            if pinned {
                Button(tr("Sabitlemeyi kaldır", "Unpin", "Desfijar")) {
                    store.config.active.remove(pin.id.uuidString)
                }
            } else {
                Button(tr("Sabitle", "Pin", "Fijar")) { store.config.active.add(pin) }
            }
            if active,
                let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleURL == pin.url }
                )
            {
                Divider()
                Button(app.isHidden ? tr("Göster", "Show", "Mostrar") : tr("Gizle", "Hide", "Ocultar")) {
                    if app.isHidden {
                        app.unhide()
                        app.activate()
                    } else {
                        app.hide()
                    }
                }
                if app.bundleIdentifier != "com.apple.finder" {
                    Button(tr("Uygulamadan çık", "Quit app", "Salir de la app")) { app.terminate() }
                }
            }
        }
    }
}

struct Lens {
    let slots: [String]
    let over: String?
    let fraction: Double
    let maximum: Double
    var neighbors = true
    func scale(_ key: String) -> Double {
        guard let over, let a = slots.firstIndex(of: over), let b = slots.firstIndex(of: key) else {
            return 1
        }
        if !neighbors { return a == b ? maximum : 1 }
        let distance = abs(Double(b - a) - min(0.5, max(-0.5, fraction)))
        if distance >= 1.65 { return 1 }
        return 1 + (maximum - 1) * (1 + cos(distance * .pi / 1.65)) / 2
    }
}

// Prefer real URL payloads over the plain text a drag source may also advertise.
enum DockDrop: Transferable {
    case item(URL)
    case layout(String)

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(importing: { (url: URL) in
            // macOS also exposes our dockdock:<workspace>:<key> drag strings as URLs.
            url.scheme == "dockdock" ? Self.layout(url.absoluteString) : Self.item(url)
        })
        ProxyRepresentation(importing: { (text: String) in Self.layout(text) })
    }
}

struct DockBar: View {
    @ObservedObject var store: Store
    let limit: CGFloat
    var preview = false
    @State private var hover: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fraction: Double = 0
    @State private var target: String?
    @State private var resizing: Double?
    @State private var shine: UnitPoint = .center
    @State private var overTrash = false
    private var space: Space { store.config.active }
    private var edge: Edge { preview ? .bottom : store.config.edge }
    private var prefix: String { "dockdock:" + space.id.uuidString + ":" }

    private func track(_ phase: HoverPhase, key: String, metrics: Metrics) {
        switch phase {
        case .active(let p):
            let offset = (metrics.vertical ? p.y : p.x) / metrics.size - 0.5
            let next = (offset * 24).rounded() / 24
            if hover != key { hover = key }
            if fraction != next { fraction = next }
        case .ended:
            if hover == key { hover = nil }
        }
    }

    var body: some View {
        let m = Metrics(store, limit: limit, preview: preview)
        let frame = m.frame(limit: limit)
        let lens = Lens(
            slots: m.keys + ["separator"] + m.extra.map { $0.id.uuidString }, over: hover,
            fraction: fraction,
            maximum: reduceMotion || !store.config.magnify
                ? 1 : min(store.config.zoom ?? 1.28, 1 + (m.padding * 2 + 2) / Double(m.size)),
            neighbors: store.config.magnifyNeighbors != false)
        let layout =
            m.vertical
            ? AnyLayout(VStackLayout(spacing: m.gap)) : AnyLayout(HStackLayout(spacing: m.gap))
        let content = layout {
            if preview {
                menu(m, size: m.size)
            } else {
                VStack(spacing: 0) {
                    menu(m, size: m.size - 4)
                    DesktopButton(store: store, size: m.size)
                }.frame(width: m.size, height: m.size)
            }
            separator(m)
            ForEach(m.keys, id: \.self) { key in
                slot(key, m, lens)
                    .draggable(prefix + key)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9).stroke(
                            space.theme.tint, lineWidth: target == key ? 2 : 0
                        )
                        .allowsHitTesting(false)
                    )
                    .dropDestination(for: DockDrop.self) { values, _ in
                        let urls = values.compactMap { value -> URL? in
                            if case .item(let url) = value { return url }
                            return nil
                        }
                        if !urls.isEmpty {
                            guard !preview else { return false }
                            return store.config.active.acceptDrop(urls, onShelf: key == Widget.shelf.rawValue)
                        }
                        guard case .layout(let text) = values.first, text.hasPrefix(prefix) else {
                            return false
                        }
                        let source = String(text.dropFirst(prefix.count))
                        guard space.keys.contains(source) else { return false }
                        withAnimation(.snappy) { store.config.active.place(source, at: key) }
                        return true
                    } isTargeted: { flag in
                        if flag { target = key } else if target == key { target = nil }
                    }
                    .onContinuousHover { phase in
                        if Widget(rawValue: key) == nil { track(phase, key: key, metrics: m) }
                    }
            }
            if !m.extra.isEmpty {
                separator(m)
                ForEach(m.extra) { pin in
                    Launcher(
                        store: store, pin: pin, size: m.size, pinned: false,
                        zoom: lens.scale(pin.id.uuidString),
                        preview: preview
                    )
                    .onContinuousHover { track($0, key: pin.id.uuidString, metrics: m) }
                }
            }
            if !m.overflow.isEmpty {
                Menu {
                    ForEach(m.overflow) { pin in Button(pin.title) { store.clickIcon(pin) } }
                } label: {
                    Text("+\(m.overflow.count)").font(.headline).frame(width: m.size, height: m.size)
                        .background(space.theme.ink.opacity(0.12), in: Circle())
                }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            }
            if space.showTrash != false {
                separator(m)
                Button {
                    store.openTrash()
                } label: {
                    Image(systemName: overTrash ? "minus.circle.fill" : "trash.fill")
                        .symbolRenderingMode(
                            .hierarchical
                        )
                        .font(.system(size: m.size * 0.63)).foregroundStyle(
                            overTrash ? Color.red : space.theme.ink
                        )
                        .frame(width: m.size, height: m.size)
                }.buttonStyle(.plain).help(
                    tr(
                        "Çöp Sepeti · Panelden kaldırmak için bir simgeyi buraya bırak",
                        "Trash · Drop a dock item here to unpin it", "Papelera · Arrastra aquí para desfijar")
                )
                .dropDestination(for: String.self) { values, _ in
                    guard let text = values.first else { return false }
                    return store.config.active.unpinDrop(text)
                } isTargeted: {
                    overTrash = $0
                }
            }
        }.padding(m.padding)
        Group {
            if m.total > limit {
                ScrollView(m.vertical ? .vertical : .horizontal, showsIndicators: false) { content }
            } else {
                content
            }
        }
        .frame(width: frame.width, height: frame.height)
        .coordinateSpace(name: "dockSurface")
        .onPreferenceChange(TileBounds.self) { frames in
            if !preview { store.cards.update(frames, store: store) }
        }
        .foregroundStyle(space.theme.ink)
        .background(
            Surface(
                theme: space.theme, radius: m.size * 0.4, junction: preview ? nil : store.cards.junction,
                finish: space.customFinish, hoverPoint: shine)
        )
        .overlay(alignment: .top) {
            if preview && (space.theme.illustrated || (space.pet ?? .off) != .off) {
                let pet = space.pet ?? .off
                let h = max(space.theme.height(icon: m.size), pet == .off ? 0 : 50)
                EdgeScene(
                    theme: space.theme, edge: .bottom, moving: store.config.themeMotion != false,
                    pet: pet,
                    activity: store.activity
                )
                .frame(height: h).padding(.horizontal, 7).offset(y: 2 - h)
            }
        }
        .environment(\.dockTransparency, space.transparency)
        .environment(\.colorScheme, space.theme == .frost ? .light : .dark)
        .onContinuousHover { phase in
            guard
                (space.theme == .holo || space.theme == .liquidGlass) && !reduceMotion
                    && store.config.themeMotion != false
            else { return }
            if case .active(let point) = phase {
                let position = UnitPoint(x: point.x / max(1, frame.width), y: point.y / max(1, frame.height))
                if abs(position.x - shine.x) * frame.width > 4 || abs(position.y - shine.y) * frame.height > 4
                {
                    shine = position
                }
            } else {
                shine = .center
            }
        }
        .onHover { if !$0 { hover = nil } }
    }

    @ViewBuilder private func slot(_ key: String, _ m: Metrics, _ lens: Lens) -> some View {
        if let widget = Widget(rawValue: key) {
            Tile(
                widget: widget, size: m.size, vertical: m.vertical, theme: space.theme, store: store,
                interactive: true, hoverEnabled: !preview
            )
            .background {
                if !preview {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: TileBounds.self,
                            value: [widget: proxy.frame(in: .named("dockSurface"))])
                    }
                }
            }
            .overlay {
                if !preview && store.popover == key {
                    RoundedRectangle(
                        cornerRadius: space.theme == .pixel ? 5 : m.size * 0.21, style: .continuous
                    )
                    .strokeBorder(space.theme.tint.opacity(0.8), lineWidth: 1.5).allowsHitTesting(false)
                }
            }
            .modifier(AirDropTarget(active: widget == .tool(.airdrop) && !preview, store: store))
            .onTapGesture { store.showCard?(widget) }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { store.showCard?(widget) }
            .contextMenu {
                if let app = store.assistant(widget) {
                    Button(tr("Öne getir", "Bring to front", "Traer al frente")) {
                        store.open(.file(app.url))
                    }
                    Divider()
                }
                Divider()
                Picker(tr("Görünürlük", "Visibility", "Visibilidad"), selection: $store.config.visibility) {
                    ForEach(VisibilityRule.allCases, id: \.self) { rule in Text(rule.label).tag(rule) }
                }
                Toggle(tr("Büyütme", "Magnification", "Ampliación"), isOn: $store.config.magnify)
                Divider()
                Button(tr("Widget’ı kaldır", "Remove widget", "Quitar widget")) {
                    store.config.active.remove(key)
                }
                Button(tr("Widget’ları düzenle…", "Edit widgets…", "Editar widgets…")) {
                    store.page = 1
                    store.openSettings?()
                }
            }
        } else if let pin = space.pins.first(where: { $0.id.uuidString == key }) {
            Launcher(
                store: store, pin: pin, size: m.size, pinned: true, zoom: lens.scale(key),
                preview: preview)
        }
    }

    private func menu(_ m: Metrics, size: CGFloat) -> some View {
        Menu {
            Button(tr("DockDock ayarları…", "DockDock settings…", "Ajustes de DockDock…")) {
                store.openSettings?()
            }
            Button(tr("Simgeleri sırala…", "Reorder icons…", "Ordenar iconos…")) {
                store.page = 0
                store.openSettings?()
            }
            Button(tr("Widget ekle…", "Add widgets…", "Añadir widgets…")) {
                store.page = 1
                store.openSettings?()
            }
            Divider()
            ForEach(store.config.spaces) { item in
                Button {
                    store.config.selected = item.id
                } label: {
                    Label(item.name, systemImage: item.id == space.id ? "checkmark" : item.symbol)
                }
            }
            Divider()
            Button(tr("Tema galerisini aç…", "Browse themes…", "Explorar temas…")) {
                store.page = 2
                store.openSettings?()
            }
            Menu(tr("Tema", "Theme", "Tema")) {
                ForEach(Theme.allCases, id: \.self) { theme in
                    Button(theme.title) {
                        store.config.active.customFinish = nil
                        store.config.active.theme = theme
                    }
                }
            }
            Button(tr("Çık", "Quit", "Salir")) { NSApp.terminate(nil) }
        } label: {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: size, height: size)
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).frame(
            width: m.size, height: size
        ).help(space.name)
    }

    private func separator(_ m: Metrics) -> some View {
        Capsule().fill(space.theme.ink.opacity(0.28))
            .frame(width: m.vertical ? m.size * 0.76 : 1, height: m.vertical ? 1 : m.size * 0.76)
            .frame(width: m.vertical ? m.size : 10, height: m.vertical ? 10 : m.size)
            .contentShape(Rectangle()).help(
                tr("Boyut için sürükle", "Drag to resize", "Arrastra para cambiar de tamaño")
            )
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .onChanged { value in
                        if resizing == nil { resizing = space.size }
                        let delta =
                            m.vertical
                            ? (edge == .right ? -1 : 1) * value.translation.width
                            : -value.translation.height
                        store.config.active.size = max(32, min(68, ((resizing ?? 48) + delta).rounded()))
                    }.onEnded { _ in resizing = nil }
            )
            .contextMenu {
                Picker(tr("Görünürlük", "Visibility", "Visibilidad"), selection: $store.config.visibility) {
                    ForEach(VisibilityRule.allCases, id: \.self) { rule in Text(rule.label).tag(rule) }
                }
                Toggle(tr("Büyütme", "Magnification", "Ampliación"), isOn: $store.config.magnify)
                Divider()
                ForEach(Edge.allCases, id: \.self) { side in
                    Button(side.title) { store.config.edge = side }
                }
                Divider()
                Button(tr("Ayarlar…", "Settings…", "Ajustes…")) { store.openSettings?() }
            }
    }
}
