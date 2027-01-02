import Foundation

func tr(_ turkish: String, _ english: String, _ spanish: String) -> String {
    switch Language.current {
    case "tr": turkish
    case "es": spanish
    default: english
    }
}

enum Theme: String, Codable, CaseIterable {
    case glass, liquidGlass, black, aurora, blossom, pixel, studio, dusk, lagoon, coral, frost, kelp, cinder,
        eclipse,
        alpine
    case neonRain, lofiRoom, deepSpace, ocean, mono, holo, forest, pure, classic, dynamic
    var title: String {
        switch self {
        case .neonRain: tr("Neon Yağmur", "Neon Rain", "Lluvia neón")
        case .lofiRoom: tr("Lo-Fi Oda", "Lo-Fi Room", "Cuarto Lo-Fi")
        case .deepSpace: tr("Derin Uzay", "Deep Space", "Espacio")
        case .ocean: tr("Okyanus", "Ocean", "Océano")
        case .mono: tr("Tek Renk", "Monochrome", "Monocromo")
        case .holo: tr("Holografik", "Holographic", "Holográfico")
        case .forest: tr("Orman", "Forest", "Bosque")
        case .pure: tr("Duru Cam", "Pure Glass", "Cristal puro")
        case .classic: tr("Retro Mac", "Retro Mac", "Retro Mac")
        case .dynamic: tr("Dinamik", "Dynamic", "Dinámico")
        case .kelp: tr("Yosun", "Kelp", "Algas")
        case .cinder: tr("Köz", "Cinder", "Brasas")
        case .eclipse: tr("Tutulma", "Eclipse", "Eclipse")
        case .alpine: tr("Zirve", "Alpine", "Cumbre")
        case .liquidGlass: "Liquid Glass"
        case .glass: tr("Cam", "Glass", "Cristal")
        case .black: tr("Gece", "Midnight", "Medianoche")
        case .aurora: tr("Kutup Işıkları", "Aurora", "Aurora")
        case .blossom: tr("Sakura", "Blossom", "Floración")
        case .pixel: tr("Piksel", "Pixel", "Píxel")
        case .studio: tr("Plak", "Vinyl", "Vinilo")
        case .dusk: tr("Alacakaranlık", "Twilight", "Crepúsculo")
        case .lagoon: tr("Lagün", "Lagoon", "Laguna")
        case .coral: tr("Mercan", "Coral", "Coral")
        case .frost: tr("Kırağı", "Frost", "Escarcha")
        }
    }
}

enum Widget: Hashable, Codable {
    case music, date, clock, weather, water, focus, memory, battery, quick, downloads, color, note,
        disk, cpu, rings, network, clipboard, windows, developers, codex, antigravity, shelf, reminders,
        audio, claude, folders
    case custom(UUID)
    case tool(DockTool)

    private static let builtins: [(String, Widget)] = [
        ("music", .music),
        ("date", .date),
        ("clock", .clock),
        ("weather", .weather),
        ("water", .water),
        ("focus", .focus),
        ("memory", .memory),
        ("battery", .battery),
        ("quick", .quick),
        ("downloads", .downloads),
        ("color", .color),
        ("note", .note),
        ("disk", .disk),
        ("cpu", .cpu),
        ("rings", .rings),
        ("network", .network),
        ("clipboard", .clipboard),
        ("windows", .windows),
        ("developers", .developers),
        ("codex", .codex),
        ("antigravity", .antigravity),
        ("shelf", .shelf),
        ("reminders", .reminders),
        ("audio", .audio),
        ("claude", .claude),
        ("folders", .folders),
    ]
    static let allCases = builtins.map { $0.1 } + DockTool.allCases.map(Widget.tool)

    init?(rawValue: String) {
        if let tool = DockTool(rawValue: rawValue) {
            self = .tool(tool)
        } else if let widget = Self.builtins.first(where: { $0.0 == rawValue })?.1 {
            self = widget
        } else if rawValue.hasPrefix("custom:"), let id = UUID(uuidString: String(rawValue.dropFirst(7))) {
            self = .custom(id)
        } else {
            return nil
        }
    }

    var rawValue: String {
        if case .tool(let tool) = self { return tool.rawValue }
        if case .custom(let id) = self { return "custom:" + id.uuidString }
        return Self.builtins.first { $0.1 == self }!.0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let value = Widget(rawValue: try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown widget")
        }
        self = value
    }
    var title: String {
        switch self {
        case .tool(let tool): tool.title
        case .custom: tr("Özel widget", "Custom widget", "Widget personalizado")
        case .music: tr("Şimdi çalıyor", "Now playing", "En reproducción")
        case .weather: tr("Hava durumu", "Weather", "Tiempo")
        case .water: tr("Su takibi", "Water", "Agua")
        case .quick: tr("Kestirmeler", "Quick actions", "Acciones rápidas")
        case .reminders: tr("Anımsatıcılar", "Reminders", "Recordatorios")
        case .audio: tr("Ses karıştırıcı", "Audio mixer", "Mezclador")
        case .claude: "Claude Code"
        case .folders: tr("Klasörler", "Folders", "Carpetas")
        case .shelf: tr("Dosya Rafı", "File Shelf", "Bandeja de archivos")
        case .downloads: tr("İndirilenler", "Downloads", "Descargas")
        case .color: tr("Renk seçici", "Color picker", "Selector de color")
        case .note: tr("Hızlı not", "Quick note", "Nota rápida")
        case .disk: tr("Depolama", "Storage", "Almacenamiento")
        case .clock: tr("Saat", "Clock", "Reloj")
        case .date: tr("Takvim", "Calendar", "Calendario")
        case .focus: tr("Odak", "Focus", "Concentración")
        case .battery: tr("Pil", "Battery", "Batería")
        case .clipboard: tr("Pano geçmişi", "Clipboard history", "Historial del portapapeles")
        case .codex: "Codex"
        case .antigravity: "Antigravity"
        case .developers: tr("Kod araçları", "Developer apps", "Apps de desarrollo")
        case .windows: tr("Pencere değiştirici", "Window switcher", "Selector de ventanas")
        case .cpu: tr("CPU grafiği", "CPU graph", "Gráfico de CPU")
        case .rings: tr("Sistem halkaları", "System rings", "Anillos del sistema")
        case .network: tr("Ağ hızı", "Network speed", "Velocidad de red")
        case .memory: tr("Bellek", "Memory", "Memoria")
        }
    }
    var symbol: String {
        switch self {
        case .tool(let tool): tool.symbol
        case .custom: "square.grid.2x2"
        case .music: "music.note"
        case .weather: "cloud.sun.fill"
        case .water: "drop.fill"
        case .quick: "switch.2"
        case .reminders: "checklist"
        case .audio: "speaker.wave.2.fill"
        case .claude: "asterisk"
        case .folders: "folder.fill"
        case .shelf: "tray.full.fill"
        case .downloads: "arrow.down.circle.fill"
        case .color: "eyedropper"
        case .note: "note.text"
        case .disk: "internaldrive"
        case .clock: "clock"
        case .date: "calendar"
        case .focus: "timer"
        case .battery: "battery.75percent"
        case .codex: "terminal.fill"
        case .antigravity: "sparkles"
        case .developers: "chevron.left.forwardslash.chevron.right"
        case .windows: "macwindow.on.rectangle"
        case .clipboard: "doc.on.clipboard"
        case .cpu: "cpu"
        case .rings: "circle.circle"
        case .network: "arrow.up.arrow.down"
        case .memory: "memorychip"
        }
    }
}

struct Pin: Codable, Identifiable, Equatable {
    var id = UUID()
    var url: URL
    var title: String
    var customIcon: URL?
    var runningKey: String { "running:" + url.standardizedFileURL.path }

    static func web(_ text: String, title: String = "") -> Pin? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: input, encodingInvalidCharacters: false),
            ["https", "http"].contains(url.scheme?.lowercased() ?? ""),
            let host = url.host, !host.isEmpty, url.user == nil, url.password == nil
        else { return nil }
        let label = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return Pin(url: url, title: label.isEmpty ? host : label)
    }

    var safeToOpen: Bool {
        url.isFileURL
            ? (url.host ?? "").isEmpty && url.path.hasPrefix("/") : Self.web(url.absoluteString) != nil
    }
}

struct Space: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var symbol: String
    var theme: Theme
    var customFinish: ThemeFinish?
    var glassTransparency: Double?
    var transparency: Double {
        get { min(1, max(0, glassTransparency ?? 0.68)) }
        set { glassTransparency = min(1, max(0, newValue)) }
    }
    var pins: [Pin] = []
    var widgets: [Widget] = [.clock]
    var size: Double = 48
    var order: [String]?
    var showTrash: Bool?
    var pack: IconPack?
    var pet: Companion?
    var developerPresetApplied: Bool?
    var assistantPresetApplied: Bool?
    var shortcutDigit: Int?
    var creations: [PersonalWidget]?
    var shelf: [URL]?
    var keys: [String] { layoutKeys.filter { !$0.hasPrefix("running:") } }

    // Positions of unpinned apps survive relaunches but never create launchers on their own.
    private var layoutKeys: [String] {
        let base = pins.map { $0.id.uuidString } + displayWidgets.map(\.rawValue)
        guard let order else { return base }
        let known = Set(base)
        var seen = Set<String>()
        return (order + base).filter {
            (known.contains($0) || $0.hasPrefix("running:")) && seen.insert($0).inserted
        }
    }

    func dockKeys(running: [Pin], developers: [DeveloperApp]) -> [String] {
        guard !running.isEmpty else { return visibleKeys(for: developers) }
        let visible = Set(visibleKeys(for: developers))
        let live = Dictionary(
            running.map { ($0.runningKey, $0.id.uuidString) }, uniquingKeysWith: { a, _ in a })
        var result = layoutKeys.compactMap { visible.contains($0) ? $0 : live[$0] }
        var included = Set(result)
        for app in running where included.insert(app.id.uuidString).inserted {
            result.append(app.id.uuidString)
        }
        return result
    }

    // Keep the untouched tail implicit so launching apps alone never changes a workspace.
    private func layout(through destination: String, running: [Pin]) -> [String] {
        var result = layoutKeys
        var known = Set(result)
        guard !known.contains(destination) else { return result }
        for app in running {
            let key = app.runningKey
            if known.insert(key).inserted { result.append(key) }
            if key == destination { break }
        }
        return result
    }

    @discardableResult
    mutating func place(_ key: String, at target: String, running: [Pin] = []) -> Bool {
        guard key != target else { return false }
        let permanent = Set(keys)
        func stored(_ id: String) -> String? {
            if permanent.contains(id) { return id }
            return running.first { $0.id.uuidString == id }?.runningKey
        }
        guard let source = stored(key), let destination = stored(target) else { return false }
        var result = layout(through: destination, running: running)
        if !result.contains(source) { result.append(source) }
        guard let from = result.firstIndex(of: source), let to = result.firstIndex(of: destination)
        else { return false }
        result.insert(result.remove(at: from), at: to)
        setLayout(result)
        return true
    }

    private mutating func setLayout(_ result: [String]) {
        order = result
        let positions = Dictionary(uniqueKeysWithValues: result.enumerated().map { ($0.element, $0.offset) })
        pins.sort { positions[$0.id.uuidString, default: .max] < positions[$1.id.uuidString, default: .max] }
    }

    mutating func pinRunning(_ pin: Pin, running: [Pin]) {
        guard pin.isApp, pin.safeToOpen, running.contains(pin),
            !pins.contains(where: { $0.id == pin.id || $0.url.standardized == pin.url.standardized })
        else { return }
        var layout = layout(through: pin.runningKey, running: running)
        guard let index = layout.firstIndex(of: pin.runningKey) else { return }
        layout[index] = pin.id.uuidString
        pins.append(pin)
        setLayout(layout)
    }

    mutating func unpin(_ pin: Pin, keepPosition: Bool) {
        if keepPosition && pin.isApp {
            var layout = layoutKeys.filter { $0 != pin.runningKey }
            if let i = layout.firstIndex(of: pin.id.uuidString) {
                layout[i] = pin.runningKey
                order = layout
            }
        }
        remove(pin.id.uuidString)
    }

    mutating func remove(_ key: String) {
        if let widget = Widget(rawValue: key) {
            if case .custom(let id) = widget, let i = creations?.firstIndex(where: { $0.id == id }) {
                creations?[i].pinned = false
            } else {
                widgets.removeAll { $0 == widget }
            }
        } else {
            pins.removeAll { $0.id.uuidString == key }
        }
        order?.removeAll { $0 == key }
    }

    // Accept only an internal drag belonging to this exact workspace.
    mutating func unpinDrop(_ payload: String) -> Bool {
        let prefix = "dockdock:" + id.uuidString + ":"
        guard payload.hasPrefix(prefix) else { return false }
        let key = String(payload.dropFirst(prefix.count))
        guard keys.contains(key) else { return false }
        remove(key)
        return true
    }

    mutating func toggle(_ widget: Widget) {
        if displayWidgets.contains(widget) {
            remove(widget.rawValue)
        } else if case .custom(let id) = widget {
            if let i = creations?.firstIndex(where: { $0.id == id }) { creations?[i].pinned = true }
        } else {
            widgets.append(widget)
        }
    }

    mutating func add(_ pin: Pin) {
        guard pin.safeToOpen, !pins.contains(where: { $0.url.standardized == pin.url.standardized })
        else { return }
        if order != nil {
            var updated = layoutKeys
            if pin.isApp, let index = updated.firstIndex(of: pin.runningKey) {
                updated[index] = pin.id.uuidString
                pins.append(pin)
                setLayout(updated)
                return
            }
            updated.insert(
                pin.id.uuidString,
                at: updated.firstIndex(where: { Widget(rawValue: $0) != nil }) ?? updated.count)
            order = updated
        }
        pins.append(pin)
    }

    mutating func move(_ id: UUID, by offset: Int) {
        guard let index = pins.firstIndex(where: { $0.id == id }),
            pins.indices.contains(index + offset)
        else { return }
        let other = pins[index + offset].id.uuidString
        var layout = layoutKeys
        if let a = layout.firstIndex(of: id.uuidString), let b = layout.firstIndex(of: other) {
            layout.swapAt(a, b)
            order = layout
        }
        pins.swapAt(index, index + offset)
    }
}

enum Edge: String, Codable, CaseIterable {
    case bottom, left, right
    var title: String {
        switch self {
        case .bottom: tr("Alt", "Bottom", "Abajo")
        case .left: tr("Sol", "Left", "Izquierda")
        case .right: tr("Sağ", "Right", "Derecha")
        }
    }
}

struct Configuration: Codable, Equatable {
    var spaces: [Space]
    var selected: UUID
    var edge: Edge = .bottom
    var offset: Double = 8
    var magnify = true
    var showRunning = true
    var autoHide = false
    var displayID: UInt32?
    var generation: Int? = 2
    var zoom: Double?
    var openEditorOnLaunch: Bool?
    var compactRunning: Bool?
    var numberShortcuts: Bool?
    var windowPreviews: Bool?
    var liveHover: Bool?
    var liveSwitcher: Bool?
    var voiceShortcut: Bool?
    var themeMotion: Bool?
    var hideFullScreen: Bool?
    var panelStyle: PanelStyle?
    var indicator: RunningMark?
    var indicatorRGB: Int?
    var magnifyNeighbors: Bool?
    var previewDelay: HoverDelay?
    var minimizeEffect: MinimizeEffect?
    var clockSeconds: Bool?
    var sampleSeconds: Int?
    var historyEnabled: Bool?
    var switcherShortcut: Bool?
    var switcherImages: Bool?
    var windowLayout: SwitcherLayout?
    var optionTab: Bool?
    var intelligentHide: Bool?
    var shortcutOverrides: [UInt32: KeyChord]?
    var displayLayouts: [String: DisplayLayout]?
    var allDisplays: Bool?
    var browseFolders: Bool?
    var taskAlerts: Bool?
    var hideFrontOnClick: Bool?
    var hoverTitles: Bool?
    var keyboardNav: Bool?
    var islandOrder: [String]?
    var islandMinimized: Bool?
    var islandRotate: Bool?
    var islandEnabled: Bool?
    var islandLive: Bool?
    var islandHover: Bool?
    var islandNotices: Bool?
    var islandPrivate: Bool?
    var index: Int { spaces.firstIndex(where: { $0.id == selected }) ?? 0 }
    var active: Space {
        get { spaces[index] }
        set { spaces[index] = newValue }
    }

    init(first: Space) {
        spaces = [first]
        selected = first.id
    }

    mutating func upgradeCodePreset() {
        for i in spaces.indices
        where spaces[i].symbol == "chevron.left.forwardslash.chevron.right"
            && ["Kod", "Code", "Código"].contains(spaces[i].name) && spaces[i].developerPresetApplied != true
        {
            if !spaces[i].widgets.contains(.developers) { spaces[i].widgets.append(.developers) }
            spaces[i].developerPresetApplied = true
        }
    }

    mutating func next() {
        selected = spaces[(index + 1) % spaces.count].id
    }

    mutating func removeActive() {
        guard spaces.count > 1 else { return }
        let old = index
        spaces.remove(at: old)
        selected = spaces[min(old, spaces.count - 1)].id
    }

    static func load(_ data: Data) throws -> Self {
        var config = try JSONDecoder().decode(Self.self, from: data)
        guard !config.spaces.isEmpty,
            Set(config.spaces.map(\.id)).count == config.spaces.count,
            config.spaces.allSatisfy({ space in
                !space.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && space.customFinish?.valid != false
                    && Set(space.pins.map(\.id)).count == space.pins.count
                    && Set(space.widgets).count == space.widgets.count
                    && space.widgets.allSatisfy { Widget.allCases.contains($0) }
                    && (space.creations ?? []).allSatisfy(\.valid)
                    && Set((space.creations ?? []).map(\.id)).count == (space.creations ?? []).count
                    && space.pins.allSatisfy(\.safeToOpen)
            })
        else { throw CocoaError(.fileReadCorruptFile) }
        if let interval = config.sampleSeconds, ![1, 2, 5, 10].contains(interval) {
            config.sampleSeconds = 2
        }
        if let overrides = config.shortcutOverrides,
            !overrides.allSatisfy({ KeyChord.validID($0.key) && $0.value.valid })
        {
            throw CocoaError(.fileReadCorruptFile)
        }
        if let layouts = config.displayLayouts, !layouts.values.allSatisfy({ (0...80).contains($0.offset) }) {
            throw CocoaError(.fileReadCorruptFile)
        }
        config.selected = config.active.id
        config.offset = min(80, max(0, config.offset))
        for i in config.spaces.indices {
            if let files = config.spaces[i].shelf {
                config.spaces[i].shelf = FileShelf.normalized(files)
            }
            if let level = config.spaces[i].glassTransparency { config.spaces[i].transparency = level }
            config.spaces[i].size = min(68, max(32, config.spaces[i].size))
        }
        if config.generation == nil {
            // Migrate only the original preset combinations. Never replace custom pins.
            for i in config.spaces.indices {
                let old = config.spaces[i]
                if old.symbol == "sun.max.fill", old.theme == .dusk, old.widgets == [.date, .clock] {
                    config.spaces[i].theme = .glass
                    config.spaces[i].widgets = [.music, .date, .clock, .weather, .water, .quick]
                } else if old.symbol == "briefcase.fill", old.theme == .lagoon,
                    old.widgets == [.focus, .clock]
                {
                    config.spaces[i].theme = .black
                    config.spaces[i].widgets = [.date, .focus, .clock, .note, .water]
                } else if old.symbol.contains("chevron.left"), old.theme == .coral,
                    old.widgets == [.memory, .battery]
                {
                    config.spaces[i].theme = .pixel
                    config.spaces[i].widgets = [.memory, .battery, .disk, .color, .clock]
                }
            }
            config.generation = 2
        }
        if let rgb = config.indicatorRGB, !(0...0xffffff).contains(rgb) { config.indicatorRGB = nil }
        if let zoom = config.zoom { config.zoom = min(1.36, max(1.05, zoom)) }
        return config
    }
}

struct FocusTimer: Equatable, Codable {
    static let presets = [5, 15, 25, 50]
    private(set) var plan: SprintPlan?
    static func pomodoro(_ plan: SprintPlan, now: Date) -> Self {
        guard plan.valid else { return Self() }
        var timer = Self(minutes: plan.resting ? plan.rest : plan.focus, session: plan)
        timer.end = now.addingTimeInterval(timer.duration)
        return timer
    }
    private init(minutes: Int, session: SprintPlan) {
        self.minutes = minutes
        paused = Double(minutes * 60)
        plan = session
    }
    mutating func advance(at instant: Date) {
        guard var next = plan else { return }
        if !next.resting && next.round == next.rounds {
            self = Self()
            paused = 0
            return
        }
        if next.resting { next.round += 1 }
        next.resting.toggle()
        self = .pomodoro(next, now: instant)
    }
    let minutes: Int
    private(set) var end: Date?
    private var paused: TimeInterval
    private(set) var customSeconds: Int?
    init(seconds: Int) {
        let total = min(3600, max(1, seconds))
        minutes = total / 60
        customSeconds = total
        paused = Double(total)
    }
    var resetTimer: Self {
        if let customSeconds { return Self(seconds: customSeconds) }
        if let plan { return Self(seconds: min(plan.focus * 60, 3600)) }
        return Self(minutes: minutes)
    }
    var duration: TimeInterval { Double(customSeconds ?? minutes * 60) }
    private var validDuration: Bool {
        if let customSeconds {
            return plan == nil && (1...3600).contains(customSeconds) && minutes == customSeconds / 60
        }
        if let plan { return plan.valid && minutes == (plan.resting ? plan.rest : plan.focus) }
        return Self.presets.contains(minutes)
    }
    var finished: Bool { end == nil && paused == 0 }
    var inProgress: Bool { end != nil || (paused > 0 && paused < duration) }
    var status: String {
        if finished { return tr("Tamamlandı", "Complete", "Completar") }
        if end != nil && plan?.resting == true { return tr("Mola", "Break", "Descanso") }
        if end != nil { return tr("Odaklan", "Focusing", "En curso") }
        return inProgress ? tr("Duraklatıldı", "Paused", "En pausa") : tr("Hazır", "Ready", "Listo")
    }
    var action: String {
        if finished { return tr("Tekrar başlat", "Restart", "Reiniciar") }
        if end != nil { return tr("Duraklat", "Pause", "Pausa") }
        return inProgress ? tr("Devam et", "Resume", "Reanudar") : tr("Başlat", "Start", "Iniciar")
    }

    init(minutes: Int = 25) {
        self.minutes = Self.presets.contains(minutes) ? minutes : 25
        paused = Double(self.minutes * 60)
    }

    // Store a running session as a deadline. Paused sessions retain their exact remaining time.
    static func restore(_ data: Data?, at now: Date) -> Self {
        guard let data, var timer = try? JSONDecoder().decode(Self.self, from: data),
            timer.validDuration, timer.paused.isFinite,
            (0...timer.duration).contains(timer.paused)
        else { return Self() }
        if let end = timer.end, end.timeIntervalSince(now) > timer.duration {
            timer.end = now.addingTimeInterval(timer.duration)
        }
        _ = timer.finishIfDue(at: now)
        return timer
    }

    func remaining(at now: Date) -> Int {
        Int(ceil(max(0, min(duration, end?.timeIntervalSince(now) ?? paused))))
    }

    func text(at now: Date) -> String {
        let value = remaining(at: now)
        return String(format: "%02d:%02d", value / 60, value % 60)
    }

    func fraction(at now: Date) -> Double { Double(remaining(at: now)) / duration }

    mutating func finishIfDue(at now: Date) -> Bool {
        guard let end, end <= now else { return false }
        if plan != nil {
            while let due = self.end, due <= now, plan != nil { advance(at: due) }
            return true
        }
        self.end = nil
        paused = 0
        return true
    }

    mutating func toggle(at now: Date) {
        if plan != nil, let end, end <= now {
            _ = finishIfDue(at: now)
            return
        }
        if let end, end > now {
            paused = min(duration, end.timeIntervalSince(now))
            self.end = nil
        } else {
            if end != nil || finished { paused = duration }
            end = now.addingTimeInterval(paused)
        }
    }
}

struct WorldTime {
    let hour: Int
    let minute: Int
    let day: Int
    var text: String { String(format: "%02d:%02d", hour, minute) }
    var isDay: Bool { (6..<19).contains(hour) }

    init(_ date: Date, zone: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .current
        let parts = calendar.dateComponents([.hour, .minute, .day], from: date)
        hour = parts.hour ?? 0
        minute = parts.minute ?? 0
        day = parts.day ?? 1
    }
}
