import Carbon.HIToolbox
import SwiftUI

struct DockShortcut: Equatable {
    static let signature: OSType = 0x444F_434B
    static let digits = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
        kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]
    let id: UInt32
    let key: Int
    let label: String
    var optionOnly = false
    var customMask: UInt32?
    var modifiers: UInt32 { customMask ?? UInt32(optionOnly ? optionKey : controlKey | optionKey) }
    var chord: KeyChord { KeyChord(key: key, mask: modifiers) }
    func actionName(_ config: Configuration) -> String {
        switch id {
        case 1: return tr("Sonraki çalışma alanı", "Next workspace", "Siguiente espacio")
        case 20: return Widget.clipboard.title
        case 21: return Widget.windows.title
        case 23: return DockTool.assistant.title
        case 22: return tr("Dock’ta gezin", "Navigate Dock", "Explorar el Dock")
        default: return config.spaces.first { $0.id == config.workspaceDigits[Int(id) - 1] }?.name ?? label
        }
    }

    func matches(_ keyCode: UInt16, flags: NSEvent.ModifierFlags) -> Bool {
        Int(keyCode) == key && !flags.contains(.function) && KeyChord.mask(flags) == modifiers
    }

    static func requested(_ config: Configuration) -> [Self] {
        var result = [Self(id: 1, key: kVK_ANSI_W, label: "⌃⌥W")]
        if config.historyEnabled == true { result.append(Self(id: 20, key: kVK_ANSI_V, label: "⌃⌥V")) }
        if config.switcherShortcut == true {
            let alt = config.optionTab == true
            result.append(Self(id: 21, key: kVK_Tab, label: alt ? "⌥Tab" : "⌃⌥Tab", optionOnly: alt))
        }
        if config.numberShortcuts == true {
            for n in config.workspaceDigits.keys.sorted() {
                result.append(Self(id: UInt32(1 + n), key: digits[n - 1], label: "⌃⌥\(n)"))
            }
        }
        if config.voiceShortcut == true { result.append(Self(id: 23, key: kVK_ANSI_A, label: "⌃⌥A")) }
        if config.keyboardNav == true { result.append(Self(id: 22, key: kVK_ANSI_D, label: "⌃⌥D")) }
        return result.map { item in
            guard let chord = config.shortcutOverrides?[item.id], chord.valid else { return item }
            return Self(id: item.id, key: chord.key, label: chord.label, customMask: chord.mask)
        }
    }
}

extension Configuration {
    // A missing digit follows the original ordering. Zero explicitly unbinds a workspace.
    var workspaceDigits: [Int: UUID] {
        var result: [Int: UUID] = [:]
        for space in spaces {
            if let n = space.shortcutDigit, (1...9).contains(n), result[n] == nil {
                result[n] = space.id
            }
        }
        for (index, space) in spaces.prefix(9).enumerated() where space.shortcutDigit == nil {
            if result[index + 1] == nil { result[index + 1] = space.id }
        }
        return result
    }

    mutating func assignDigit(_ number: Int, to id: UUID) {
        guard (0...9).contains(number), spaces.contains(where: { $0.id == id }) else { return }
        let current = workspaceDigits
        let previous = current.first { $0.value == id }?.key ?? 0
        for i in spaces.indices {
            let key = spaces[i].id
            if key == id {
                spaces[i].shortcutDigit = number
            } else if key == current[number] {
                spaces[i].shortcutDigit = previous
            } else {
                spaces[i].shortcutDigit = current.first { $0.value == key }?.key ?? 0
            }
        }
    }
}

struct WorkspaceKeys: View {
    @ObservedObject var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(
                tr("Çalışma alanı kısayolları", "Workspace shortcuts", "Atajos de espacios"),
                isOn: Binding(
                    get: { store.config.numberShortcuts == true },
                    set: { store.config.numberShortcuts = $0 })
            )
            if store.config.numberShortcuts == true {
                let mapping = store.config.workspaceDigits
                ForEach(store.config.spaces) { space in
                    HStack {
                        Label(space.name, systemImage: space.symbol)
                        Spacer()
                        Picker(
                            space.name,
                            selection: Binding(
                                get: { mapping.first { $0.value == space.id }?.key ?? 0 },
                                set: { store.config.assignDigit($0, to: space.id) })
                        ) {
                            Text(tr("Yok", "None", "Ninguno")).tag(0)
                            ForEach(1...9, id: \.self) { i in
                                Text(store.config.shortcutOverrides?[UInt32(1 + i)]?.label ?? "⌃⌥\(i)").tag(i)
                            }
                        }.labelsHidden().frame(width: 104)
                    }
                }
                Text(
                    tr(
                        "Kullanılan bir numara seçersen iki alanın kısayolları yer değiştirir.",
                        "Choosing an assigned number swaps the two shortcuts.",
                        "Al elegir un número asignado se intercambian los atajos.")
                ).font(.caption).foregroundStyle(.secondary)
            }
            if !store.unavailableKeys.isEmpty {
                HStack(spacing: 12) {
                    Label(
                        tr("Kullanılamayan kısayollar", "Unavailable shortcuts", "Atajos no disponibles")
                            + " · "
                            + store.unavailableKeys.joined(separator: ", "),
                        systemImage: "exclamationmark.triangle"
                    )
                    .foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(tr("Yeniden dene", "Retry", "Reintentar")) { store.retryKeys?() }
                }
            }
        }
    }
}

struct KeyChord: Codable, Equatable, Hashable {
    let key: Int
    let mask: UInt32
    static let allowed = UInt32(optionKey | controlKey | cmdKey | shiftKey)
    static func validID(_ id: UInt32) -> Bool { (1...10).contains(id) || [20, 21, 22, 23].contains(id) }
    static let names = [
        "A", "S", "D", "F", "H", "G", "Z", "X", "C", "V", "§", "B", "Q", "W", "E", "R", "Y", "T", "1", "2",
        "3", "4", "6", "5", "=", "9", "7", "-", "8", "0", "]", "O", "U", "[", "I", "P", "Return", "L", "J",
        "'", "K", ";", "\\", ",", "/", "N", "M", ".", "Tab", "Space", "`",
    ]
    var valid: Bool {
        Self.names.indices.contains(key) && mask & ~Self.allowed == 0
            && (mask & UInt32(controlKey | optionKey) != 0
                || mask & UInt32(cmdKey | shiftKey) == UInt32(cmdKey | shiftKey))
    }
    var label: String {
        let bits = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
        return bits.filter { mask & UInt32($0.0) != 0 }.map { $0.1 }.joined()
            + (Self.names.indices.contains(key) ? Self.names[key] : "?")
    }
    static func mask(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var value: UInt32 = 0
        if flags.contains(.option) { value |= UInt32(optionKey) }
        if flags.contains(.control) { value |= UInt32(controlKey) }
        if flags.contains(.command) { value |= UInt32(cmdKey) }
        if flags.contains(.shift) { value |= UInt32(shiftKey) }
        return value
    }
}
struct KeyEditor: View {
    @ObservedObject var store: Store
    @State private var expanded = false
    @State private var listening: UInt32?
    @State private var message = ""
    @State private var monitor: Any?
    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if listening != nil { store.suspendKeys?(false) }
        listening = nil
    }
    private func record(_ id: UInt32) {
        stop()
        listening = id
        store.suspendKeys?(true)
        message = tr(
            "Control veya Option ile bir tuşa bas. Esc ile iptal et.",
            "Press a key with Control or Option. Esc cancels.",
            "Pulsa una tecla con Control u Opción. Esc cancela.")
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let window = event.window, window.isKeyWindow else { return event }
            stop()
            message = ""
            if event.keyCode == 53 { return nil }
            let choice = KeyChord(key: Int(event.keyCode), mask: KeyChord.mask(event.modifierFlags))
            guard choice.valid else {
                message = tr("Desteklenmeyen tuş birleşimi.", "Unsupported shortcut.", "Atajo no compatible.")
                return nil
            }
            assign(choice, id: id)
            return nil
        }
    }
    private func assign(_ choice: KeyChord?, id: UInt32) {
        var updated = store.config
        var values = updated.shortcutOverrides ?? [:]
        values[id] = choice
        updated.shortcutOverrides = values
        let shortcuts = DockShortcut.requested(updated)
        guard Set(shortcuts.map(\.chord)).count == shortcuts.count else {
            message = tr(
                "Bu kısayol başka bir işleme atanmış.", "Shortcut already assigned.", "Atajo ya asignado.")
            return
        }
        store.config = updated
        message = ""
    }
    var body: some View {
        DisclosureGroup(
            tr("Kısayolları özelleştir", "Customize shortcuts", "Personalizar atajos"), isExpanded: $expanded
        ) {
            ForEach(DockShortcut.requested(store.config), id: \.id) { item in
                HStack {
                    Text(item.actionName(store.config))
                    Spacer()
                    Button(
                        listening == item.id ? tr("Tuşa bas…", "Press keys…", "Pulsa teclas…") : item.label
                    ) {
                        record(item.id)
                    }.frame(minWidth: 96)
                    Button {
                        assign(nil, id: item.id)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .disabled(store.config.shortcutOverrides?[item.id] == nil)
                    .accessibilityLabel(tr("Varsayılana dön", "Reset shortcut", "Restablecer atajo"))
                }
            }
            if !message.isEmpty { Text(message).foregroundStyle(.orange) }
        }.onDisappear { stop() }
            .onChange(of: expanded) {
                if !expanded {
                    stop()
                    message = ""
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                if listening != nil {
                    stop()
                    message = ""
                }
            }
    }
}

extension Store {
    // Match the visible workspace order. The keyboard list expands the +N group.
    func navigationMenu(target: AnyObject, action: Selector) -> NSMenu {
        let menu = NSMenu()
        let space = config.active
        let pins = Dictionary(uniqueKeysWithValues: space.pins.map { ($0.id.uuidString, $0) })
        func add(_ key: String, _ title: String, _ icon: NSImage?) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.representedObject = key
            item.target = target
            if let copy = icon?.copy() as? NSImage {
                copy.size = NSSize(width: 18, height: 18)
                item.image = copy
            }
        }
        func divide() {
            if menu.numberOfItems > 0 { menu.addItem(.separator()) }
        }
        for key in space.visibleKeys(for: developers) {
            if let pin = pins[key] {
                add(key, pin.title, image(pin))
            } else if let widget = Widget(rawValue: key) {
                let custom = space.creation(widget)
                add(
                    key, custom?.title ?? widget.title,
                    NSImage(
                        systemSymbolName: custom?.kind.symbol ?? widget.symbol, accessibilityDescription: nil)
                )
            }
        }
        let unpinned = additional
        if !unpinned.isEmpty {
            divide()
            for app in unpinned { add(app.id.uuidString, app.title, image(app)) }
        }
        if space.showTrash != false {
            divide()
            add(
                "trash", tr("Çöp Sepeti", "Trash", "Papelera"),
                NSImage(systemSymbolName: "trash", accessibilityDescription: nil))
        }
        divide()
        add(
            "settings", tr("DockDock ayarları…", "DockDock settings…", "Ajustes de DockDock…"),
            NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil))
        return menu
    }

    func openTrash() {
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: NSHomeDirectory() + "/.Trash")
    }
}
