import Combine
import IOKit.ps
import SwiftUI

extension Pin {
    static func file(_ url: URL) -> Pin {
        let display = FileManager.default.displayName(atPath: url.path)
        return Pin(url: url, title: display.hasSuffix(".app") ? String(display.dropLast(4)) : display)
    }

    var isApp: Bool { url.isFileURL && url.pathExtension.lowercased() == "app" }

    var icon: NSImage {
        if !url.isFileURL { return NSImage(systemSymbolName: "globe", accessibilityDescription: nil)! }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

extension Configuration {
    static func initial() -> Configuration {
        func apps(_ identifiers: [String]) -> [Pin] {
            identifiers.compactMap {
                NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple." + $0)
            }
            .map(Pin.file)
        }
        var start = Configuration(
            first: Space(
                name: tr("Günlük", "Everyday", "Diario"), symbol: "sun.max.fill", theme: .glass,
                pins: apps(["finder", "Safari", "MobileSMS", "mail", "Notes", "Music"]),
                widgets: [.music, .date, .clock, .weather, .water, .quick]))
        start.spaces.append(
            Space(
                name: tr("İş", "Work", "Trabajo"), symbol: "briefcase.fill", theme: .black,
                pins: apps(["finder", "mail", "iCal", "Notes", "reminders"]),
                widgets: [.date, .focus, .clock, .note, .water]))
        start.spaces.append(
            Space(
                name: tr("Kod", "Code", "Código"), symbol: "chevron.left.forwardslash.chevron.right",
                theme: .pixel,
                pins: apps(["finder", "Terminal", "dt.Xcode", "Safari", "ActivityMonitor"]),
                widgets: [.developers, .memory, .battery, .disk, .color, .clock],
                developerPresetApplied: true))
        start.includeAssistantWidgets()
        return start
    }
}

@MainActor
final class Store: ObservableObject {
    var bindings = Set<AnyCancellable>()
    var childChange: ((Configuration, Configuration) -> Void)?
    var syncing = false
    @Published var config: Configuration {
        didSet {
            if oldValue != config {
                if !syncing { childChange?(config, oldValue) }
                peek.close()
                // Updating the open shelf must not close or reposition the card.
                var before = oldValue
                before.active.shelf = config.active.shelf
                if before == config {
                    persist()
                    shelfChanged?()
                    return
                }
                if config.selected != oldValue.selected || config.edge != oldValue.edge
                    || config.active != oldValue.active || config.displayID != oldValue.displayID
                    || config.panelStyle != oldValue.panelStyle
                {
                    // The assistant is positioned on the screen independently of its tile.
                    if popover != Widget.tool(.assistant).rawValue || config.displayID != oldValue.displayID {
                        popover = nil
                    }
                }
                if config.active.widgets != oldValue.active.widgets && canWrite {
                    if config.active.widgets.contains(.weather) { weather.refresh() }
                    if config.active.widgets.contains(.date) { agenda.refresh() }
                }
                if config.historyEnabled != oldValue.historyEnabled && canWrite {
                    history.enable(config.historyEnabled == true)
                }
                if canWrite
                    && (config.selected != oldValue.selected || config.spaces != oldValue.spaces
                        || config.taskAlerts != oldValue.taskAlerts
                        || config.displayLayouts != oldValue.displayLayouts
                        || config.allDisplays != oldValue.allDisplays)
                {
                    agentsChanged?()
                }
                persist()
                layoutChanged?()
            }
        }
    }
    @Published var hidden = false { didSet { layoutChanged?() } }
    @Published var developers: [DeveloperApp] = []
    @Published var running: [Pin] = []
    @Published var focus = FocusTimer() {
        didSet {
            if canWrite, let data = try? JSONEncoder().encode(focus) {
                UserDefaults.standard.set(data, forKey: "focusSession")
            }
        }
    }
    @Published var stopwatchStart: Date?
    @Published var elapsed: TimeInterval = 0
    @Published var error: String?
    var showCard: ((Widget) -> Void)?
    @Published var unavailableKeys: [String] = []
    @Published var shortcutAvailable = false
    @Published var page = 1
    @Published var windowStep = 0
    var assistantMonitor = AssistantMonitor()
    var activity = PetActivity()
    let icons = CustomIcons()
    var history = ClipHistory()
    var tools = ToolState()
    var metrics = SystemMetrics()
    let cards = WidgetPanel()
    var folderSource: CGRect?
    var folderURL: URL?
    var openingFolder = false
    var shelfChanged: (() -> Void)?
    var reminders = ReminderBook()
    var audio = AudioOutputs()
    lazy var doki = Doki(store: self)
    var dokiDraft: String?
    @Published var popover: String? {
        didSet {
            guard oldValue != popover else { return }
            if oldValue == Widget.tool(.assistant).rawValue || popover == Widget.tool(.assistant).rawValue {
                doki.manualPanel(self, visible: popover == Widget.tool(.assistant).rawValue)
            }
            if popover != Widget.folders.rawValue || !openingFolder {
                folderSource = nil
                folderURL = nil
            }
            if let popover, let widget = Widget(rawValue: popover) {
                peek.close()
                cards.present(widget, store: self)
            } else {
                cards.dismiss(immediately: hidden)
            }
        }
    }

    // Sleep can interrupt capture without another mouse-exit event. Tear down
    // the old streams immediately and let the next hover request fresh windows.
    func endWindowPreviews() {
        peek.close()
        guard let popover,
            [Widget.windows, .tool(.assistant), .tool(.camera), .tool(.web)].map(\.rawValue).contains(popover)
        else { return }
        cards.dismiss(immediately: true)
        self.popover = nil
    }

    func toggleCard(_ widget: Widget) {
        popover = popover == widget.rawValue ? nil : widget.rawValue
    }
    let peek = WindowPeek()
    var panelFrame: (() -> CGRect)?
    @Published var colorHex = "#9A8EFF"
    @Published var scratch = UserDefaults.standard.string(forKey: "scratch") ?? "" {
        didSet { if canWrite { UserDefaults.standard.set(scratch, forKey: "scratch") } }
    }
    @Published var waterCount = UserDefaults.standard.integer(forKey: "waterCount")
    @Published var waterDay = UserDefaults.standard.object(forKey: "waterDay") as? Date
    var weather = Weather()
    lazy var signals = SignalSource()
    lazy var islandLibrary = IslandLibrary()
    lazy var islandFeeds = IslandFeeds()
    var media = MusicSession()
    let agenda = Agenda()
    var layoutChanged: (() -> Void)?
    var suspendKeys: ((Bool) -> Void)?
    var retryKeys: (() -> Void)?
    var agentsChanged: (() -> Void)?
    var openIsland: (() -> Void)?
    var openSettings: (() -> Void)?
    private(set) var firstRun = false
    private let location: URL
    private var cache: [URL: NSImage] = [:]

    init(testConfiguration: Configuration) {
        location = .temporaryDirectory
        canWrite = false
        config = testConfiguration
    }

    init() {
        location = URL.applicationSupportDirectory.appending(path: "DockDock/config.json")
        #if DEBUG
            if CommandLine.arguments.contains("--preview") {
                config = .initial()
                canWrite = false
                return
            }
        #endif
        firstRun = !FileManager.default.fileExists(atPath: location.path)
        do {
            var restored = try Configuration.load(Data(contentsOf: location))
            restored.upgradeCodePreset()
            restored.includeAssistantWidgets()
            config = restored
        } catch {
            config = .initial()
            if FileManager.default.fileExists(atPath: location.path) {
                do {
                    let backup = location.deletingLastPathComponent().appending(
                        path: "config-\(UUID().uuidString).bak")
                    try FileManager.default.copyItem(at: location, to: backup)
                    self.error =
                        tr(
                            "Ayarlar okunamadı. Yedek alındı.",
                            "Settings could not be read. Backup created.",
                            "No se leyeron los ajustes. Se creó una copia.")
                        + " "
                        + backup.path
                } catch {
                    canWrite = false
                    self.error = tr(
                        "Ayarlar okunamadı. Kaydetme devre dışı.",
                        "Settings unreadable. Saving disabled.", "Ajustes ilegibles. Guardado desactivado.")
                }
            }
        }
        focus = FocusTimer.restore(UserDefaults.standard.data(forKey: "focusSession"), at: Date())
        checkDay()
        refresh()
    }

    func checkDay() {
        if waterDay.map({ Calendar.current.isDateInToday($0) }) != true {
            waterDay = Date()
            waterCount = 0
            guard canWrite else { return }
            UserDefaults.standard.set(0, forKey: "waterCount")
            UserDefaults.standard.set(waterDay, forKey: "waterDay")
        }
    }

    func water(_ delta: Int) {
        checkDay()
        waterCount = min(99, max(0, waterCount + delta))
        if canWrite || childChange != nil { UserDefaults.standard.set(waterCount, forKey: "waterCount") }
    }

    func importDock() {
        let entries =
            UserDefaults.standard.persistentDomain(forName: "com.apple.dock")?["persistent-apps"]
            as? [[String: Any]]
            ?? []
        let apps = entries.compactMap { entry -> Pin? in
            guard let tile = entry["tile-data"] as? [String: Any],
                let file = tile["file-data"] as? [String: Any],
                let raw = file["_CFURLString"] as? String, let url = URL(string: raw),
                url.isFileURL, url.pathExtension == "app",
                FileManager.default.fileExists(atPath: url.path)
            else { return nil }
            return .file(url.resolvingSymlinksInPath())
        }
        guard !apps.isEmpty else {
            error = tr(
                "macOS Dock’unda içe aktarılabilir uygulama bulunamadı.",
                "No pinned apps found in the macOS Dock.",
                "No se encontraron apps fijadas en el Dock de macOS.")
            return
        }
        var space = Space(
            name: "macOS", symbol: "square.grid.2x2.fill", theme: .glass, widgets: [.date, .clock])
        if let finder = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.finder") {
            space.add(.file(finder))
        }
        apps.forEach { space.add($0) }
        space.includeAssistantWidgets()
        config.spaces.append(space)
        config.selected = space.id
    }

    func systemApp(_ id: String) {
        popover = nil
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { open(.file(url)) }
    }

    func sampleColor() {
        popover = nil
        NSColorSampler().show { [weak self] color in
            guard let rgb = color?.usingColorSpace(.sRGB) else { return }
            let text = String(
                format: "#%02X%02X%02X", Int(round(rgb.redComponent * 255)),
                Int(round(rgb.greenComponent * 255)),
                Int(round(rgb.blueComponent * 255)))
            Task { @MainActor in
                self?.colorHex = text
                self?.copyColor()
            }
        }
    }

    func copyColor() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(colorHex, forType: .string)
    }

    private var canWrite = true
    func restore(_ backup: Configuration) throws -> URL {
        guard canWrite else { throw CocoaError(.fileWriteNoPermission) }
        var restored = backup
        restored.historyEnabled = config.historyEnabled
        restored.taskAlerts = config.taskAlerts
        let copy = try Backup.restore(restored, over: config, at: location)
        config = restored
        return copy
    }

    private func persist() {
        guard canWrite else { return }
        do {
            try FileManager.default.createDirectory(
                at: location.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(config).write(to: location, options: .atomic)
        } catch { self.error = error.localizedDescription }
    }

    func image(_ pin: Pin) -> NSImage {
        if let image = cache[pin.url] { return image }
        let image = pin.icon
        cache[pin.url] = image
        return image
    }

    func refresh() {
        let tools = DeveloperApp.running()
        if tools != developers {
            developers = tools
            if let popover, let current = Widget(rawValue: popover), Widget.assistants.contains(current),
                assistant(current) == nil
            {
                self.popover = nil
            }
        }
        var seen = Set<URL>()
        let items = NSWorkspace.shared.runningApplications.compactMap { app -> Pin? in
            guard app.activationPolicy == .regular, let url = app.bundleURL, seen.insert(url).inserted
            else {
                return nil
            }
            return Pin(
                id: running.first(where: { $0.url == url })?.id ?? UUID(), url: url,
                title: app.localizedName ?? url.deletingPathExtension().lastPathComponent)
        }
        if running != items { running = items }
    }

    struct DockItems {
        let keys: [String]
        let running: [Pin]
    }

    var dockItems: DockItems {
        let live = additional
        let keys = config.active.dockKeys(running: live, developers: developers)
        let apps = Dictionary(uniqueKeysWithValues: live.map { ($0.id.uuidString, $0) })
        return DockItems(keys: keys, running: keys.compactMap { apps[$0] })
    }

    @discardableResult
    func arrange(_ source: String, at destination: String) -> Bool {
        let items = dockItems
        guard items.keys.contains(source), items.keys.contains(destination) else { return false }
        return config.active.place(source, at: destination, running: items.running)
    }

    func pinRunning(_ pin: Pin) {
        let live = dockItems.running
        config.active.pinRunning(pin, running: live)
    }

    func unpin(_ pin: Pin) {
        let keepPosition =
            config.showRunning
            && running.contains { $0.runningKey == pin.runningKey }
        config.active.unpin(pin, keepPosition: keepPosition)
    }

    var additional: [Pin] {
        guard config.showRunning else { return [] }
        let pinned = Set(config.active.pins.filter(\.isApp).map(\.runningKey))
        let represented = Set(
            developers.compactMap { app -> URL? in
                guard let widget = app.assistantWidget, config.active.widgets.contains(widget) else {
                    return nil
                }
                return app.url
            })
        return running.filter {
            !pinned.contains($0.runningKey) && !represented.contains($0.url)
        }
    }

    func open(_ pin: Pin) {
        popover = nil
        guard pin.safeToOpen, NSWorkspace.shared.open(pin.url) else {
            self.error = tr("Açılamadı", "Could not open", "No se pudo abrir") + " — " + pin.title
            openSettings?()
            return
        }
    }

    func pickFiles() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.prompt = tr("Sabitle", "Pin", "Fijar")
        if panel.runModal() == .OK {
            for url in panel.urls { config.active.add(.file(url)) }
        }
    }

    func toggleFocus() {
        focus.toggle(at: Date())
    }
}

enum Status {
    static func disk() -> String {
        let values = try? URL.homeDirectory.resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey
        ])
        guard let bytes = values?.volumeAvailableCapacityForImportantUsage else { return "—" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func battery() -> String {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else { return "—" }
        for source in sources {
            guard
                let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue()
                    as? [String: Any],
                info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let current = info[kIOPSCurrentCapacityKey] as? Int,
                let max = info[kIOPSMaxCapacityKey] as? Int, max > 0
            else { continue }
            return "\(current * 100 / max)%"
        }
        return "AC"
    }

    static func memory() -> String {
        var stats = vm_statistics64()
        var length = mach_msg_type_number_t(
            MemoryLayout.size(ofValue: stats) / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(length)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &length)
            }
        }
        guard result == KERN_SUCCESS else { return "—" }
        let pages =
            UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
        return
            "\(min(100, pages * UInt64(vm_kernel_page_size) * 100 / ProcessInfo.processInfo.physicalMemory))%"
    }
}
