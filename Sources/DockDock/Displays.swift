import Combine
import SwiftUI

struct DisplayLayout: Codable, Equatable {
    var space: UUID?
    var edge: Edge
    var offset: Double
}
extension NSScreen {
    var stableKey: String {
        guard let id = displayID else { return localizedName }
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return String(id) }
        return CFUUIDCreateString(nil, uuid) as String
    }
}
extension Configuration {
    func projected(on key: String, id: UInt32) -> Self {
        var copy = self
        copy.displayID = id
        if let layout = displayLayouts?[key] {
            if let value = layout.space, spaces.contains(where: { $0.id == value }) { copy.selected = value }
            copy.edge = layout.edge
            copy.offset = layout.offset
        }
        return copy
    }
    mutating func changeDisplay(_ key: String, _ edit: (inout DisplayLayout) -> Void) {
        var map = displayLayouts ?? [:]
        var layout = map[key] ?? DisplayLayout(edge: edge, offset: offset)
        edit(&layout)
        map[key] = layout
        displayLayouts = map
    }
    mutating func merge(_ child: Self, previous: Self, key: String) {
        // An edit queued by a secondary dock must not restore a removed workspace
        // or roll back a different workspace edited on the primary screen.
        if child.spaces != previous.spaces {
            for space in child.spaces {
                guard let before = previous.spaces.first(where: { $0.id == space.id }),
                    before != space, let i = spaces.firstIndex(where: { $0.id == space.id }),
                    spaces[i] == before
                else { continue }
                spaces[i] = space
            }
        }
        if child.selected != previous.selected { changeDisplay(key) { $0.space = child.selected } }
        if child.edge != previous.edge { changeDisplay(key) { $0.edge = child.edge } }
        if child.offset != previous.offset { changeDisplay(key) { $0.offset = child.offset } }
        if child.magnify != previous.magnify { magnify = child.magnify }
        if child.visibility != previous.visibility { visibility = child.visibility }
        if child.windowLayout != previous.windowLayout { windowLayout = child.windowLayout }
        if child.historyEnabled != previous.historyEnabled { historyEnabled = child.historyEnabled }
    }
}

struct DisplayOptions: View {
    @ObservedObject var store: Store
    @State private var screens = NSScreen.screens
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(
                tr(
                    "Her ekranda Dock göster", "Show a dock on every display",
                    "Mostrar el Dock en cada pantalla"), isOn: $store.config.allDisplays.defaultFalse)
            if store.config.allDisplays == true {
                let base = screens.first { $0.displayID == store.config.displayID } ?? screens.first
                if screens.count < 2 {
                    Text(
                        tr(
                            "İkinci ekran bağlandığında düzeni buradan seçebilirsin.",
                            "Connect another display to configure its dock.",
                            "Conecta otra pantalla para configurar su Dock.")
                    ).font(.callout).foregroundStyle(.secondary)
                }
                ForEach(screens.filter { $0 != base }, id: \.stableKey) { screen in
                    let key = screen.stableKey
                    let layout = store.config.displayLayouts?[key]
                    VStack(alignment: .leading) {
                        Text(screen.localizedName).font(.headline)
                        Picker(
                            tr("Çalışma alanı", "Workspace", "Espacio"),
                            selection: Binding(
                                get: { layout?.space },
                                set: { value in store.config.changeDisplay(key) { $0.space = value } })
                        ) {
                            Text(tr("Ana ekranı izle", "Follow main dock", "Seguir el Dock principal")).tag(
                                UUID?.none)
                            ForEach(store.config.spaces) { space in Text(space.name).tag(Optional(space.id)) }
                        }
                        Picker(
                            tr("Kenar", "Edge", "Borde"),
                            selection: Binding(
                                get: { layout?.edge ?? store.config.edge },
                                set: { value in store.config.changeDisplay(key) { $0.edge = value } })
                        ) {
                            ForEach(Edge.allCases, id: \.self) { Text($0.title).tag($0) }
                        }.pickerStyle(.segmented)
                        Slider(
                            value: Binding(
                                get: { layout?.offset ?? store.config.offset },
                                set: { value in store.config.changeDisplay(key) { $0.offset = value } }),
                            in: 0...80, step: 2
                        ) {
                            Text(tr("Boşluk", "Gap", "Margen"))
                        }
                    }.padding(12).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }.onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
        ) { _ in screens = NSScreen.screens }
    }
}

extension Store {
    // The primary store owns persistence, clipboard polling, streams of data and timers.
    func share(with root: Store) {
        assistantMonitor = root.assistantMonitor
        weather = root.weather
        media = root.media
        tools = root.tools
        signals = root.signals
        doki = root.doki
        metrics = root.metrics
        history = root.history
        audio = root.audio
        reminders = root.reminders
        activity = root.activity
        bind(\.scratch, \.$scratch, to: root)
        bind(\.focus, \.$focus, to: root)
        bind(\.waterCount, \.$waterCount, to: root)
        bind(\.waterDay, \.$waterDay, to: root)
        bind(\.elapsed, \.$elapsed, to: root)
        bind(\.stopwatchStart, \.$stopwatchStart, to: root)
        bind(\.colorHex, \.$colorHex, to: root)
    }
    private func bind<Value: Equatable>(
        _ key: ReferenceWritableKeyPath<Store, Value>,
        _ updates: KeyPath<Store, Published<Value>.Publisher>, to root: Store
    ) {
        self[keyPath: key] = root[keyPath: key]
        // Ignore superseded values and unrelated changes on the other screen.
        func route(from sender: Store, to target: Store) {
            sender[keyPath: updates].dropFirst().receive(on: RunLoop.main)
                .sink { [weak sender, weak target] value in
                    guard let sender, let target, sender[keyPath: key] == value,
                        target[keyPath: key] != value
                    else { return }
                    target[keyPath: key] = value
                }.store(in: &bindings)
        }
        route(from: root, to: self)
        route(from: self, to: root)
    }
}
