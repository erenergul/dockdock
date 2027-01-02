import ScreenCaptureKit
import SwiftUI

enum SwitcherLayout: String, Codable, CaseIterable {
    case list, compact, cards, grid, icons, stage

    var label: String {
        switch self {
        case .list: tr("Liste", "List", "Lista")
        case .compact: tr("Sıkı", "Compact", "Compacto")
        case .cards: tr("Kartlar", "Cards", "Tarjetas")
        case .grid: tr("Izgara", "Grid", "Cuadrícula")
        case .icons: tr("Simgeler", "Icons", "Iconos")
        case .stage: tr("Odaklı", "Spotlight", "Destacada")
        }
    }

    var symbol: String {
        switch self {
        case .list: "list.bullet.rectangle"
        case .compact: "list.bullet"
        case .cards: "rectangle.grid.2x2"
        case .grid: "square.grid.3x3"
        case .icons: "square.grid.4x3.fill"
        case .stage: "rectangle.bottomthird.inset.filled"
        }
    }
    // Dense layouts share one preview that follows the selection.
    func selectedPreviewHeight(_ mode: PreviewMode) -> CGFloat? {
        switch self {
        case .stage: return 150
        case .compact, .icons: return mode == .off ? nil : 112
        case .list, .cards, .grid: return nil
        }
    }

    var columns: Int {
        switch self {
        case .list, .compact, .stage: 1
        case .cards: 2
        case .grid: 3
        case .icons: 4
        }
    }

    func move(_ index: Int, count: Int, by shift: Int) -> Int {
        guard count > 0 else { return 0 }
        if columns > 1, abs(shift) == columns {
            let column = index % columns
            let last = column + (count - column - 1) / columns * columns
            if index + shift >= count { return column }
            if index + shift < 0 { return last }
        }
        return ((index + shift) % count + count) % count
    }
}

struct LayoutSelector: View {
    @ObservedObject var store: Store
    var body: some View {
        HStack(spacing: 4) {
            ForEach(SwitcherLayout.allCases, id: \.self) { style in
                let selected = (store.config.windowLayout ?? .list) == style
                Button {
                    store.config.windowLayout = style
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: style.symbol).font(.system(size: 15)).frame(height: 18)
                        Text(style.label).font(.system(size: 11, weight: .medium)).lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }.padding(.vertical, 7).frame(maxWidth: .infinity)
                        .background(
                            .primary.opacity(selected ? 0.18 : 0.045),
                            in: RoundedRectangle(cornerRadius: 9)
                        )
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct WindowList: View {
    #if DEBUG
        @MainActor static weak var testFeed: WindowFeed?
    #endif
    struct Entry: Identifiable {
        let app: NSRunningApplication
        let card: WindowCard
        var id: CGWindowID { card.id }
        var name: String { app.localizedName ?? "—" }
        var label: String { card.label(for: app.localizedName ?? "") }
    }
    @ObservedObject var store: Store
    @State private var entries: [Entry] = []
    @State private var selection = 0
    @State private var visible: [CGWindowID] = []
    @FocusState private var focused: Bool
    @State private var previewProblem: PreviewProblem?

    @MainActor private func refresh() async {
        guard store.popover == Widget.windows.rawValue, !Task.isCancelled else { return }
        previewProblem = nil
        #if DEBUG
            if CommandLine.arguments.contains("--preview") {
                if CommandLine.arguments.contains("--live-test"),
                    let window = NSApp.windows.first(where: { $0.title == "DockDock" && $0.isVisible })
                {
                    let id = CGWindowID(window.windowNumber)
                    entries = [
                        Entry(
                            app: .current,
                            card: WindowCard(id: id, name: "DockDock", frame: window.frame, image: nil))
                    ]
                    await attachSources()
                    Self.testFeed = entries.first?.card.feed
                    return
                }
                if CommandLine.arguments.contains("--studio") {
                    entries = [
                        "Takvim", "Kod araçları", "Dünya saati", "Temalar", "Kısayollar", "Notlar",
                    ].enumerated().map { i, title in
                        let mock = VStack(alignment: .leading, spacing: 8) {
                            Label(
                                title,
                                systemImage: [
                                    "calendar", "chevron.left.forwardslash.chevron.right", "clock",
                                    "paintpalette", "link", "note.text",
                                ][i]
                            ).font(.headline)
                            ForEach([125, 82, 105], id: \.self) { n in
                                Capsule().fill(.white.opacity(0.32)).frame(width: CGFloat(n), height: 5)
                            }
                        }.foregroundStyle(.white).padding(15).frame(width: 178, height: 102)
                            .background(
                                LinearGradient(
                                    colors: [
                                        Theme.allCases[i].palette[1], Theme.allCases[i].palette[4],
                                    ], startPoint: .topLeading, endPoint: .bottomTrailing))
                        let renderer = ImageRenderer(content: mock)
                        renderer.scale = 2
                        return Entry(
                            app: .current,
                            card: WindowCard(
                                id: CGWindowID(i + 1), name: title, frame: .zero, image: renderer.cgImage
                            ))
                    }
                }
                return
            }
        #endif
        let owner = ProcessInfo.processInfo.processIdentifier
        let list =
            CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        entries = list.compactMap { info -> Entry? in
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != owner,
                let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular,
                let id = info[kCGWindowNumber as String] as? CGWindowID,
                info[kCGWindowLayer as String] as? Int == 0,
                let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                let rect = CGRect(dictionaryRepresentation: bounds), rect.width >= 90, rect.height >= 60
            else { return nil }
            let name = info[kCGWindowName as String] as? String ?? ""
            return Entry(app: app, card: WindowCard(id: id, name: name, frame: rect, image: nil))
        }
        if !entries.indices.contains(selection) { selection = 0 }
        await attachSources()
    }

    @MainActor private func attachSources() async {
        guard captureMode != .off, !Task.isCancelled, !entries.isEmpty else { return }
        guard CGPreflightScreenCaptureAccess() else {
            previewProblem = .permission
            return
        }
        guard
            let content = try? await SCShareableContent.excludingDesktopWindows(
                true, onScreenWindowsOnly: true)
        else {
            if !Task.isCancelled { previewProblem = .unavailable }
            return
        }
        guard !Task.isCancelled else { return }
        let updated = Self.matchSources(entries, windows: content.windows)
        if !updated.contains(where: { $0.card.feed.source != nil }) { previewProblem = .unavailable }
        entries = updated
    }

    // Match metadata for the whole list, including items reached by scrolling.
    // Only visible thumbnails (or the selected one) start capturing pixels.
    @MainActor static func matchSources(_ entries: [Entry], windows: [SCWindow]) -> [Entry] {
        var sources: [CGWindowID: SCWindow] = [:]
        for window in windows where window.isOnScreen && window.windowLayer == 0 {
            sources[window.windowID] = window
        }
        return entries.map { item in
            guard let window = sources[item.id],
                window.owningApplication?.processID == item.app.processIdentifier
            else { return item }
            let card = WindowCard(
                id: item.id, name: window.title ?? item.card.name, frame: window.frame,
                image: nil, source: window)
            return Entry(app: item.app, card: card)
        }
    }

    private var captureMode: PreviewMode {
        guard store.popover == Widget.windows.rawValue else { return .off }
        return store.config.switcherMode
    }

    private func choose(_ entry: Entry) {
        store.popover = nil
        entry.app.activate()
        if AXIsProcessTrusted() { PeekCards.raise(entry.card, in: entry.app) }
    }

    private var layout: SwitcherLayout { store.config.windowLayout ?? .list }
    private var selectedHeight: CGFloat? {
        layout.selectedPreviewHeight(previewProblem == nil ? captureMode : .off)
    }

    private var height: CGFloat {
        if entries.isEmpty { return 70 }
        let row: CGFloat
        switch layout {
        case .compact: row = 41
        case .list: row = store.config.switcherImages == true ? 72 : 56
        case .grid: row = 104
        case .icons: row = 82
        case .cards: row = 137
        case .stage: row = 41
        }
        return min(
            selectedHeight.map { 271 - $0 } ?? 288,
            CGFloat((entries.count + layout.columns - 1) / layout.columns) * row)
    }

    private func move(_ amount: Int) {
        selection = layout.move(selection, count: entries.count, by: amount)
    }

    @ViewBuilder private func icon(_ entry: Entry, size: CGFloat) -> some View {
        if let image = entry.app.icon {
            Image(nsImage: image).resizable().scaledToFit().frame(width: size, height: size)
        } else {
            Image(systemName: "macwindow").font(.system(size: size * 0.7)).frame(
                width: size, height: size)
        }
    }

    private func preview(_ entry: Entry, height: CGFloat) -> some View {
        let selected = entries.indices.contains(selection) ? entries[selection].id : nil
        let mode = VisibleWindows.mode(
            for: entry.id, visible: selectedHeight != nil ? [entry.id] : visible,
            preferred: selected, setting: captureMode)
        return WindowThumbnail(feed: entry.card.feed, mode: entry.card.feed.source == nil ? .off : mode) {
            icon(entry, size: min(height * 0.75, 60))
        }.id(ObjectIdentifier(entry.card.feed)).frame(maxWidth: .infinity).frame(height: height)
    }

    @ViewBuilder private func cell(_ entry: Entry, selected: Bool) -> some View {
        switch layout {
        case .compact, .stage:
            HStack(spacing: 9) {
                icon(entry, size: 22)
                Text(entry.name).fontWeight(.medium)
                Text(entry.card.name).opacity(0.7).truncationMode(.middle)
                Spacer(minLength: 0)
                if selected { Image(systemName: "return").font(.caption) }
            }.frame(height: 25).padding(.horizontal, 3)
        case .list:
            HStack(spacing: 10) {
                if entry.card.feed.sample != nil || captureMode != .off {
                    preview(entry, height: 48).frame(width: 78)
                } else {
                    icon(entry, size: 34)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name).fontWeight(.semibold)
                    if !entry.card.name.isEmpty { Text(entry.card.name).font(.callout).opacity(0.7) }
                }
                Spacer()
                if selected { Image(systemName: "return") }
            }.frame(height: store.config.switcherImages == true ? 54 : 38)
        case .cards, .grid:
            VStack(spacing: 5) {
                preview(entry, height: layout == .cards ? 79 : 64)
                Text(entry.card.name.isEmpty ? entry.name : entry.card.name).font(
                    .callout.weight(.medium))
                if layout == .cards { Text(entry.name).font(.caption).opacity(0.65) }
            }
        case .icons:
            VStack(spacing: 5) {
                icon(entry, size: 42)
                Text(entry.name).font(.caption)
            }.frame(maxWidth: .infinity)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LayoutSelector(store: store)
            if let previewProblem, captureMode != .off {
                Button {
                    store.popover = nil
                    store.page = 3
                    store.openSettings?()
                } label: {
                    Label(previewProblem.message, systemImage: "exclamationmark.circle")
                        .font(.callout)
                }
            }
            if let selectedHeight, entries.indices.contains(selection) {
                preview(entries[selection], height: selectedHeight)
                    .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
            }
            if entries.isEmpty {
                Text(tr("Görünür pencere yok", "No visible windows", "Sin ventanas visibles"))
                    .frame(maxWidth: .infinity, minHeight: 70)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(
                            columns: Array(
                                repeating: GridItem(.flexible(), spacing: 6), count: layout.columns),
                            spacing: 6
                        ) {
                            ForEach(Array(entries.enumerated()), id: \.element.id) { i, item in
                                Button {
                                    choose(item)
                                } label: {
                                    cell(item, selected: i == selection)
                                        .lineLimit(1).padding(5).frame(maxWidth: .infinity)
                                        .background(
                                            .primary.opacity(i == selection ? 0.18 : 0.055),
                                            in: RoundedRectangle(cornerRadius: 10)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .strokeBorder(
                                                    store.config.active.theme.tint.opacity(
                                                        i == selection ? 0.86 : 0))
                                        )
                                        .contentShape(Rectangle())
                                }.buttonStyle(.plain).id(i)
                                    .contextMenu {
                                        WindowCommands(card: item.card, app: item.app) { store.popover = nil }
                                    }
                                    .reportVisibleWindow(item.id)
                                    .onContinuousHover {
                                        if case .active = $0, selection != i { selection = i }
                                    }
                                    .accessibilityLabel(Text(verbatim: item.label))
                                    .accessibilityValue(Text(verbatim: "\(i + 1) / \(entries.count)"))
                                    .accessibilityAddTraits(i == selection ? .isSelected : [])
                                    .help(item.label)
                            }
                        }
                    }.frame(height: height)
                        .coordinateSpace(name: "previewViewport")
                        .onPreferenceChange(VisibleWindows.self) { visible = $0 }
                        .onChange(of: selection) { _, value in proxy.scrollTo(value) }
                        .onChange(of: layout) { _, _ in proxy.scrollTo(selection) }
                }
                if layout == .icons, entries.indices.contains(selection) {
                    let selected = entries[selection]
                    Text(selected.card.name.isEmpty ? selected.name : selected.card.name)
                        .frame(maxWidth: .infinity).lineLimit(1).font(.callout)
                }
            }
            Text(
                tr(
                    "Ok tuşlarıyla seç   ↩ Aç   Esc Kapat", "Arrows to select   ↩ Open   Esc Close",
                    "Flechas: elegir   ↩ Abrir   Esc Cerrar")
            )
            .font(.caption).opacity(0.8)
            if !AXIsProcessTrusted() {
                Text(
                    tr(
                        "Erişilebilirlik izni olmadan uygulama öne gelir.",
                        "Without Accessibility permission the app comes forward.",
                        "Sin permiso de Accesibilidad se activa la app.")
                )
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .task(id: captureMode) { await refresh() }
        .focusable().focused($focused).focusEffectDisabled()
        .onAppear { focused = true }
        .onChange(of: store.windowStep) { _, _ in move(1) }
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .return]) { press in
            guard entries.indices.contains(selection) else { return .ignored }
            switch press.key {
            case .return: choose(entries[selection])
            case .upArrow: move(-layout.columns)
            case .downArrow: move(layout.columns)
            case .leftArrow: move(-1)
            default: move(1)
            }
            return .handled
        }
    }
}
