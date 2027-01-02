import AppKit
import Combine
import SwiftUI

// Use AppKit screen coordinates. The camera area itself never contains controls.
struct IslandGeometry: Equatable {
    let screen: CGRect
    let center: CGFloat
    let cutout: CGFloat
    let band: CGFloat
    let top: CGFloat
    var hasCamera: Bool { cutout > 0 }

    init(
        screen: CGRect, visible: CGRect, inset: CGFloat, left: CGRect?, right: CGRect?, button: CGRect?
    ) {
        self.screen = screen
        if let left, let right, inset >= 20, inset <= 72,
            left.maxX > screen.minX, right.minX < screen.maxX,
            right.minX > left.maxX, right.minX - left.maxX < screen.width - 140
        {
            center = (left.maxX + right.minX) / 2
            cutout = right.minX - left.maxX
            band = inset
            top = screen.maxY
        } else {
            center = button?.midX ?? screen.midX
            cutout = 0
            band = 38
            top = min(visible.maxY, button?.minY ?? visible.maxY) - 5
        }
    }
    var wing: CGFloat { 70 }
    var compactWidth: CGFloat { cutout + wing * 2 }

    // The safe area is opaque hardware. Only the wings contain visible controls.
    func compactHit(_ point: CGPoint, mode: IslandMode = .compact) -> Bool {
        let rect = frame(mode)
        return point.y >= rect.minY && point.y <= rect.maxY
            && abs(point.x - center) <= rect.width / 2 - 8
    }
    var openWidth: CGFloat { min(screen.width - 16, max(654, cutout + 400)) }
    func frame(_ mode: IslandMode) -> CGRect {
        let width: CGFloat
        let height: CGFloat
        switch mode {
        case .idle:
            width = cutout + 86
            height = band + 10
        case .signal:
            width = min(openWidth, cutout + 306)
            height = band + 16
        case .compact:
            width = compactWidth
            height = band + 16
        case .live(let rows):
            width = min(openWidth, rows.paired ? max(558, cutout + 342) : max(438, cutout + 218))
            height = band + rows.height
        case .voice(let stage):
            width = min(openWidth, max(stage == .prompt ? 488 : 540, cutout + 316))
            height = band + stage.height
        case .notice:
            width = openWidth
            height = band + 59
        case .open:
            width = openWidth
            height = band + 332
        }
        let x = min(max(screen.minX + 8, center - width / 2), screen.maxX - width - 8)
        return CGRect(x: floor(x), y: top - height, width: width, height: height)
    }
}

enum IslandPage: String, CaseIterable {
    case tasks, focus, music, shelf, calendar, todo, notes, snippets, markets
    var title: String {
        switch self {
        case .calendar: Widget.date.title
        case .todo: tr("Yapılacaklar", "To-do", "Pendientes")
        case .notes: tr("Notlar", "Notes", "Notas")
        case .snippets: tr("Metinler", "Snippets", "Textos")
        case .markets: tr("Piyasa", "Markets", "Mercados")
        case .tasks: tr("Görevler", "Tasks", "Tareas")
        case .focus: Widget.focus.title
        case .music: tr("Müzik", "Music", "Música")
        case .shelf: tr("Raf", "Shelf", "Bandeja")
        }
    }
    var symbol: String {
        switch self {
        case .calendar: "calendar"
        case .todo: "checklist"
        case .notes: "note.text"
        case .snippets: "doc.on.doc.fill"
        case .markets: "chart.xyaxis.line"
        case .tasks: "square.stack.3d.up.fill"
        case .focus: "timer"
        case .music: "waveform"
        case .shelf: "tray.fill"
        }
    }
    var tint: Color {
        switch self {
        case .calendar: Color(hex: 0xff989a)
        case .todo: Color(hex: 0x85e8cb)
        case .notes: Color(hex: 0xffd479)
        case .snippets: Color(hex: 0x92b8ff)
        case .markets: Color(hex: 0x69e8cc)
        case .tasks: Color(hex: 0xb7a1ff)
        case .focus: Color(hex: 0xffc373)
        case .music: Color(hex: 0xf999b4)
        case .shelf: Color(hex: 0x77d9f8)
        }
    }
    static let agents: [Widget] = [.codex, .antigravity, .claude]
    static func taskCount(_ reports: [Widget: AssistantReport]) -> Int {
        agents.reduce(0) { $0 + (reports[$1]?.tasks?.count ?? 0) }
    }
    static func preferred(count: Int, focusing: Bool, playing: Bool) -> Self {
        if focusing { return .focus }
        if count == 0 && playing { return .music }
        return .tasks
    }
}

enum IslandMotion {
    static let opening = 0.32
    static let closing = 0.20
    static let settle = 0.04
}

enum IslandMode: Equatable {
    case idle, compact, open, signal
    case live(IslandRows)
    case notice(Widget)
    case voice(DokiPanel)
    var voiceActive: Bool {
        if case .voice = self { return true }
        return false
    }
    var expanded: Bool {
        switch self {
        case .idle, .compact, .live, .signal: false
        case .notice, .open, .voice: true
        }
    }
}

struct IslandEvents {
    private var last: [Widget: Date] = [:]
    mutating func consume(_ reports: [Widget: AssistantReport], now: Date) -> Widget? {
        var latest: (Widget, Date)?
        for agent in IslandPage.agents {
            guard let date = reports[agent]?.lastEnd, date > (last[agent] ?? .distantPast) else {
                continue
            }
            last[agent] = date
            if (0...8).contains(now.timeIntervalSince(date)), date > (latest?.1 ?? .distantPast) {
                latest = (agent, date)
            }
        }
        return latest?.0
    }
}

@MainActor final class IslandState: ObservableObject {
    @Published var mode = IslandMode.compact
    func transition(to next: IslandMode, animated: Bool) {
        guard next != mode else { return }
        let curve =
            next != .compact && next != .idle && mode != .open
            ? Animation.timingCurve(0.19, 0.82, 0.26, 1, duration: IslandMotion.opening)
            : Animation.timingCurve(0.44, 0, 0.24, 1, duration: IslandMotion.closing)
        withAnimation(animated ? curve : nil) { mode = next }
    }
    @Published var page = IslandPage.tasks
    @Published var pinned = false
    @Published var signal: IslandSignal?
    @Published var current: IslandActivity?
    func leftPage(count: Int) -> IslandPage {
        count > 0 && current?.page == .focus ? .tasks : current?.page ?? .tasks
    }
    func rightPage(focusing: Bool, playing: Bool) -> IslandPage {
        current?.page ?? (focusing ? .focus : playing ? .music : .shelf)
    }
    @Published var taskIndex = 0
    @Published var completions: [Widget: IslandCompletion] = [:]
    @Published var agentDetail: Widget?
    var openAgent: ((Widget) -> Void)?
    var split: Bool {
        if case .live(let rows) = mode { return rows.paired }
        return false
    }
    var showingTask: Bool {
        if case .live(let rows) = mode { return rows != .music }
        return false
    }
    var open: ((IslandPage?) -> Void)?
    var close: (() -> Void)?
    var hover: ((Bool) -> Void)?
    var dropped: (([URL]) -> Bool)?
}

private final class IslandPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
    // A down/up pair can land on opposite sides of the SwiftUI hit area as the
    // panel resizes. Route camera-band presses at the window boundary.
    var cameraPress: ((CGPoint) -> Bool)?
    private var consumedPress = false
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown {
            consumedPress = cameraPress?(event.locationInWindow) == true
            if consumedPress { return }
        } else if event.type == .leftMouseUp, consumedPress {
            consumedPress = false
            return
        }
        super.sendEvent(event)
    }
    var escape: (() -> Void)?
    override func cancelOperation(_ sender: Any?) { escape?() }
}

@MainActor final class IslandController {
    private let store: Store
    private let state = IslandState()
    private var panel: IslandPanel?
    private var geometry: IslandGeometry?
    private var events = IslandEvents()
    private var subscription: AnyCancellable?
    private var hideWork: Task<Void, Never>?
    private var hoverWork: Task<Void, Never>?
    private var resizeWork: Task<Void, Never>?
    private var local: Any?
    private var global: Any?
    private var fromHover = false
    private var lastRefresh: Date = .distantPast
    private var rotation = IslandRotation()
    private var taskRotation = IslandTaskRotation()
    private weak var status: NSStatusItem?
    private var menuTitle = ""
    private var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    init(store: Store, status: NSStatusItem) {
        self.store = store
        self.status = status
        state.open = { [weak self] page in self?.show(page) }
        state.openAgent = { [weak self] agent in self?.show(.tasks, agent: agent) }
        state.close = { [weak self] in self?.collapse() }
        state.hover = { [weak self] inside in self?.hover(inside) }
        state.dropped = { [weak self] urls in self?.drop(urls) ?? false }
        subscription = store.assistantMonitor.$reports.sink { [weak self] reports in
            guard let self else { return }
            // Combine delivers the new snapshot before the monitor stores it.
            guard let agent = self.events.consume(reports, now: .now) else {
                DispatchQueue.main.async { [weak self] in self?.refreshResting() }
                return
            }
            if self.geometry?.hasCamera == true, self.store.config.islandLive != false,
                self.store.config.islandNotices != false, let finish = reports[agent]?.lastFinish
            {
                self.state.completions[agent] = IslandCompletion(agent: agent, finish: finish, shown: .now)
                self.refreshResting()
            } else {
                self.notify(agent)
            }
        }
    }

    func position(preferred: NSScreen, fullScreenDisplays: [CGRect]) {
        guard store.config.islandEnabled != false || store.doki.panelVisible else {
            shutdown()
            store.islandFeeds.suspend()
            return
        }
        let button = status?.button?.window
        let target =
            preferred.safeAreaInsets.top > 0
            ? preferred
            : NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? button?.screen ?? preferred
        var layout = IslandGeometry(
            screen: target.frame, visible: target.visibleFrame,
            inset: target.safeAreaInsets.top, left: target.auxiliaryTopLeftArea,
            right: target.auxiliaryTopRightArea, button: button?.frame)
        if store.config.islandMinimized == true || store.config.islandEnabled == false {
            let fallback = button?.screen ?? preferred
            layout = IslandGeometry(
                screen: fallback.frame, visible: fallback.visibleFrame, inset: 0, left: nil, right: nil,
                button: button?.frame)
        }
        if fullScreenDisplays.contains(layout.screen) {
            if store.doki.panelVisible { store.doki.cancel() }
            if panel != nil { shutdown() }
            return
        }
        let behavior = store.config.dockBehavior
        // The fallback status item can move when its timer changes width.
        // Keep the current panel fixed while the user is interacting with it.
        if let old = geometry, let panel,
            old == layout
                || (!old.hasCamera && !layout.hasCamera && old.screen == layout.screen
                    && old.top == layout.top && state.mode.expanded)
        {
            if panel.collectionBehavior != behavior { panel.collectionBehavior = behavior }
            if store.config.islandHover != true && fromHover { collapse() }
            refreshResting()
            if store.config.islandNotices == false, case .notice = state.mode { collapse() }
            return
        }
        shutdown()
        geometry = layout
        let window = IslandPanel(
            contentRect: layout.frame(.compact), styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        window.title = "DockDock Island"
        window.isFloatingPanel = true
        window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        window.collectionBehavior = behavior
        window.hidesOnDeactivate = false
        window.animationBehavior = .none
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.cameraPress = { [weak self, weak window] point in
            guard let self, let window, !self.state.mode.expanded, layout.hasCamera else { return false }
            let x = point.x - window.frame.width / 2
            let y = window.frame.height - point.y
            let target = layout.frame(self.state.mode)
            guard abs(x) <= target.width / 2 - 8, y >= 0, y <= target.height else { return false }
            if self.state.showingTask && y <= layout.band + IslandRows.taskHeight {
                let columns = self.columns
                let agent = columns.count == 2 ? columns[x < 0 ? 0 : 1].agent : nil
                self.show(.tasks, agent: agent)
            } else if y > layout.band {
                guard self.state.mode == .compact || self.state.mode == .idle else { return false }
                self.show()
            } else if x < -layout.cutout / 2 {
                let count = IslandPage.taskCount(self.store.assistantMonitor.reports)
                self.show(self.state.leftPage(count: count))
            } else if x > layout.cutout / 2 {
                self.show(
                    self.state.rightPage(
                        focusing: self.store.focus.inProgress, playing: self.store.media.playing))
            } else {
                self.show()
            }
            return true
        }
        window.escape = { [weak self] in self?.collapse() }
        let host = DockHost(rootView: IslandSurface(store: store, state: state, layout: layout))
        host.sizingOptions = []
        window.contentView = host
        panel = window
        window.setFrame(layout.frame(.compact), display: true)
        if layout.hasCamera { window.orderFrontRegardless() }
        if let stage = store.doki.phase.panel { voice(stage) }
        tick()
    }
    var canPresentVoice: Bool { panel != nil && geometry != nil }
    func voice(_ stage: DokiPanel?) {
        guard let panel, geometry != nil else { return }
        if let stage {
            cancelWork()
            unmonitor()
            fromHover = false
            state.pinned = false
            panel.ignoresMouseEvents = false
            resize(to: .voice(stage), animated: !reduced)
            panel.orderFrontRegardless()
            // Do not take keyboard focus from the user's target application.
            monitor()
        } else if state.mode.voiceActive {
            if store.config.islandEnabled == false { shutdown() } else { collapse() }
        }
    }
    var usesReminders: Bool { state.mode == .open && [.calendar, .todo].contains(state.page) }
    func tick() {
        guard let geometry else { return }
        let now = Date()
        store.islandFeeds.tick(now: now)
        if now.timeIntervalSince(lastRefresh) >= 60 {
            lastRefresh = now
            if !store.config.active.widgets.contains(.date) { store.agenda.refresh() }
        }
        let signal = store.signals.tick(store: store, now: now)
        if state.signal != signal { state.signal = signal }
        let values = IslandActivity.active(store: store, now: now)
        let current = rotation.select(values, rotate: store.config.islandRotate != false, at: now)
        if current != state.current { state.current = current }
        if geometry.hasCamera {
            let remaining = state.completions.filter { _, result in
                result.visible(at: now) && store.config.islandLive != false
                    && store.config.islandNotices != false
            }
            if remaining != state.completions { state.completions = remaining }
            let index = taskRotation.select(
                count: IslandPage.taskCount(store.assistantMonitor.reports),
                rotate: store.config.islandRotate != false, now: now)
            if state.taskIndex != index { state.taskIndex = index }
            refreshResting()
            return
        }
        let count = IslandPage.taskCount(store.assistantMonitor.reports)
        var labels = [String]()
        if count > 0 && state.current == nil { labels.append(String(count)) }
        if let current {
            labels.append(current.left + " " + current.right)
        } else if store.focus.inProgress {
            labels.append(store.focus.text(at: .now))
        }
        if let signal, count == 0 { labels = [signal.title, signal.detail] }
        setMenu(labels.joined(separator: " · "))
    }
    private var columns: [IslandTaskLine] {
        IslandTaskLine.columns(
            store.assistantMonitor.reports, completions: state.completions,
            index: state.taskIndex, hidden: true)
    }

    private var restingMode: IslandMode {
        let camera = geometry?.hasCamera == true
        let count = columns.count
        if camera && count == 0 && state.signal != nil && !store.media.playing { return .signal }
        if camera && count == 0 && state.current == nil && !store.media.playing && !store.focus.inProgress
            && (store.config.active.shelf?.isEmpty ?? true)
        {
            return .idle
        }
        return IslandRows.mode(
            camera: camera, enabled: store.config.islandLive != false,
            tasks: count, playing: store.media.playing && !store.media.title.isEmpty,
            paired: count == 2)
    }

    private func refreshResting() {
        guard !state.mode.expanded, restingMode != state.mode else { return }
        resize(to: restingMode, animated: !reduced)
    }

    private func resize(to next: IslandMode, animated: Bool) {
        guard let panel, let geometry else { return }
        resizeWork?.cancel()
        let target = geometry.frame(next)
        let canvas = animated ? panel.frame.union(target) : target
        if panel.frame != canvas {
            panel.setFrame(canvas, display: false)
            panel.contentView?.layoutSubtreeIfNeeded()
        }
        state.transition(to: next, animated: animated)
        if target != canvas { settleFrame(target, after: IslandMotion.opening) }
    }

    private func setMenu(_ title: String) {
        guard let status, title != menuTitle else { return }
        menuTitle = title
        status.length = title.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
        status.button?.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        status.button?.title = title
    }
    func show(_ page: IslandPage? = nil, hover: Bool = false, agent: Widget? = nil) {
        guard let layout = geometry, let panel else { return }
        if state.mode.voiceActive { store.doki.cancel() }
        store.popover = nil
        store.peek.close()
        cancelWork()
        fromHover = hover
        state.agentDetail = agent
        // The centre follows the visible activity. When idle, resume the last tool.
        if let destination = page ?? (state.showingTask ? .tasks : state.current?.page) {
            state.page = destination
        } else {
            let count = IslandPage.taskCount(store.assistantMonitor.reports)
            if count > 0 || store.focus.inProgress || store.media.playing {
                state.page = .preferred(
                    count: count, focusing: store.focus.inProgress, playing: store.media.playing)
            }
        }
        panel.ignoresMouseEvents = false
        let target = layout.frame(.open)
        if panel.frame != target {
            panel.setFrame(target, display: false)
            panel.contentView?.layoutSubtreeIfNeeded()
        }
        panel.orderFrontRegardless()
        state.transition(to: .open, animated: layout.hasCamera && !reduced)
        if !hover { panel.makeKey() }
        monitor()
    }
    func notify(_ widget: Widget) {
        guard let layout = geometry, let panel, store.config.islandNotices != false,
            state.mode != .open, !state.mode.voiceActive
        else { return }
        cancelWork()
        resize(to: .notice(widget), animated: layout.hasCamera && !reduced)
        panel.orderFrontRegardless()
        hideWork = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.collapse()
        }
    }
    private func hover(_ inside: Bool) {
        hoverWork?.cancel()
        guard store.config.islandHover == true, geometry?.hasCamera == true,
            (inside && !state.mode.expanded) || (!inside && fromHover)
        else { return }
        hoverWork = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(inside ? 360 : 470)) } catch { return }
            guard let self, let panel = self.panel, NSEvent.pressedMouseButtons == 0,
                inside || !panel.frame.contains(NSEvent.mouseLocation)
            else { return }
            if inside {
                guard let layout = self.geometry,
                    layout.compactHit(NSEvent.mouseLocation, mode: self.state.mode),
                    !self.state.mode.expanded
                else { return }
                self.show(hover: true)
            } else if !self.state.pinned && !self.state.mode.voiceActive {
                self.collapse()
            }
        }
    }
    @discardableResult func drop(_ urls: [URL]) -> Bool {
        guard geometry != nil, store.config.active.addToShelf(urls) else { return false }
        show(.shelf)
        return true
    }
    private func monitor() {
        guard local == nil else { return }
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        local = NSEvent.addLocalMonitorForEvents(matching: [clicks, .keyDown]) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53, event.window === self.panel {
                    self.collapse()
                    return nil
                }
            } else if event.window === self.panel {
                if self.fromHover { self.panel?.makeKey() }
                self.fromHover = false
                self.hoverWork?.cancel()
            } else if !self.state.pinned && !self.state.mode.voiceActive {
                self.collapse()
            }
            return event
        }
        #if DEBUG
            // Don't let unrelated clicks outside the synthetic test panel stop its run.
            if CommandLine.arguments.contains("--preview") { return }
        #endif
        global = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            if self?.state.pinned == false, self?.state.mode.voiceActive == false { self?.collapse() }
        }
    }
    private func cancelWork() {
        hoverWork?.cancel()
        hideWork?.cancel()
        resizeWork?.cancel()
    }
    private func unmonitor() {
        if let local { NSEvent.removeMonitor(local) }
        if let global { NSEvent.removeMonitor(global) }
        local = nil
        global = nil
    }
    func collapse(immediate: Bool = false) {
        if state.mode.voiceActive && store.doki.panelVisible {
            store.doki.cancel()
            return
        }
        guard let panel, let layout = geometry else { return }
        cancelWork()
        unmonitor()
        fromHover = false
        state.pinned = false
        let animate = !immediate && !reduced && layout.hasCamera
        let target = restingMode
        resize(to: target, animated: animate)
        if panel.isKeyWindow { panel.resignKey() }
        if !layout.hasCamera { panel.orderOut(nil) }
    }
    // Keep enough drawing space for the reveal, even when reversing mid-transition.
    private func settleFrame(_ rect: CGRect, after duration: Double) {
        resizeWork = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(duration + IslandMotion.settle)) } catch { return }
            guard let self, self.geometry?.frame(self.state.mode) == rect else { return }
            self.panel?.setFrame(rect, display: true)
        }
    }
    private func shutdown() {
        cancelWork()
        unmonitor()
        fromHover = false
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
        geometry = nil
        state.completions = [:]
        state.pinned = false
        state.mode = .compact
        setMenu("")
    }
    #if DEBUG
        var testCompletion: IslandCompletion? { state.completions[.codex] }
        var testAgent: Widget? { state.agentDetail }
        var testWindow: NSWindow? { panel }
        var testMode: IslandMode { state.mode }
        var testPinned: Bool { state.pinned }
        var testPage: IslandPage { state.page }
        var testHasCamera: Bool { geometry?.hasCamera == true }
    #endif
}
