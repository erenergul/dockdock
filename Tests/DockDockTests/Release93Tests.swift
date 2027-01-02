import AppKit
import CoreAudio
import ScreenCaptureKit
import XCTest

@testable import DockDock

final class Release93Tests: XCTestCase {
    private func config() -> Configuration {
        var value = Configuration(
            first: Space(
                name: "Alpha", symbol: "star", theme: .kelp, widgets: [.folders, .audio, .claude, .reminders])
        )
        value.spaces.append(Space(name: "Beta", symbol: "heart", theme: .eclipse))
        value.includeAssistantWidgets()
        return value
    }
    private func temp() throws -> URL {
        let url = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        return url
    }
    func testRestoreKeepsRecoverableOriginal() throws {
        let old = config()
        let url = try temp().appendingPathComponent("settings.json")
        var value = old
        value.active.theme = .cinder
        value.keyboardNav = true
        value.changeDisplay("side") { $0.offset = 12 }
        let copy = try Backup.restore(value, over: old, at: url)
        XCTAssertEqual(try Backup.read(copy), old)
        XCTAssertEqual(try Backup.read(url), value)
        var corrupt = value
        corrupt.spaces.append(value.active)
        XCTAssertThrowsError(try Backup.restore(corrupt, over: value, at: url))
        XCTAssertEqual(try Backup.read(url), value)
    }
    func testRejectUnexpectedBackup() throws {
        var c = config()
        c.generation = 31
        XCTAssertThrowsError(try Backup.encode(c))
        c.generation = 2
        c.changeDisplay("A") { $0.offset = -22 }
        XCTAssertThrowsError(try Backup.encode(c))
        XCTAssertThrowsError(try Backup.decode(Data(repeating: 0, count: Backup.maximum + 1)))
        XCTAssertThrowsError(try Backup.decode(Data("{".utf8)))
    }
    func testDisplayReconnectAndMissingWorkspace() throws {
        var c = config()
        let second = c.spaces[1].id
        c.changeDisplay("side") {
            $0.edge = .right
            $0.space = second
            $0.offset = 19
        }
        let saved = try Backup.decode(Backup.encode(c))
        let side = saved.projected(on: "side", id: 99)
        XCTAssertEqual(side.selected, second)
        XCTAssertEqual(side.displayID, 99)
        XCTAssertEqual(side.offset, 19)
        XCTAssertEqual(side.edge, .right)
        XCTAssertEqual(c.projected(on: "other", id: 100).selected, c.selected)
        c.spaces.removeLast()
        XCTAssertEqual(c.projected(on: "side", id: 101).selected, c.selected)
    }
    func testChildChangesRemainLocal() {
        var c = config()
        let initial = c.projected(on: "secondary", id: 7)
        var updated = initial
        updated.selected = c.spaces[1].id
        updated.edge = .left
        updated.active.name = "New"
        c.merge(updated, previous: initial, key: "secondary")
        XCTAssertEqual(c.selected, initial.selected)
        XCTAssertEqual(c.edge, initial.edge)
        XCTAssertEqual(c.projected(on: "secondary", id: 8).active.name, "New")
        XCTAssertEqual(c.projected(on: "secondary", id: 8).edge, .left)
    }
    @MainActor func testSharedStateIgnoresUnrelatedUpdates() async throws {
        let main = Store(testConfiguration: config())
        let side = Store(testConfiguration: config())
        side.share(with: main)
        main.colorHex = "#001122"
        side.elapsed = 33
        main.elapsed = 30
        main.elapsed = 33
        side.colorHex = "#001122"
        side.scratch = "sample"
        main.waterCount = 5
        try await Task.sleep(for: .milliseconds(120))
        XCTAssertEqual(main.scratch, "sample")
        XCTAssertEqual(side.waterCount, 5)
        XCTAssertTrue(side.activity === main.activity)
        XCTAssertTrue(side.audio === main.audio)
    }
    func testShortcutOverride() throws {
        var c = config()
        c.keyboardNav = true
        let chord = KeyChord(key: 0, mask: KeyChord.mask([.control, .shift]))
        c.shortcutOverrides = [22: chord]
        let item = try XCTUnwrap(
            DockShortcut.requested(Backup.decode(Backup.encode(c))).first { $0.id == 22 })
        XCTAssertTrue(item.matches(0, flags: [.control, .shift]))
        XCTAssertFalse(item.matches(0, flags: [.control, .option]))
        XCTAssertEqual(item.label, "⌃⇧A")
        c.shortcutOverrides = [22: KeyChord(key: 0, mask: 0)]
        XCTAssertThrowsError(try Backup.encode(c))
        c.shortcutOverrides = [99: chord]
        XCTAssertThrowsError(try Backup.encode(c))
    }
    func testLocaleResolution() {
        XCTAssertEqual(Language.resolve(nil, system: "es-MX"), "es")
        XCTAssertEqual(Language.resolve("tr", system: "es-ES"), "tr")
        XCTAssertEqual(Language.resolve("x", system: "de-DE"), "en")
    }
    func testSecondaryCannotOverwriteConcurrentPrimaryEdit() {
        var main = config()
        let first = main.projected(on: "B", id: 2)
        var changed = first
        changed.spaces[1].name = "Secondary"
        main.active.name = "Primary"
        main.merge(changed, previous: first, key: "B")
        XCTAssertEqual(main.spaces.map(\.name), ["Primary", "Secondary"])
    }
    func testFolderOrderingHiddenItemsAndDisconnect() throws {
        let root = try temp()
        let folder = root.appendingPathComponent("Z")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        for name in [".hidden", "test10", "test2"] { try Data().write(to: root.appendingPathComponent(name)) }
        let rows = try FolderItem.list(root)
        XCTAssertEqual(rows.map(\.url.lastPathComponent), ["Z", "test2", "test10"])
        XCTAssertEqual(rows.map(\.folder), [true, false, false])
        try FileManager.default.removeItem(at: folder)
        XCTAssertThrowsError(try FolderItem.list(folder))
    }
    func testOddScreenBounds() {
        let screen = CGRect(x: -1301, y: -30, width: 1301, height: 780)
        let old = CGRect(x: 0, y: 0, width: 1800, height: 200)
        let left = WindowAction.left.frame(in: screen, current: old)
        let right = WindowAction.right.frame(in: screen, current: old)
        XCTAssertEqual(left.union(right), screen)
        XCTAssertEqual(left.maxX, right.minX)
        let centered = WindowAction.center.frame(in: screen, current: old)
        XCTAssertTrue(screen.contains(centered))
        XCTAssertEqual(centered.midY, screen.midY)
        XCTAssertEqual(WindowAction.minimize.frame(in: screen, current: old), old)
    }
    func testClaudeProfileUsesOptionalStatusLine() throws {
        for quota in [false, true] {
            let data = try ClaudeBridge.profile(binary: "/a b/c'd", includeQuota: quota)
            let dict = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(dict["statusLine"] != nil, quota)
            XCTAssertEqual((dict["hooks"] as? [String: Any])?.count, 4)
        }
    }
    func testClaudeIgnoresPromptAndDetectsStopOnce() throws {
        let dir = try temp()
        let now = Date.now
        let start = Data(
            #"{"hook_event_name":"UserPromptSubmit","session_id":"a-1","cwd":"/private/Demo","prompt":"NO-PERSIST"}"#
                .utf8)
        _ = try ClaudeBridge.handle(start, quota: false, at: dir, now: now)
        let active = ClaudeBridge.report(at: dir, now: now)
        XCTAssertEqual(active.tasks, ["Demo"])
        let file = try String(contentsOf: dir.appendingPathComponent("session-a-1.json"), encoding: .utf8)
        XCTAssertFalse(file.contains("NO-PERSIST"))
        XCTAssertFalse(file.contains("private"))
        let stop = Data(#"{"hook_event_name":"Stop","session_id":"a-1"}"#.utf8)
        _ = try ClaudeBridge.handle(stop, quota: false, at: dir, now: now)
        let ended = ClaudeBridge.report(at: dir, now: now)
        XCTAssertEqual(ended.tasks, [])
        XCTAssertTrue(ended.hasEnded(since: active))
        XCTAssertFalse(ended.hasEnded(since: ended))
        XCTAssertFalse(AssistantReport().hasEnded(since: active))
    }
    func testClaudeRejectsUnsafeIDAndOversizedData() throws {
        let dir = try temp()
        let invalid = Data(#"{"hook_event_name":"UserPromptSubmit","session_id":"../x"}"#.utf8)
        _ = try ClaudeBridge.handle(invalid, quota: false, at: dir, now: .now)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
        let input = dir.appendingPathComponent("long")
        try Data(repeating: 32, count: 2_097_153).write(to: input)
        let file = try FileHandle(forReadingFrom: input)
        defer { try? file.close() }
        XCTAssertThrowsError(try ClaudeBridge.readInput(file))
    }
    func testQuotaRoundingExpiryAndStaleness() throws {
        let now = Date.now
        let dir = try temp()
        let data = Data(
            """
            {"rate_limits":{"five_hour":{"used_percentage":27.3,"resets_at":\(now.timeIntervalSince1970+3600)},"seven_day":{"used_percentage":4,"resets_at":1}}}
            """.utf8)
        _ = try ClaudeBridge.handle(data, quota: true, at: dir, now: now)
        let result = ClaudeBridge.report(at: dir, now: now)
        XCTAssertEqual(result.limits.map(\.remaining), [73])
        XCTAssertFalse(result.stale(at: now))
        XCTAssertTrue(result.stale(at: now.addingTimeInterval(901)))
        XCTAssertTrue(ClaudeBridge.report(at: dir, now: now.addingTimeInterval(3601)).limits.isEmpty)
    }
    func testLocalTimedData() {
        let rows = TimedLine.parse("[offset:-100]\n[01:01.10][00:05.10]B\n[00:03.1]A\n[00:78.0]invalid")
        XCTAssertEqual(rows.map(\.text), ["A", "B", "B"])
        XCTAssertNil(TimedLine.index(in: rows, at: 2.9))
        XCTAssertEqual(TimedLine.index(in: rows, at: 3), 0)
        XCTAssertEqual(TimedLine.index(in: rows, at: 5), 1)
        XCTAssertEqual(TimedLine.index(in: rows, at: 65), 2)
    }
    func testCareAndScenes() throws {
        var profile = PetProgress()
        let start = Date.now
        for n in 0..<5 {
            let time = start.addingTimeInterval(Double(n * 60))
            profile.care(play: false, now: time)
            profile.care(play: false, now: time)
        }
        XCTAssertEqual(profile.level, 2)
        XCTAssertEqual(profile.meals, 5)
        XCTAssertEqual(
            try JSONDecoder().decode(PetProgress.self, from: JSONEncoder().encode(profile)), profile)
        XCTAssertEqual(Theme.allCases.count, 25)
        XCTAssertEqual(Theme.allCases.filter(\.illustrated).count, 13)
    }
    func testLocalUpgradeReadOnly() throws {
        guard let path = ProcessInfo.processInfo.environment["DOCKDOCK_TEST_UPGRADE"] else {
            throw XCTSkip("Set DOCKDOCK_TEST_UPGRADE to a local copy of an earlier settings file")
        }
        let url = URL(fileURLWithPath: path)
        let data = try Data(contentsOf: url)
        let original = try JSONDecoder().decode(Configuration.self, from: data)
        let upgraded = try Backup.decode(data)
        XCTAssertTrue(original.spaces.map(\.id) == upgraded.spaces.map(\.id))
        XCTAssertTrue(original.selected == upgraded.selected)
        let restored = try Backup.decode(Backup.encode(upgraded))
        XCTAssertTrue(upgraded == restored)
        XCTAssertTrue(try Data(contentsOf: url) == data)
    }
    func testOutputDiscoveryReadOnly() throws {
        guard ProcessInfo.processInfo.environment["DOCKDOCK_TEST_AUDIO_READ"] == "1" else {
            throw XCTSkip("Optional read-only output device check")
        }
        let list = SoundHardware.outputs()
        let id = try XCTUnwrap(
            SoundHardware.read(SoundHardware.system, kAudioHardwarePropertyDefaultOutputDevice))
        XCTAssertTrue(list.contains { $0.id == id && !$0.name.isEmpty })
        if let level = SoundHardware.volume(id) { XCTAssertTrue((0...1).contains(level)) }
        print("Output discovery verified", list.count)
    }
    @MainActor func testFourStreamsReleaseFrames() async throws {
        guard #available(macOS 14.4, *), ProcessInfo.processInfo.environment["DOCKDOCK_TEST_CAPTURE"] == "1",
            CGPreflightScreenCaptureAccess()
        else { throw XCTSkip("Requires existing screen capture grant") }
        _ = NSApplication.shared
        let panels = (0..<4).map { n in
            let panel = NSPanel(
                contentRect: CGRect(x: 30 + n * 135, y: 50, width: 128, height: 90),
                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.isOpaque = true
            panel.level = .floating
            panel.backgroundColor = .systemIndigo
            panel.orderFrontRegardless()
            return panel
        }
        defer { for panel in panels { panel.orderOut(nil) } }
        try await Task.sleep(for: .milliseconds(180))
        let content = try await SCShareableContent.currentProcess
        let cards = try panels.map { panel in
            let source = try XCTUnwrap(
                content.windows.first { $0.windowID == CGWindowID(panel.windowNumber) })
            return WindowCard(
                id: source.windowID, name: "QA", frame: source.frame, image: nil, source: source)
        }
        defer { cards.forEach { $0.feed.setMode(.off) } }
        let measure = ProcessInfo.processInfo.environment["DOCKDOCK_TEST_LOAD"] == "1"
        func sample(_ label: String) async throws {
            guard measure else { return }
            let start = Date.now
            let cpu = clock()
            for tick in 0..<50 {
                for panel in panels {
                    panel.backgroundColor = NSColor(
                        calibratedHue: 0.62 + abs(sin(Double(tick) * 0.12)) * 0.08, saturation: 0.55,
                        brightness: 0.66, alpha: 1)
                    panel.display()
                }
                try await Task.sleep(for: .milliseconds(80))
            }
            let percent =
                Double(clock() - cpu) * 100 / Double(CLOCKS_PER_SEC) / Date.now.timeIntervalSince(start)
            var usage = rusage()
            getrusage(RUSAGE_SELF, &usage)
            print("Load", label, "CPU", percent, "peak MiB", usage.ru_maxrss / 1_048_576)
        }
        try await sample("off")
        let start = ContinuousClock.now
        try await WindowFeed.prepare(cards, columns: 4)
        for _ in 0..<50 where cards.contains(where: { !$0.feed.playing }) {
            try await Task.sleep(for: .milliseconds(50))
        }
        print("Four streams", start.duration(to: .now))
        XCTAssertTrue(cards.allSatisfy { $0.feed.playing && $0.feed.image != nil })
        let first = cards.map { $0.feed.image }
        for panel in panels {
            panel.backgroundColor = .systemOrange
            panel.display()
        }
        for _ in 0..<50 where cards.indices.contains(where: { cards[$0].feed.image === first[$0] }) {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(
            cards.indices.allSatisfy { cards[$0].feed.image != nil && cards[$0].feed.image !== first[$0] })
        try await sample("live")
        cards.forEach { $0.feed.setMode(.off) }
        XCTAssertTrue(cards.allSatisfy { !$0.feed.playing && $0.feed.image == nil })
    }
}
