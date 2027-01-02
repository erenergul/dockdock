import Carbon.HIToolbox
import SwiftUI

extension NSScreen {
    var displayID: UInt32? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

final class DockHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@main
struct DockDock {
    @MainActor static func main() {
        let args = CommandLine.arguments
        if args.count == 3, args[1] == "--restore-system-dock", let id = UUID(uuidString: args[2]) {
            do { try SystemDock.recover(id: id) } catch { exit(1) }
            return
        }
        if args.dropFirst().first == "--widget" {
            do {
                let output = try StatusCommand.run(Array(args.dropFirst(2)))
                if !output.isEmpty { print(output) }
            } catch {
                let message: String
                switch error {
                case StatusCommand.Failure.unknownWidget:
                    message = "Unknown status widget. Use --widget list."
                case StatusCommand.Failure.usage: message = StatusCommand.usage
                default: message = error.localizedDescription
                }
                FileHandle.standardError.write(Data((message + "\n").utf8))
                exit(1)
            }
            return
        }
        if args.contains("--claude-event") || args.contains("--claude-quota") {
            let quota = args.contains("--claude-quota")
            if let data = try? ClaudeBridge.readInput(.standardInput),
                let text = try? ClaudeBridge.handle(data, quota: quota, at: ClaudeBridge.root, now: .now)
            {
                print(text)
            }
            return
        }
        let app = NSApplication.shared
        if args.contains("--doki-self-test") {
            let test = DokiSelfTest()
            test.run()
            withExtendedLifetime(test) { app.run() }
            return
        }
        if args.contains("--voice-status") {
            print(Doki.accessSummary)
            return
        }
        if CommandLine.arguments.contains("--preview-status") {
            print("ScreenCapture:", CGPreflightScreenCaptureAccess() ? "allowed" : "permission required")
            print("Accessibility:", AXIsProcessTrusted() ? "allowed" : "permission required")
            return
        }
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store: Store
    private var mirrors: [String: AppDelegate] = [:]
    private weak var owner: AppDelegate?
    override init() {
        store = Store()
        super.init()
    }
    private init(owner: AppDelegate, screen: NSScreen) {
        self.owner = owner
        let key = screen.stableKey
        store = Store(testConfiguration: owner.store.config.projected(on: key, id: screen.displayID ?? 0))
        super.init()
        store.share(with: owner.store)
        configurePanel()
        store.panelFrame = { [weak self] in self?.visibleFrame ?? .zero }
        store.showCard = { [weak self] widget in self?.showCard(widget) }
        store.openSettings = { [weak self, weak owner] in
            if let page = self?.store.page { owner?.store.page = page }
            owner?.showEditor()
        }
        store.layoutChanged = { [weak self] in
            guard let self, !self.store.syncing else { return }
            self.position()
        }
        store.childChange = { [weak owner] new, old in
            DispatchQueue.main.async {
                owner?.store.config.merge(new, previous: old, key: key)
            }
        }
    }
    private func reconcileDisplays(base: NSScreen) {
        let screens = NSScreen.screens.filter { store.config.allDisplays == true && $0 != base }
        for key in Array(mirrors.keys) where !screens.contains(where: { $0.stableKey == key }) {
            guard let child = mirrors.removeValue(forKey: key) else { continue }
            child.hoverTimer?.invalidate()
            child.store.endWindowPreviews()
            child.store.hidden = true
            child.store.cards.dismiss(immediately: true)
            child.panel.contentView = nil
            child.panel.orderOut(nil)
        }
        for screen in screens {
            let key = screen.stableKey
            let child = mirrors[key] ?? AppDelegate(owner: self, screen: screen)
            mirrors[key] = child
            let projected = store.config.projected(on: key, id: screen.displayID ?? 0)
            let other = child.store
            other.syncing = true
            let needsCalendar = !other.config.active.widgets.contains(.date) || !other.agenda.connected
            if other.config != projected { other.config = projected }
            if other.hidden != store.hidden { other.hidden = store.hidden }
            if other.running != store.running { other.running = store.running }
            if other.developers != store.developers { other.developers = store.developers }
            other.syncing = false
            if needsCalendar && projected.active.widgets.contains(.date) { other.agenda.refresh() }
            child.position()
        }
    }
    private var displayedSpaces: [Space] {
        [store.config.active] + mirrors.values.map { $0.store.config.active }
    }
    private func updateTools() {
        let widgets = displayedSpaces.flatMap(\.widgets)
        store.updateAssistantReports(widgets: widgets)
    }
    private var island: IslandController?
    private var status: NSStatusItem!
    private var welcome: NSWindow?
    private var settings: NSWindow!
    private var panel: NSPanel!
    private let decoration = Decoration()
    private var registeredKeys: [UInt32: EventHotKeyRef] = [:]
    private var requestedKeys: [DockShortcut] = []
    private var keyMonitor: Any?
    private var keysReady = false
    private var recordingShortcut = false
    private var concealed = false
    private var fullScreenDisplays: [CGRect] = []
    private var hiddenByFullScreen: Bool {
        guard store.config.hidesInFullScreen, let screen = dockScreen else { return false }
        return (owner ?? self).fullScreenDisplays.contains(screen.frame)
    }
    private var hasOverlap = false
    private var lastWindowCheck: TimeInterval = -.infinity
    private var outsideSince: TimeInterval?
    private var hoverTimer: Timer?
    private var deadlineTimer: Timer?
    private var barLimit: CGFloat = 0
    private var ticks = 0
    private var screenAsleep = false
    private var sessionInactive = false
    private var screenLocked = false
    private var suspended: Bool { screenAsleep || sessionInactive || screenLocked }
    private var dockScreen: NSScreen? {
        NSScreen.screens.first(where: { $0.displayID == store.config.displayID })
            ?? NSScreen.screens.first
    }
    private var visibleFrame = CGRect.zero

    func applicationWillTerminate(_ notification: Notification) {
        SystemDock.shared.finish()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenu()
        configureWindows()
        store.shelfChanged = { [weak self] in
            if let self, let screen = self.dockScreen { self.reconcileDisplays(base: screen) }
        }
        store.panelFrame = { [weak self] in self?.visibleFrame ?? .zero }
        store.layoutChanged = { [weak self] in self?.position() }
        store.agentsChanged = { [weak self] in
            guard !CommandLine.arguments.contains("--preview") else { return }
            DispatchQueue.main.async { self?.updateTools() }
        }
        store.showCard = { [weak self] widget in self?.showCard(widget) }
        store.openSettings = { [weak self] in self?.showEditor() }
        for name in [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didActivateApplicationNotification, NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification,
            NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification,
        ] {
            NSWorkspace.shared.notificationCenter.addObserver(
                self, selector: #selector(refresh(_:)), name: name, object: nil)
        }
        for name in [
            NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification,
        ] {
            NSWorkspace.shared.notificationCenter.addObserver(
                self, selector: #selector(endWindowPreviews(_:)), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(refresh(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        #if DEBUG
            let preview = CommandLine.arguments.contains("--preview")
            if preview {
                store.running = []
                store.config.showRunning = false
                store.scratch = ""
                store.waterCount = 0
                store.weather.city = nil
            }
        #else
            let preview = false
        #endif
        if !preview {
            store.media.restorePlayer()
            store.refresh()
        }
        if !preview && store.config.historyEnabled == true { store.history.enable(true) }
        if !preview || CommandLine.arguments.contains("--island") {
            island = IslandController(store: store, status: status)
            store.openIsland = { [weak self] in self?.openIsland() }
        }
        store.tools.observeUsage()
        configureShortcut()
        position()
        setupDoki(preview: preview)
        if !preview {
            SystemDock.shared.start()
            ReleaseMonitor.shared.start()
        }
        if !preview { updateTools() }
        if CommandLine.arguments.contains("--gallery") {
            store.page = 1
            showEditor()
        } else if CommandLine.arguments.contains("--panels") {
            store.page = 3
            showEditor()
        } else if CommandLine.arguments.contains("--themes") {
            showThemes()
        } else if !preview && store.firstRun && !UserDefaults.standard.bool(forKey: "welcome.seen") {
            showWelcome()
        } else if store.error != nil || store.config.openEditorOnLaunch == true {
            showEditor()
        }
        if store.config.active.widgets.contains(.weather) { store.weather.refresh() }
        if !preview && store.config.active.widgets.contains(.date) { store.agenda.refresh() }
        if displayedSpaces.contains(where: { $0.needsMetrics }) {
            store.metrics.sample(includeNetwork: displayedSpaces.contains { $0.needsNetworkRates })
        }
        deadlineTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard !self.suspended else { return }
                self.ticks += 1
                if !preview && self.ticks.isMultiple(of: 5) { self.store.tools.tick() }
                // Some video players enter full screen without switching Spaces.
                if !preview, self.refreshFullScreenDisplays() { self.position() }
                self.island?.tick()
                if !preview && self.ticks.isMultiple(of: 2) {
                    self.updateTools()
                }
                if !preview && self.ticks.isMultiple(of: 4) {
                    if self.displayedSpaces.contains(where: { $0.widgets.contains(.audio) }) {
                        self.store.audio.refresh()
                    }
                    if self.displayedSpaces.contains(where: { $0.widgets.contains(.reminders) })
                        || self.island?.usesReminders == true
                    {
                        if !self.store.reminders.ready || self.ticks.isMultiple(of: 60) {
                            self.store.reminders.refresh()
                        }
                    } else if self.store.reminders.ready {
                        self.store.reminders.clear()
                    }
                }
                if self.ticks.isMultiple(of: self.store.config.sampleSeconds ?? 2) {
                    let spaces = self.displayedSpaces
                    let gallery = self.settings.isVisible && self.store.page == 1
                    let network = self.store.config.islandEnabled != false && self.store.signals.network
                    if gallery || network || spaces.contains(where: { $0.needsMetrics }) {
                        self.store.metrics.sample(
                            includeNetwork: gallery || network || spaces.contains { $0.needsNetworkRates })
                    }
                }
                if !preview && self.ticks % 2 == 0
                    && (self.displayedSpaces.contains(where: { $0.widgets.contains(.music) })
                        || (self.store.config.islandEnabled != false && self.store.media.player != nil))
                {
                    self.store.media.update()
                }
                if self.ticks % 60 == 0 {
                    self.store.checkDay()
                    for child in self.mirrors.values where child.store.config.active.widgets.contains(.date) {
                        child.store.agenda.refresh()
                    }
                    if self.displayedSpaces.contains(where: { $0.widgets.contains(.weather) }) {
                        self.store.weather.refresh()
                    }
                    if self.store.config.active.widgets.contains(.date) { self.store.agenda.refresh() }
                }
                guard let end = self.store.focus.end, end <= Date() else { return }
                _ = self.store.focus.finishIfDue(at: Date())
                self.island?.notify(.focus)
                NSSound.beep()
            }
        }
        deadlineTimer?.tolerance = 0.1
        #if DEBUG
            if CommandLine.arguments.contains("--preview") {
                showEditor()
                Task { @MainActor in
                    @MainActor func save(_ window: NSWindow, _ name: String) async throws {
                        try await Task.sleep(for: .milliseconds(450))
                        guard let view = window.contentView,
                            let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
                        else {
                            print("No view to capture", name)
                            throw PreviewFailure.render
                        }
                        view.cacheDisplay(in: view.bounds, to: bitmap)
                        let path = URL(fileURLWithPath: ".local/" + name + ".png")
                        try bitmap.representation(using: .png, properties: [:])?.write(to: path)
                    }
                    do {
                        try FileManager.default.createDirectory(
                            atPath: ".local", withIntermediateDirectories: true)
                        if CommandLine.arguments.contains("--onboarding-demo") {
                            showWelcome()
                            guard let window = welcome else { throw PreviewFailure.render }
                            try await save(window, "next-welcome")
                            window.contentView = NSHostingView(
                                rootView: Welcome(store: store, close: {}, initialPage: 1))
                            try await save(window, "next-permissions")
                            window.close()
                            store.page = 3
                            try await save(settings, "next-settings")
                            store.page = 2
                            try await save(settings, "next-themes")
                            guard GalleryDesign.bundled.count >= 6 else { throw PreviewFailure.render }
                            print("Welcome, permissions, settings and gallery verified")
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--glass-demo") {
                            store.config.active.widgets = [.focus, .clock, .quick]
                            store.config.active.theme = .liquidGlass
                            store.config.panelStyle = .liquid
                            store.page = 2
                            for level in [0.18, 0.68, 0.92] {
                                store.config.active.transparency = level
                                try await save(settings, "glass-settings-\(Int(level*100))")
                                try await save(panel, "glass-bar-\(Int(level*100))")
                            }
                            store.toggleCard(.focus)
                            try await Task.sleep(for: .milliseconds(500))
                            guard let card = store.cards.window else { throw PreviewFailure.render }
                            try await save(card, "glass-focus")
                            print("Glass slider and panel verified")
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--doki-demo"), let island,
                            let window = island.testWindow
                        {
                            let doki = store.doki
                            store.assistantMonitor.demoTask()
                            island.tick()
                            try await Task.sleep(for: .milliseconds(450))
                            let previous = island.testMode
                            doki.simulate("25 dakika odak başlat", finish: false)
                            try await save(window, "doki-listening")
                            guard island.testMode == .voice(.prompt), doki.phase == .listening else {
                                throw PreviewFailure.render
                            }
                            doki.simulate("25 dakika odak başlat sonra Codex limiti")
                            try await save(window, "doki-review")
                            guard island.testMode == .voice(.review), doki.steps.count == 2,
                                !store.focus.inProgress
                            else { throw PreviewFailure.render }
                            doki.confirm()
                            try await save(window, "doki-result")
                            guard island.testMode == .voice(.result), doki.phase == .success,
                                store.focus.inProgress
                            else { throw PreviewFailure.render }
                            doki.cancel()
                            try await Task.sleep(for: .milliseconds(500))
                            guard island.testMode == previous else { throw PreviewFailure.render }
                            print("Doki prompt, transcript, review, result and restoration verified")
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--island") {
                            try await verifyIsland(save: save)
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--shelf") {
                            store.config.active.widgets = [.shelf, .focus, .clock]
                            store.config.active.theme = .lagoon
                            store.config.panelStyle = .liquid
                            try await Task.sleep(for: .milliseconds(350))
                            store.toggleCard(.shelf)
                            try await Task.sleep(for: .milliseconds(550))
                            guard let card = store.cards.window else { throw PreviewFailure.render }
                            try await save(card, "shelf-empty")
                            let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                            let files = [
                                "README.md", "Resources", "Package.swift", "docs/open-liquid.gif",
                                "missing.pdf",
                            ].map { root.appendingPathComponent($0) }
                            guard store.config.active.acceptDrop(files, onShelf: true) else {
                                throw PreviewFailure.render
                            }
                            try await Task.sleep(for: .milliseconds(350))
                            guard store.cards.window === card, card.isVisible,
                                store.config.active.shelf?.count == files.count,
                                card.frame.minY == panel.frame.maxY - 1
                            else { throw PreviewFailure.render }
                            try await save(card, "shelf-full")
                            try await save(panel, "shelf-dock")
                            store.config.active.removeFromShelf(files[0].standardizedFileURL)
                            guard store.cards.window === card,
                                store.config.active.shelf?.count == files.count - 1
                            else { throw PreviewFailure.render }
                            store.popover = nil
                            store.config.edge = .left
                            try await Task.sleep(for: .milliseconds(350))
                            store.toggleCard(.shelf)
                            try await Task.sleep(for: .milliseconds(550))
                            guard let sidebar = store.cards.window, sidebar.frame.minX == panel.frame.maxX - 1
                            else { throw PreviewFailure.render }
                            try await save(sidebar, "shelf-side")
                            print("Verified shelf, live resizing and side placement")
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--liquid") {
                            try await SceneSample.liquid(settings: settings, panel: panel, store: store)
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--assistants") {
                            store.page = 1
                            store.config.active.pins = []
                            store.config.active.widgets = [.codex, .antigravity]
                            store.config.active.showTrash = false
                            store.config.active.theme = .dusk
                            store.developers = DeveloperApp.running()
                            self.position()
                            let active = Widget.assistants.filter { store.assistant($0) != nil }
                            print("Assistant widgets", active.map(\.rawValue))
                            guard !active.isEmpty else { throw PreviewFailure.render }
                            store.updateAssistantReports()
                            for _ in 0..<150 {
                                try await Task.sleep(for: .milliseconds(100))
                                if !store.assistantMonitor.querying
                                    && active.allSatisfy({
                                        store.assistantMonitor.reports[$0]?.tasks != nil
                                            && store.assistantMonitor.reports[$0]?.sampled != nil
                                    })
                                {
                                    break
                                }
                            }
                            for item in active {
                                let value = store.assistantMonitor.reports[item]
                                print(
                                    item.rawValue, "tasks", value?.tasks?.count ?? -1, "limits",
                                    value?.limits.count ?? -1)
                            }
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--assistant-design") {
                            store.page = 1
                            store.config.active.pins = []
                            store.config.active.widgets = [.codex, .antigravity]
                            store.config.active.showTrash = false
                            store.config.active.theme = .dusk
                            store.developers = DeveloperApp.running()
                            self.position()
                            let active = Widget.assistants.filter { store.assistant($0) != nil }
                            store.assistantMonitor.demo()
                            try await save(panel, "assistant-dock")
                            for item in active {
                                guard store.cards.tile(item, dock: visibleFrame) != nil else {
                                    throw PreviewFailure.render
                                }
                                store.toggleCard(item)
                                try await Task.sleep(for: .milliseconds(550))
                                guard let popup = store.cards.window, popup.title == item.title else {
                                    throw PreviewFailure.render
                                }
                                try await save(popup, "assistant-" + item.rawValue)
                                store.popover = nil
                            }
                            store.config.edge = .left
                            try await save(panel, "assistant-side")
                            print("Assistant panels verified")
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--live-test") {
                            store.page = 3
                            try await Task.sleep(for: .milliseconds(400))
                            store.config.hoverMode = .live
                            store.config.switcherMode = .live
                            store.config.active.widgets = [.windows]
                            let started = ContinuousClock.now
                            store.peek.enter(Pin.file(Bundle.main.bundleURL), store: store)
                            while store.peek.testPanel == nil && ContinuousClock.now - started < .seconds(2) {
                                try await Task.sleep(for: .milliseconds(5))
                            }
                            print("Hover panel visible after", ContinuousClock.now - started)
                            guard let hover = store.peek.testPanel else { throw PreviewFailure.render }
                            while store.peek.testFeed?.image == nil
                                && ContinuousClock.now - started < .seconds(3)
                            {
                                try await Task.sleep(for: .milliseconds(5))
                            }
                            guard store.peek.testFeed?.playing == true else { throw PreviewFailure.render }
                            print("First hover image ready after", ContinuousClock.now - started)
                            try await save(hover, "peek-before")
                            store.page = 2
                            try await save(hover, "peek-after")
                            store.peek.close()
                            store.config.windowLayout = .compact
                            store.toggleCard(.windows)
                            try await Task.sleep(for: .milliseconds(650))
                            guard let popup = store.cards.window else { throw PreviewFailure.render }
                            for layout in SwitcherLayout.allCases {
                                store.config.windowLayout = layout
                                try await save(popup, "live-" + layout.rawValue)
                                guard WindowList.testFeed?.playing == true else {
                                    print("No live frame for", layout)
                                    throw PreviewFailure.render
                                }
                            }
                            store.popover = nil
                            print("Preview panels verified")
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--studio") {
                            try await verifyStudio(save: save)
                            NSApp.terminate(nil)
                            return
                        }
                        if CommandLine.arguments.contains("--widgets") {
                            try await verifyWidgets(save: save)
                            NSApp.terminate(nil)
                            return
                        }
                        try await save(settings, "editor")
                        guard
                            Obstruction.overlaps(
                                settings.frame, pid: ProcessInfo.processInfo.processIdentifier)
                        else {
                            throw PreviewFailure.windowBounds
                        }
                        print("Window geometry verified")
                        try await save(panel, "glass")
                        store.page = 3
                        try await save(settings, "opening")
                        for style in PanelStyle.allCases {
                            store.config.panelStyle = style
                            for edge in Edge.allCases {
                                store.config.edge = edge
                                try await Task.sleep(for: .milliseconds(240))
                                store.toggleCard(.clock)
                                try await Task.sleep(for: .milliseconds(660))
                                guard let popup = store.cards.window, popup.isVisible,
                                    popup.frame.height > 150,
                                    let area = dockScreen?.visibleFrame, area.contains(popup.frame)
                                else { throw PreviewFailure.render }
                                guard let tile = store.cards.tile(.clock, dock: visibleFrame),
                                    tile.width < 160,
                                    tile.height <= 68,
                                    edge == .bottom
                                        ? abs(popup.frame.midX - tile.midX) < 2
                                        : abs(popup.frame.midY - tile.midY) < 2
                                else { throw PreviewFailure.render }
                                print("Verified", style, edge, popup.frame, "tile", tile)
                                if edge == .bottom && style == .joined { try await save(popup, "clock") }
                                if edge == .bottom {
                                    try await SceneSample.card(
                                        panel: panel, popup: popup, style: style, tile: tile,
                                        controller: store.cards)
                                }
                                store.toggleCard(.clock)
                                guard store.popover == nil else { throw PreviewFailure.render }
                            }
                        }
                        store.config.edge = .bottom
                        let original = store.config.active.widgets
                        store.config.active.widgets = [
                            .clock, .cpu, .rings, .network, .clipboard, .note,
                        ]
                        store.config.panelStyle = .joined
                        store.metrics.sample()
                        try await Task.sleep(for: .milliseconds(400))
                        store.metrics.sample()
                        guard !store.metrics.history.isEmpty else { throw PreviewFailure.render }
                        store.toggleCard(.cpu)
                        guard let stats = store.cards.window else { throw PreviewFailure.render }
                        try await save(stats, "metrics")
                        for widget in [Widget.note, .clipboard, .clock] {
                            store.toggleCard(widget)
                            try await Task.sleep(for: .milliseconds(350))
                            guard let window = store.cards.window, window.title == widget.title,
                                window.isVisible, !stats.isVisible
                            else { throw PreviewFailure.render }
                        }
                        store.hidden = true
                        guard store.cards.window == nil && store.popover == nil else {
                            throw PreviewFailure.hide
                        }
                        print("Verified metrics, card switching, hide while open")
                        store.hidden = false
                        store.config.active.widgets = original
                        store.page = 2
                        store.config.active.pet = .cat
                        store.activity.respond(.snack)
                        try await save(settings, "companion")
                        store.config.active.pet = .off
                        store.config.active.theme = .pixel
                        try await save(settings, "themes")
                        store.config.active.theme = .aurora
                        try await save(settings, "aurora")
                        store.config.active.theme = .blossom
                        try await save(settings, "sakura")
                        store.config.active.theme = .pixel
                        try await save(panel, "pixel")
                        try await SceneSample.export(panel: panel, store: store)
                        try await SceneSample.preview(settings: settings, store: store, save: save)
                        store.config.active.theme = .studio
                        try await save(panel, "studio")
                        store.config.edge = .left
                        try await save(panel, "side")
                        for edge in Edge.allCases {
                            store.config.edge = edge
                            try await Task.sleep(for: .milliseconds(160))
                            guard
                                let child = panel.childWindows?.first(where: { $0.ignoresMouseEvents }),
                                child.isVisible, child.frame.intersects(panel.frame),
                                child.frame.width > 0, child.frame.height > 0
                            else { throw PreviewFailure.decoration }
                            print("Checked scene", edge.rawValue)
                        }
                        store.hidden = true
                        guard !panel.isVisible, panel.childWindows?.isEmpty != false else {
                            throw PreviewFailure.hide
                        }
                        store.config.edge = .bottom
                        store.hidden = false
                        store.config.visibility = .automatic
                        hoverTimer?.invalidate()
                        let testPoint = CGPoint(x: -99999, y: -99999)
                        checkMouse(point: testPoint)
                        try await Task.sleep(for: .milliseconds(310))
                        checkMouse(point: testPoint)
                        guard !panel.isVisible, let screen = dockScreen else {
                            throw PreviewFailure.hide
                        }
                        checkMouse(point: CGPoint(x: visibleFrame.midX, y: screen.visibleFrame.minY + 1))
                        guard panel.isVisible else { throw PreviewFailure.reveal }
                        store.config.visibility = .overlap
                        store.page = 3
                        try await save(settings, "behavior")
                        print("Verified hide and edge reveal")
                        NSApp.terminate(nil)
                    } catch {
                        print(error)
                        exit(1)
                    }
                }
            }
        #endif
    }

    private func configureShortcut() {
        store.retryKeys = { [weak self] in self?.updateShortcuts(retry: true) }
        store.suspendKeys = { [weak self] paused in
            guard let self, self.recordingShortcut != paused else { return }
            self.recordingShortcut = paused
            if paused {
                for ref in self.registeredKeys.values { UnregisterEventHotKey(ref) }
                self.registeredKeys.removeAll()
                self.requestedKeys = []
            } else {
                self.updateShortcuts()
            }
        }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handler: EventHandlerUPP = { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            guard
                GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &key) == noErr,
                key.signature == DockShortcut.signature
            else {
                return OSStatus(eventNotHandledErr)
            }
            let id = key.id
            DispatchQueue.main.async { (NSApp.delegate as? AppDelegate)?.runShortcut(id) }
            return noErr
        }
        keysReady =
            InstallEventHandler(GetApplicationEventTarget(), handler, 1, &eventType, nil, nil) == noErr
        // Some events delivered directly to an app window bypass the global Carbon handler.
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self,
                let shortcut = self.requestedKeys.first(where: {
                    $0.matches(event.keyCode, flags: event.modifierFlags)
                }), self.registeredKeys[shortcut.id] != nil
            else { return event }
            if !event.isARepeat { self.runShortcut(shortcut.id) }
            return nil
        }
    }

    private func runShortcut(_ id: UInt32) {
        guard registeredKeys[id] != nil else { return }
        if id == 23 {
            showCard(.tool(.assistant))
        } else if id == 22 {
            guard !hiddenByFullScreen else { return }
            if store.hidden { store.hidden = false }
            concealed = false
            updateVisibility()
            store.peek.close()
            store.popover = nil
            let menu = store.navigationMenu(target: self, action: #selector(selectItem(_:)))
            menu.popUp(positioning: nil, at: CGPoint(x: visibleFrame.midX, y: visibleFrame.midY), in: nil)
        } else if id == 21 && store.popover == Widget.windows.rawValue {
            store.windowStep &+= 1
        } else if id == 20 || id == 21 {
            showCard(id == 20 ? .clipboard : .windows)
        } else if id == 1 {
            nextSpace()
        } else if let space = store.config.workspaceDigits[Int(id) - 1] {
            store.config.selected = space
        }
    }

    @objc private func selectItem(_ item: NSMenuItem) {
        guard let key = item.representedObject as? String else { return }
        if key == "settings" {
            showEditor()
        } else if key == "trash" {
            store.openTrash()
        } else if let widget = Widget(rawValue: key) {
            guard store.config.active.visibleKeys(for: store.developers).contains(key) else { return }
            showCard(widget)
        } else if let pin = (store.config.active.pins + store.additional).first(where: {
            $0.id.uuidString == key
        }) {
            if pin.isBrowsable && store.config.browseFolders != false {
                store.browse(pin, local: .zero)
            } else {
                store.open(pin)
            }
        }
    }

    private func showCard(_ widget: Widget) {
        guard !hiddenByFullScreen else { return }
        if store.hidden { store.hidden = false }
        concealed = false
        updateVisibility()
        store.toggleCard(widget)
    }

    private func updateShortcuts(retry: Bool = false) {
        guard !recordingShortcut else { return }
        let keys = DockShortcut.requested(store.config)
        guard retry || keys != requestedKeys else { return }
        for previous in requestedKeys where !keys.contains(previous) {
            if let ref = registeredKeys.removeValue(forKey: previous.id) { UnregisterEventHotKey(ref) }
        }
        requestedKeys = keys
        for key in keys where registeredKeys[key.id] == nil && keysReady {
            var ref: EventHotKeyRef?
            if RegisterEventHotKey(
                UInt32(key.key), key.modifiers,
                EventHotKeyID(signature: DockShortcut.signature, id: key.id),
                GetApplicationEventTarget(), 0, &ref) == noErr
            {
                registeredKeys[key.id] = ref
            }
        }
        store.shortcutAvailable = registeredKeys[1] != nil
        store.unavailableKeys = keys.filter { registeredKeys[$0.id] == nil }.map(\.label)
    }

    private func configureMenu() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image =
            NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "DockDock")
            ?? NSImage(systemSymbolName: "square.grid.2x2", accessibilityDescription: "DockDock")
        status.button?.toolTip = "DockDock"
        status.menu = NSMenu()
        status.menu?.delegate = self

        let mainMenu = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: tr("Ayarlar…", "Settings…", "Ajustes…"), action: #selector(showEditor),
            keyEquivalent: ","
        )
        .target = self
        appMenu.addItem(
            withTitle: tr("DockDock’tan çık", "Quit DockDock", "Salir de DockDock"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        mainMenu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu
        let edit = NSMenu(title: tr("Düzen", "Edit", "Editar"))
        for (title, key, action) in [
            (tr("Geri al", "Undo", "Deshacer"), "z", "undo:"), (tr("Kes", "Cut", "Cortar"), "x", "cut:"),
            (tr("Kopyala", "Copy", "Copiar"), "c", "copy:"),
            (tr("Yapıştır", "Paste", "Pegar"), "v", "paste:"),
            (tr("Tümünü seç", "Select all", "Seleccionar todo"), "a", "selectAll:"),
        ] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        mainMenu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = mainMenu
    }

    private func setupDoki(preview: Bool) {
        let service = store.doki
        service.allowed = { [weak self] in
            guard let self else { return false }
            return !self.suspended && !self.recordingShortcut && !self.hiddenByFullScreen
        }
        service.present = { [weak self] stage in
            guard let self, let island = self.island else { return }
            if stage != nil && !island.canPresentVoice {
                self.position()
                if !island.canPresentVoice { self.store.doki.cancel() }
            } else {
                island.voice(stage)
            }
        }
        guard !preview else { return }
        service.indicator = { [weak self] standby, active in
            guard let button = self?.status?.button else { return }
            let label =
                active
                ? tr("Doki dinliyor", "Doki is listening", "Doki escucha")
                : standby
                    ? tr(
                        "Mikrofon açık · Hey Doki bekleniyor", "Mic on · Waiting for Hey Doki",
                        "Micrófono activo · Esperando Hey Doki") : "DockDock"
            button.image = NSImage(
                systemSymbolName: active ? "waveform.circle.fill" : standby ? "mic.fill" : "dock.rectangle",
                accessibilityDescription: label)
            button.contentTintColor = active ? .systemRed : standby ? .systemOrange : nil
            button.toolTip = label
        }
        for key in ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"] {
            DistributedNotificationCenter.default().addObserver(
                self, selector: #selector(lockChanged(_:)), name: Notification.Name(key), object: nil)
        }
        service.enable()
    }
    @objc private func lockChanged(_ note: Notification) {
        screenLocked = note.name.rawValue == "com.apple.screenIsLocked"
        if screenLocked { endWindowPreviews(note) } else { refresh(note) }
    }
    @objc private func listenNow() { store.doki.activate() }
    @objc private func cancelDoki() { store.doki.cancel() }
    @objc private func stopWake() { store.doki.setWake(false) }

    @objc private func openVoicePanel() { showCard(.tool(.assistant)) }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(
            withTitle: tr("DockDock ayarları…", "DockDock settings…", "Ajustes de DockDock…"),
            action: #selector(showEditor),
            keyEquivalent: ","
        ).target = self
        menu.addItem(
            withTitle: tr("Temalar…", "Themes…", "Temas…"), action: #selector(showThemes), keyEquivalent: ""
        ).target =
            self
        menu.addItem(
            withTitle: DockTool.assistant.title + "…", action: #selector(openVoicePanel), keyEquivalent: ""
        ).target = self
        menu.addItem(
            withTitle: tr("Kurulum rehberi…", "Setup guide…", "Guía de inicio…"),
            action: #selector(showWelcome), keyEquivalent: ""
        ).target = self
        let release =
            ReleaseMonitor.shared.available.map { "DockDock " + $0 + " ↗" }
            ?? tr("Güncellemeleri denetle…", "Check for updates…", "Buscar actualizaciones…")
        menu.addItem(withTitle: release, action: #selector(checkUpdate), keyEquivalent: "").target = self
        if store.doki.panelVisible {
            menu.addItem(
                withTitle: tr("Doki’yi kapat", "Dismiss Doki", "Cerrar Doki"), action: #selector(cancelDoki),
                keyEquivalent: ""
            ).target = self
        } else {
            let shortcut = store.doki.doubleOption ? "   ⌥ ⌥" : ""
            menu.addItem(
                withTitle: tr("Doki ile konuş", "Talk to Doki", "Hablar con Doki") + shortcut,
                action: #selector(listenNow), keyEquivalent: ""
            ).target = self
        }
        if store.doki.wakeEnabled {
            menu.addItem(
                withTitle: tr("Hey Doki’yi kapat", "Turn off Hey Doki", "Desactivar Hey Doki"),
                action: #selector(stopWake), keyEquivalent: ""
            ).target = self
        }
        if store.config.islandEnabled != false {
            menu.addItem(
                withTitle: tr("Çentiği aç", "Open Island", "Abrir isla"), action: #selector(openIsland),
                keyEquivalent: ""
            ).target = self
        }
        if store.config.islandEnabled != false && store.config.islandMinimized == true {
            menu.addItem(
                withTitle: tr("Çentiğe geri getir", "Restore to notch", "Restaurar en muesca"),
                action: #selector(restoreIsland), keyEquivalent: ""
            ).target = self
        }
        let modes = NSMenu()
        for (i, rule) in VisibilityRule.allCases.enumerated() {
            let item = modes.addItem(
                withTitle: rule.label, action: #selector(selectVisibility(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            item.state = store.config.visibility == rule ? .on : .off
        }
        modes.addItem(.separator())
        let systemDock = modes.addItem(
            withTitle: SystemDock.title, action: #selector(toggleSystemDock), keyEquivalent: "")
        systemDock.target = self
        systemDock.state = SystemDock.shared.enabled ? .on : .off
        menu.addItem(withTitle: tr("Görünürlük", "Visibility", "Visibilidad"), action: nil, keyEquivalent: "")
            .submenu = modes
        menu.addItem(
            withTitle: store.hidden
                ? tr("Paneli göster", "Show Dock", "Mostrar Dock")
                : tr("Paneli gizle", "Hide Dock", "Ocultar Dock"),
            action: #selector(toggleDock), keyEquivalent: ""
        ).target = self
        menu.addItem(.separator())
        for space in store.config.spaces {
            let item = menu.addItem(
                withTitle: space.name, action: #selector(selectSpace(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = space.id
            item.state = store.config.selected == space.id ? .on : .off
        }
        menu.addItem(.separator())
        menu.addItem(
            withTitle: tr("DockDock’tan çık", "Quit DockDock", "Salir de DockDock"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
    }

    private func configureWindows() {
        settings = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 986, height: 752),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false)
        settings.isReleasedWhenClosed = false
        settings.titleVisibility = .hidden
        settings.titlebarAppearsTransparent = true
        settings.title = "DockDock"
        settings.isMovableByWindowBackground = true
        settings.appearance = NSAppearance(named: .darkAqua)
        NotificationCenter.default.addObserver(
            self, selector: #selector(releaseEditor), name: NSWindow.willCloseNotification, object: settings)
        settings.setContentSize(NSSize(width: 986, height: 752))
        settings.center()

        configurePanel()
    }
    private func configurePanel() {
        panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        panel.title = "DockDock Panel"
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = store.config.dockBehavior
    }

    @objc private func endWindowPreviews(_ notification: Notification) {
        if notification.name == NSWorkspace.sessionDidResignActiveNotification { sessionInactive = true }
        if notification.name == NSWorkspace.screensDidSleepNotification
            || notification.name == NSWorkspace.willSleepNotification
        {
            screenAsleep = true
        }
        store.doki.setSuspended(suspended)
        if suspended {
            for dock in [self] + Array(mirrors.values) {
                dock.decoration.suspend(parent: dock.panel)
            }
        }
        store.endWindowPreviews()
        for child in mirrors.values { child.store.endWindowPreviews() }
    }

    @objc private func refresh(_ notification: Notification) {
        if notification.name == NSWorkspace.screensDidWakeNotification
            || notification.name == NSWorkspace.didWakeNotification
        {
            screenAsleep = false
        }
        if notification.name == NSWorkspace.sessionDidBecomeActiveNotification { sessionInactive = false }
        store.doki.setSuspended(suspended)
        if notification.name == NSWorkspace.didWakeNotification { endWindowPreviews(notification) }
        guard !suspended else { return }
        if notification.name == NSWorkspace.didTerminateApplicationNotification,
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        {
            AppIconClick.forget(app)
        }
        if notification.name == NSWorkspace.activeSpaceDidChangeNotification
            || notification.name == NSApplication.didChangeScreenParametersNotification
        {
            island?.collapse(immediate: true)
            for child in mirrors.values {
                child.store.peek.close()
                child.store.popover = nil
            }
            store.peek.close()
            store.popover = nil
        }
        store.refresh()
        #if DEBUG
            if CommandLine.arguments.contains("--preview") {
                position()
                return
            }
        #endif
        position()
        updateTools()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showEditor()
        return true
    }

    @objc private func restoreIsland() { store.config.islandMinimized = false }
    @objc private func openIsland() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let screen = self.dockScreen else { return }
            self.island?.position(preferred: screen, fullScreenDisplays: self.fullScreenDisplays)
            self.island?.show()
        }
    }
    @objc private func releaseEditor() {
        // Remove hidden previews and their timelines from the SwiftUI graph.
        settings.contentView = nil
    }

    @objc private func showEditor() {
        if !(settings.contentView is NSHostingView<Editor>) {
            let bounds = settings.contentLayoutRect.size
            let host = NSHostingView(rootView: Editor(store: store))
            host.frame.size = bounds
            settings.contentView = host
        }
        NSApp.activate(ignoringOtherApps: true)
        settings.makeKeyAndOrderFront(nil)
    }
    @objc private func checkUpdate() {
        #if !canImport(Sparkle)
            store.page = 3
            showEditor()
        #endif
        ReleaseMonitor.shared.check()
    }
    @objc private func showWelcome() {
        if welcome == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 492, height: 410), styleMask: [.titled, .closable],
                backing: .buffered, defer: false)
            window.title = "DockDock"
            window.appearance = NSAppearance(named: .darkAqua)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(
                rootView: Welcome(store: store) { [weak window] in window?.close() })
            window.center()
            welcome = window
            NotificationCenter.default.addObserver(
                self, selector: #selector(endWelcome), name: NSWindow.willCloseNotification, object: window)
        }
        NSApp.activate(ignoringOtherApps: true)
        welcome?.makeKeyAndOrderFront(nil)
    }
    @objc private func endWelcome() {
        UserDefaults.standard.set(true, forKey: "welcome.seen")
        welcome = nil
    }
    @objc private func showThemes() {
        store.page = 2
        showEditor()
    }
    @objc private func selectVisibility(_ sender: NSMenuItem) {
        guard VisibilityRule.allCases.indices.contains(sender.tag) else { return }
        store.hidden = false
        store.config.visibility = VisibilityRule.allCases[sender.tag]
    }

    @objc private func toggleSystemDock() {
        let dock = SystemDock.shared
        dock.setEnabled(!dock.enabled)
        if dock.failed {
            store.page = 3
            showEditor()
        }
    }
    @objc private func toggleDock() { store.hidden.toggle() }
    @objc private func selectSpace(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? UUID { store.config.selected = id }
    }
    @objc private func nextSpace() { store.config.next() }

    @discardableResult
    private func refreshFullScreenDisplays() -> Bool {
        let displays = store.config.hidesInFullScreen ? Obstruction.fullScreenDisplays() : []
        guard fullScreenDisplays != displays else { return false }
        fullScreenDisplays = displays
        return true
    }

    private func position() {
        guard let screen = dockScreen else { return }
        if owner == nil {
            refreshFullScreenDisplays()
            updateShortcuts()
            reconcileDisplays(base: screen)
            island?.position(preferred: screen, fullScreenDisplays: fullScreenDisplays)
        }
        let config = store.config
        panel.collectionBehavior = config.dockBehavior
        let frame = screen.visibleFrame
        let limit = max(80, (config.edge == .bottom ? frame.width : frame.height) - 32)
        let metrics = Metrics(store, limit: limit)
        if barLimit != limit {
            let view = DockHost(
                rootView: DockBar(store: store, limit: limit)
                    .dropDestination(for: URL.self) { [weak self] urls, point in
                        guard let self else { return false }
                        let onShelf = store.cards.sources[.shelf]?.contains(point) == true
                        return store.config.active.acceptDrop(urls, onShelf: onShelf)
                    })
            view.sizingOptions = []
            panel.contentView = view
            barLimit = limit
        }
        let size = metrics.frame(limit: limit)
        let point: CGPoint
        switch config.edge {
        case .bottom: point = CGPoint(x: frame.midX - size.width / 2, y: frame.minY + config.offset)
        case .left: point = CGPoint(x: frame.minX + config.offset, y: frame.midY - size.height / 2)
        case .right:
            point = CGPoint(x: frame.maxX - size.width - config.offset, y: frame.midY - size.height / 2)
        }
        let frameToShow = CGRect(origin: point, size: size).integral
        if frameToShow != visibleFrame {
            if store.popover != Widget.tool(.assistant).rawValue { store.popover = nil }
            store.peek.close()
        }
        visibleFrame = frameToShow
        panel.setFrame(visibleFrame, display: true)
        outsideSince = nil
        lastWindowCheck = -.infinity
        if config.visibility == .always || store.hidden || hiddenByFullScreen {
            hoverTimer?.invalidate()
            hoverTimer = nil
            concealed = false
        } else if hoverTimer == nil {
            hoverTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkMouse() }
            }
        }
        updateVisibility()
        if hoverTimer != nil { checkMouse() }
    }

    private func checkMouse(point: CGPoint = NSEvent.mouseLocation) {
        guard !(owner ?? self).suspended else { return }
        guard let screen = dockScreen, store.popover == nil, !store.peek.isOpen else { return }
        let rule = store.config.visibility
        let now = ProcessInfo.processInfo.systemUptime
        if rule == .overlap && now - lastWindowCheck >= 0.45 {
            hasOverlap = Obstruction.frontmostOverlaps(visibleFrame)
            lastWindowCheck = now
        }
        let zone = Obstruction.zone(
            for: visibleFrame, within: screen.visibleFrame, edge: store.config.edge, hidden: concealed)
        let covered = rule == .automatic || (rule == .overlap && hasOverlap)
        let hide = covered && !zone.contains(point)
        if !hide || NSEvent.pressedMouseButtons != 0 {
            outsideSince = nil
            if concealed && !hide {
                concealed = false
                updateVisibility()
            }
        } else if !concealed {
            if let outsideSince {
                if now - outsideSince >= 0.2 {
                    concealed = true
                    updateVisibility()
                }
            } else {
                outsideSince = now
            }
        }
    }

    private func updateVisibility() {
        if store.hidden || concealed || hiddenByFullScreen {
            store.peek.close()
            if hiddenByFullScreen { store.cards.dismiss(immediately: true) }
            store.popover = nil
            panel.orderOut(nil)
        } else {
            panel.orderFrontRegardless()
        }
        guard !(owner ?? self).suspended else { return }
        let config = store.config
        decoration.update(
            parent: panel, theme: config.active.theme, edge: config.edge,
            moving: config.themeMotion != false, icon: Metrics(store, limit: barLimit).size,
            pet: config.active.pet ?? .off, activity: store.activity)
    }
}

#if DEBUG
    extension AppDelegate {
        private func verifyIsland(save: @MainActor (NSWindow, String) async throws -> Void) async throws {
            guard let island, let window = island.testWindow else { throw PreviewFailure.render }
            if island.testHasCamera {
                island.tick()
                island.collapse(immediate: true)
                try await save(window, "island-idle")
                guard island.testMode == .idle else {
                    print("Idle mode", island.testMode)
                    throw PreviewFailure.render
                }
            }
            store.config.islandLive = false
            store.assistantMonitor.demo()
            store.toggleFocus()
            island.tick()
            island.collapse(immediate: true)
            let compact = window.frame
            let band = compact.height - 16
            try await save(window, "island-compact")
            func click(_ x: CGFloat, _ yFromTop: CGFloat) async throws {
                // Send events only to our own preview panel.
                let point = NSPoint(x: x, y: window.frame.height - yFromTop)
                for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    guard
                        let event = NSEvent.mouseEvent(
                            with: kind, location: point, modifierFlags: [],
                            timestamp: ProcessInfo.processInfo.systemUptime,
                            windowNumber: window.windowNumber,
                            context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
                    else { throw PreviewFailure.render }
                    window.sendEvent(event)
                }
                try await Task.sleep(for: .milliseconds(400))
            }
            if island.testHasCamera { try await click(30, 18) } else { island.show(.tasks) }
            guard island.testMode == .open, island.testPage == .tasks else {
                print("Island click failed")
                throw PreviewFailure.render
            }
            try await save(window, "island-tasks")
            let camera = island.testHasCamera
            let pinX = window.frame.width - (camera ? 144 : 108)
            try await click(pinX, 18)
            guard island.testPinned else {
                print("Pin failed")
                throw PreviewFailure.render
            }
            try await click(pinX, 18)
            guard !island.testPinned else {
                print("Unpin failed")
                throw PreviewFailure.render
            }
            guard window.isVisible, window.frame.maxY == compact.maxY, window.frame.height > 240 else {
                throw PreviewFailure.render
            }
            print("Island frames", compact, window.frame)
            store.config.islandPrivate = true
            try await save(window, "island-private")
            store.config.islandPrivate = false
            try await click(104, band + 115)
            try await save(window, "island-detail")
            func tab(_ page: IslandPage) async throws {
                let pages = IslandPage.ordered(store.config.islandOrder)
                guard let index = pages.firstIndex(of: page) else { throw PreviewFailure.render }
                let step = (window.frame.width - 56) / CGFloat(pages.count)
                try await click(28 + (CGFloat(index) + 0.5) * step, band + 23)
                guard island.testPage == page else {
                    print("Incorrect tab", page, island.testPage)
                    throw PreviewFailure.render
                }
            }
            try await tab(.focus)
            guard island.testPage == .focus else {
                print("Island tab failed")
                throw PreviewFailure.render
            }
            try await save(window, "island-focus")
            try await click(window.frame.width * 0.63, band + 179)
            guard store.focus.end == nil, store.focus.inProgress else {
                print("Island pause failed")
                throw PreviewFailure.render
            }
            store.focus = FocusTimer(seconds: 765)
            try await save(window, "island-timer")
            store.focus = FocusTimer.pomodoro(.init(focus: 25, rest: 5, rounds: 4), now: .now)
            try await save(window, "island-sprint")
            try await tab(.music)
            try await save(window, "island-music")
            store.islandLibrary.save(.init(kind: .todo, name: "Yayın notlarını hazırla", group: "DockDock"))
            store.islandLibrary.save(
                .init(kind: .todo, name: "Takvim görünümünü incele", done: true, group: "Tasarım"))
            store.islandLibrary.save(.init(kind: .snippet, name: "Testleri çalıştır", body: "swift test"))
            store.islandLibrary.save(
                .init(kind: .note, name: "Günün planı", body: "Saat 14.00 · Tasarım değerlendirmesi"))
            store.islandFeeds.demo()
            for page in [IslandPage.calendar, .todo, .notes, .snippets, .markets] {
                try await tab(page)
                try await save(window, "island-" + page.rawValue)
                guard window.isVisible && window.frame.maxY == compact.maxY else {
                    throw PreviewFailure.render
                }
            }
            try await tab(.shelf)
            try await save(window, "island-empty")
            try await tab(.tasks)
            print("All \(IslandPage.allCases.count) fixed tab targets verified")
            island.collapse(immediate: true)
            let urls = ["README.md", "Sources"].map {
                URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent($0)
            }
            guard island.drop(urls), store.config.active.shelf?.count == 2 else {
                throw PreviewFailure.render
            }
            try await save(window, "island-shelf")
            island.collapse()
            try await Task.sleep(for: .milliseconds(400))
            guard window.frame == compact else { throw PreviewFailure.render }
            if camera {
                store.config.islandRotate = false
                island.tick()
                try await click(compact.width / 2, compact.height / 2)
                guard island.testMode == .open, island.testPage == .focus else {
                    print("Activity target failed", island.testPage, island.testMode)
                    throw PreviewFailure.render
                }
                island.collapse()
                try await Task.sleep(for: .milliseconds(65))
                island.notify(.codex)
                try await Task.sleep(for: .milliseconds(60))
                island.show(.notes)
                try await Task.sleep(for: .milliseconds(470))
                guard island.testMode == .open, island.testPage == .notes,
                    window.frame.maxY == compact.maxY, window.frame.height > 300
                else {
                    throw PreviewFailure.render
                }
                island.collapse(immediate: true)
                try await click(compact.width - 30, 18)
                guard island.testMode == .open, island.testPage == .focus else {
                    print("Activity target failed", island.testPage, island.testMode)
                    throw PreviewFailure.render
                }
                island.collapse(immediate: true)
                try await click(compact.width / 2, band + 9)
                guard island.testMode == .open else { throw PreviewFailure.render }
                island.collapse(immediate: true)
                print("Centre, right wing, handle and rapid reopen verified")
                store.config.islandLive = true
                island.tick()
                try await save(window, "island-split")
                guard island.testMode == .live(.split) else { throw PreviewFailure.render }
                let pairWidth = window.frame.width
                try await click(pairWidth * 0.25, band + 19)
                guard island.testAgent == .codex && island.testMode == .open else {
                    throw PreviewFailure.render
                }
                island.collapse(immediate: true)
                try await click(pairWidth * 0.75, band + 19)
                guard island.testAgent == .antigravity && island.testMode == .open else {
                    throw PreviewFailure.render
                }
                island.collapse(immediate: true)
                print("Split targets verified")
                store.assistantMonitor.demoTask()
                island.tick()
                try await save(window, "island-live-task")
                try await save(window, "island-live-motion")
                guard island.testMode == .live(.tasks) else { throw PreviewFailure.render }
                try await click(window.frame.width - 82, band / 2)
                guard island.testPage == .tasks, island.testMode == .open else {
                    throw PreviewFailure.render
                }
                island.collapse(immediate: true)
                print("Loading indicator opens task details")
                store.media.title = "Gece Yolculuğu"
                store.media.artist = "Deniz Atlas"
                store.media.position = 72
                store.media.duration = 188
                store.media.sampleTime = .now
                store.media.playing = true
                island.tick()
                try await save(window, "island-live")
                guard island.testMode == .live(.both) else { throw PreviewFailure.render }
                try await click(window.frame.width / 2, band + 80)
                guard island.testPage == .music, island.testMode == .open else {
                    print("Music row failed", island.testPage, island.testMode)
                    throw PreviewFailure.render
                }
                island.collapse()
                try await Task.sleep(for: .milliseconds(460))
                try await click(window.frame.width / 2, band + 24)
                guard island.testPage == .tasks, island.testMode == .open else {
                    print("Task row failed", island.testPage, island.testMode)
                    throw PreviewFailure.render
                }
                island.collapse(immediate: true)
                store.config.islandPrivate = true
                try await save(window, "island-live-private")
                store.config.islandPrivate = false
                store.media.playing = false
                island.tick()
                try await Task.sleep(for: .milliseconds(470))
                guard island.testMode == .live(.tasks), window.frame.height == band + IslandRows.taskHeight
                else {
                    throw PreviewFailure.render
                }
                for outcome in [AgentOutcome.failed, .cancelled] {
                    store.assistantMonitor.demoFinish(outcome)
                    island.tick()
                    try await save(window, "island-" + outcome.rawValue)
                    guard island.testCompletion?.finish.outcome == outcome else {
                        throw PreviewFailure.render
                    }
                    store.assistantMonitor.demoTask()
                }
                store.assistantMonitor.demoFinish(.finished)
                island.tick()
                try await save(window, "island-finished")
                guard island.testCompletion?.finish.outcome == .finished, island.testMode == .live(.tasks)
                else {
                    throw PreviewFailure.render
                }
                store.config.islandPrivate = true
                try await save(window, "island-finished-private")
                store.config.islandPrivate = false
                store.assistantMonitor.demoPartner()
                island.tick()
                try await save(window, "island-split-result")
                guard island.testMode == .live(.split) else { throw PreviewFailure.render }
                store.assistantMonitor.clearDemo()
                island.tick()
                guard island.testMode == .live(.tasks) else { throw PreviewFailure.render }
                try await Task.sleep(for: .seconds(6))
                island.tick()
                guard island.testCompletion == nil, island.testMode == .compact else {
                    throw PreviewFailure.render
                }
                print("Task completion, retention and expiry verified")
                store.media.playing = true
                island.tick()
                try await save(window, "island-live-music")
                guard island.testMode == .live(.music) else { throw PreviewFailure.render }
                store.media.playing = false
                island.tick()
                try await Task.sleep(for: .milliseconds(470))
                guard window.frame == compact else { throw PreviewFailure.render }
                print("Live task, music, both row targets, privacy and shrink verified")
            }
            island.notify(.codex)
            try await save(window, "island-notice")
            try await Task.sleep(for: .seconds(3))
            guard window.frame == compact, island.testMode == .compact else { throw PreviewFailure.render }
            island.show()
            window.cancelOperation(nil)
            guard island.testMode == .compact else { throw PreviewFailure.render }
            store.page = 3
            try await save(settings, "island-settings")
            store.config.islandMinimized = true
            guard !island.testHasCamera else {
                print("Menu fallback failed")
                throw PreviewFailure.render
            }
            island.show(.notes)
            guard island.testWindow?.isVisible == true, island.testPage == .notes else {
                throw PreviewFailure.render
            }
            island.collapse(immediate: true)
            guard island.testWindow?.isVisible == false else { throw PreviewFailure.render }
            restoreIsland()
            guard island.testHasCamera == camera else {
                print("Notch restore failed")
                throw PreviewFailure.render
            }
            print("Pin, unpin, minimize, menu panel and restore verified")
            store.config.islandEnabled = false
            guard island.testWindow == nil, !window.isVisible else { throw PreviewFailure.render }
            print("Island tabs, drop, notification, auto close, escape, disable verified")
        }

        private func verifyWidgets(save: @MainActor (NSWindow, String) async throws -> Void)
            async throws
        {
            // Preview Store has persistence and clipboard polling disabled.
            let spaces = store.config.spaces
            for n in 4...9 {
                store.config.spaces.append(Space(name: "QA \(n)", symbol: "star", theme: .black))
            }
            store.config.numberShortcuts = true
            store.config.switcherShortcut = true
            store.config.historyEnabled = true
            let start = store.config.selected
            print(
                "Registered", requestedKeys.filter { registeredKeys[$0.id] != nil }.map(\.label),
                "unavailable", store.unavailableKeys)
            // Send only a Carbon application event, never a system-wide keystroke.
            func checkHotKey(_ id: UInt32) async throws {
                guard registeredKeys[id] != nil else { throw PreviewFailure.render }
                var event: EventRef?
                guard
                    CreateEvent(
                        nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed),
                        GetCurrentEventTime(), 0, &event) == noErr, let event
                else { throw PreviewFailure.render }
                defer { ReleaseEvent(event) }
                var key = EventHotKeyID(signature: DockShortcut.signature, id: id)
                guard
                    SetEventParameter(
                        event, EventParamName(kEventParamDirectObject),
                        EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &key)
                        == noErr,
                    SendEventToEventTarget(event, GetApplicationEventTarget()) == noErr
                else { throw PreviewFailure.render }
                try await Task.sleep(for: .milliseconds(120))
            }
            if store.unavailableKeys.isEmpty {
                try await checkHotKey(1)
                guard store.config.selected != start else { throw PreviewFailure.render }
                for i in store.config.spaces.indices {
                    try await checkHotKey(UInt32(2 + i))
                    guard store.config.index == i else { throw PreviewFailure.render }
                }
                try await checkHotKey(20)
                guard store.popover == Widget.clipboard.rawValue else { throw PreviewFailure.render }
                try await checkHotKey(21)
                guard store.popover == Widget.windows.rawValue else { throw PreviewFailure.render }
                store.config.optionTab = true
                if registeredKeys[21] != nil {
                    let before = store.windowStep
                    try await checkHotKey(21)
                    guard store.popover == Widget.windows.rawValue, store.windowStep == before + 1 else {
                        throw PreviewFailure.render
                    }
                    print("Verified Option Tab")
                } else {
                    print("Option Tab unavailable")
                }
                let custom = KeyChord(key: 38, mask: KeyChord.mask([.control, .option, .shift]))
                store.suspendKeys?(true)
                guard registeredKeys.isEmpty else { throw PreviewFailure.render }
                store.config.shortcutOverrides = [1: custom]
                store.suspendKeys?(false)
                guard requestedKeys.first?.chord == custom else { throw PreviewFailure.render }
                let workspace = store.config.selected
                try await checkHotKey(1)
                guard workspace != store.config.selected else { throw PreviewFailure.render }
                store.config.shortcutOverrides = nil
                print("Verified shortcut routing and reassignment")
                if let key = registeredKeys.removeValue(forKey: 20) {
                    guard UnregisterEventHotKey(key) == noErr else { throw PreviewFailure.render }
                    let workspaceKey = registeredKeys[1]
                    store.retryKeys?()
                    guard registeredKeys[20] != nil, registeredKeys[1] == workspaceKey
                    else { throw PreviewFailure.render }
                    print("Verified shortcut retry")
                }
            }
            store.popover = nil
            store.config.selected = start
            store.config.spaces = spaces
            store.config.numberShortcuts = false
            store.config.switcherShortcut = false
            store.config.historyEnabled = false
            guard registeredKeys.keys.allSatisfy({ $0 == 1 }) else { throw PreviewFailure.render }
            store.config.panelStyle = .liquid
            store.config.active.theme = .dusk
            store.config.active.widgets = [.date, .focus, .clock, .developers]
            let navigation = store.navigationMenu(target: self, action: #selector(selectItem(_:)))
            guard
                let clock = navigation.items.first(where: {
                    $0.representedObject as? String == Widget.clock.rawValue
                })
            else { throw PreviewFailure.render }
            selectItem(clock)
            guard store.popover == Widget.clock.rawValue else { throw PreviewFailure.render }
            store.popover = nil
            print("Verified keyboard menu selection")
            try await save(settings, "gallery5")
            for widget in Widget.allCases {
                store.toggleCard(widget)
                try await Task.sleep(for: .milliseconds(610))
                guard let popup = store.cards.window, popup.title == widget.title, popup.isVisible,
                    let screen = dockScreen?.visibleFrame, screen.contains(popup.frame),
                    popup.frame.height > 110
                else {
                    print("Failure", widget)
                    throw PreviewFailure.render
                }
                print("Widget", widget.rawValue, popup.frame.size)
                try await save(popup, "widget-" + widget.rawValue)
                if widget == .date {
                    try await save(panel, "tile5")
                    guard let tile = store.cards.tile(.date, dock: visibleFrame) else {
                        throw PreviewFailure.render
                    }
                    try await SceneSample.card(
                        panel: panel, popup: popup, style: .liquid, tile: tile, controller: store.cards)
                }
                if widget == .focus {
                    store.toggleFocus()
                    try await Task.sleep(for: .milliseconds(1200))
                    store.toggleFocus()
                    guard store.focus.remaining(at: Date()) == 1499, store.focus.inProgress,
                        store.focus.end == nil
                    else { throw PreviewFailure.render }
                    try await save(popup, "paused5")
                }
            }
            store.popover = nil
            print("Verified widgets", Widget.allCases.count)
            settings.close()
            showEditor()
            guard settings.contentView is NSHostingView<Editor>, settings.isVisible else {
                throw PreviewFailure.render
            }
            print("Verified reopening editor")
            store.page = 3
            try await save(settings, "settings93")
            for theme in Theme.allCases {
                store.config.active.theme = theme
                if [
                    .neonRain, .lofiRoom, .deepSpace, .ocean, .forest, .mono, .holo, .classic, .pure,
                    .dynamic,
                ].contains(theme) {
                    try await save(panel, "surface-" + theme.rawValue)
                }
                guard theme.illustrated else { continue }
                guard let scene = panel.childWindows?.first(where: { $0.ignoresMouseEvents && $0.isVisible }),
                    scene.frame.maxY > panel.frame.maxY
                else { throw PreviewFailure.decoration }
                try await save(scene, "theme-" + theme.rawValue)
            }
            for edge in Edge.allCases {
                store.config.edge = edge
                for widget in [Widget.date, .focus] {
                    try await Task.sleep(for: .milliseconds(180))
                    store.toggleCard(widget)
                    try await Task.sleep(for: .milliseconds(540))
                    guard let popup = store.cards.window, let screen = dockScreen?.visibleFrame,
                        screen.contains(popup.frame), popup.isVisible,
                        store.cards.tile(widget, dock: visibleFrame) != nil
                    else { throw PreviewFailure.render }
                    print("Edge", edge.rawValue, widget.rawValue, popup.frame.size)
                    if edge == .left && widget == .date { try await save(popup, "side-date") }
                    store.popover = nil
                }
            }
            let tools = DeveloperApp.running()
            print("Live app detection", tools.count, "Codex", tools.contains { $0.title == "Codex" })
        }
    }
#endif

#if DEBUG
    extension AppDelegate {
        private func verifyStudio(save: @MainActor (NSWindow, String) async throws -> Void) async throws {
            store.config.panelStyle = .liquid
            store.config.active.theme = .dusk
            store.config.active.widgets = [.windows]
            store.config.switcherImages = false
            let group = PersonalWidget(
                kind: .group, name: tr("Projeler", "Projects", "Proyectos"),
                items: [
                    .file(.downloadsDirectory), .file(.applicationDirectory),
                    Pin.web("https://swift.org")!,
                ])
            let samples = [
                group,
                PersonalWidget(kind: .status, name: tr("Derleme", "Build", "Compilación"), tint: 0x6ac4ff),
                PersonalWidget(
                    kind: .countdown, name: tr("Teslim", "Deadline", "Fecha límite"), tint: 0xffc168,
                    target: .now.addingTimeInterval(18270)),
                PersonalWidget(kind: .clock, name: "Tokyo", tint: 0x6ac4ff, zone: "Asia/Tokyo"),
                PersonalWidget(
                    kind: .system, name: "Mac", tint: 0x55e2c1, metrics: [.cpu, .ram, .down, .up]),
            ]
            for item in samples { store.config.active.save(item) }
            if let status = samples.first(where: { $0.kind == .status }),
                ProcessInfo.processInfo.environment["DOCKDOCK_TEST_STATUS_DIR"] != nil
            {
                try FileManager.default.createDirectory(
                    at: StatusCommand.root, withIntermediateDirectories: true)
                try Backup.encode(store.config).write(
                    to: StatusCommand.root.appending(path: "config.json"), options: .withoutOverwriting)
                _ = try StatusCommand.run([status.id.uuidString, "running", "Test", "65"])
            }
            try await save(settings, "studio-gallery")
            let controls = NSPanel(
                contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
            store.config.indicatorRGB = 0x60caff
            store.config.indicator = .glow
            let preferences = NSHostingView(
                rootView: IndicatorPicker(store: store).frame(width: 660)
                    .preferredColorScheme(.dark))
            controls.contentView = preferences
            controls.setContentSize(preferences.fittingSize)
            controls.orderFrontRegardless()
            try await save(controls, "indicators")
            controls.orderOut(nil)
            for item in samples {
                let builder = NSPanel(
                    contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
                let host = NSHostingView(
                    rootView: WidgetBuilder(store: store, spaceID: store.config.selected, draft: item))
                builder.contentView = host
                builder.setContentSize(host.fittingSize)
                builder.center()
                builder.orderFrontRegardless()
                try await save(builder, "builder-" + item.kind.rawValue)
                builder.orderOut(nil)
                store.toggleCard(item.key)
                try await Task.sleep(for: .milliseconds(550))
                guard let card = store.cards.window, card.title == item.title, card.isVisible,
                    let screen = dockScreen?.visibleFrame, screen.contains(card.frame),
                    store.cards.tile(item.key, dock: visibleFrame) != nil
                else { throw PreviewFailure.render }
                try await save(card, "custom-" + item.kind.rawValue)
                if item.kind == .status,
                    ProcessInfo.processInfo.environment["DOCKDOCK_TEST_STATUS_DIR"] != nil
                {
                    _ = try StatusCommand.run([item.id.uuidString, "success", "OK", "100"])
                    try await save(card, "custom-status-finished")
                }
                print("Custom widget", item.kind.rawValue, card.frame.size)
                store.popover = nil
            }
            store.toggleCard(.windows)
            try await Task.sleep(for: .milliseconds(650))
            guard let panel = store.cards.window else { throw PreviewFailure.render }
            store.windowStep += 1
            var heights = Set<CGFloat>()
            for layout in SwitcherLayout.allCases {
                store.config.windowLayout = layout
                try await save(panel, "switch-" + layout.rawValue)
                guard panel.isVisible, panel.frame.height >= 215, let screen = dockScreen?.visibleFrame,
                    screen.contains(panel.frame)
                else { throw PreviewFailure.render }
                heights.insert(panel.frame.height)
                print("Layout", layout.rawValue, panel.frame.size)
            }
            guard heights.count >= 4, (heights.max() ?? 0) > 400 else { throw PreviewFailure.render }
            store.popover = nil
            store.config.edge = .left
            try await Task.sleep(for: .milliseconds(360))
            store.toggleCard(group.key)
            try await Task.sleep(for: .milliseconds(650))
            guard store.cards.tile(group.key, dock: visibleFrame) != nil,
                store.cards.window?.title == group.title
            else { throw PreviewFailure.render }
            print("Verified vertical custom widget")
            store.popover = nil
            store.page = 3
            store.config.hoverMode = .live
            store.config.switcherMode = .still
            try await save(settings, "preview-options")
        }
    }
#endif
