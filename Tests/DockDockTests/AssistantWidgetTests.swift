import XCTest

@testable import DockDock

final class AssistantWidgetTests: XCTestCase {
    private let codex = DeveloperApp(
        bundleID: "com.openai.codex", url: URL(fileURLWithPath: "/Applications/ChatGPT.app"),
        active: false, hidden: false)!
    private let gravity = DeveloperApp(
        bundleID: "com.google.antigravity", url: URL(fileURLWithPath: "/Applications/Antigravity.app"),
        active: false, hidden: true)!

    func testMatchesDesktopAppsByIdentifierOnly() {
        XCTAssertEqual(codex.assistantWidget, .codex)
        XCTAssertEqual(gravity.assistantWidget, .antigravity)
        XCTAssertEqual(gravity.state, .hidden)
        XCTAssertEqual(codex.state, .background)
        let other = DeveloperApp(
            bundleID: "com.openai.chat", url: codex.url, active: true, hidden: false)
        XCTAssertNil(other?.assistantWidget)
        let helper = DeveloperApp(
            bundleID: "com.openai.codex.helper", url: codex.url, active: true, hidden: false)
        XCTAssertNil(helper?.assistantWidget)
    }

    func testRunningAppsControlVisibilityWithoutLosingOrder() {
        var space = Space(name: "A", symbol: "star", theme: .glass)
        space.includeAssistantWidgets()
        space.place("antigravity", at: "clock")
        XCTAssertEqual(space.visibleKeys(for: []), ["clock"])
        XCTAssertEqual(space.visibleKeys(for: [codex]), ["clock", "codex"])
        XCTAssertEqual(space.visibleKeys(for: [gravity]), ["antigravity", "clock"])
        XCTAssertEqual(space.visibleKeys(for: [gravity, codex]), ["antigravity", "clock", "codex"])
        XCTAssertEqual(space.visibleKeys(for: [codex, codex, gravity]), space.keys)
    }

    func testRemovingOneWidgetPersistsInOneWorkspace() throws {
        var config = Configuration(first: Space(name: "A", symbol: "star", theme: .glass))
        config.spaces.append(Space(name: "B", symbol: "star", theme: .dusk))
        config.includeAssistantWidgets()
        config.active.toggle(.codex)
        var restored = try Configuration.load(JSONEncoder().encode(config))
        restored.includeAssistantWidgets()
        XCTAssertEqual(restored.active.visibleKeys(for: [codex, gravity]), ["clock", "antigravity"])
        restored.next()
        XCTAssertEqual(
            restored.active.visibleKeys(for: [codex, gravity]), ["clock", "codex", "antigravity"])
    }

    @MainActor func testDockCapacityAndRunningIconsFollowWidgets() {
        var config = Configuration(first: Space(name: "A", symbol: "star", theme: .glass))
        config.includeAssistantWidgets()
        let store = Store(testConfiguration: config)
        let empty = Metrics(store, limit: 1200)
        store.running = [.file(codex.url), .file(gravity.url)]
        store.developers = [codex, gravity]
        let both = Metrics(store, limit: 1200)
        XCTAssertEqual(both.keys, ["clock", "codex", "antigravity"])
        XCTAssertTrue(both.extra.isEmpty)
        XCTAssertGreaterThan(both.total, empty.total)
        store.config.active.toggle(.codex)
        XCTAssertEqual(store.additional.map(\.url), [codex.url])
        store.config.active.add(.file(codex.url))
        XCTAssertTrue(store.additional.isEmpty)
        store.config.edge = .right
        let side = Metrics(store, limit: 800)
        XCTAssertTrue(side.vertical)
        XCTAssertEqual(side.keys.count, 3)
        store.developers = []
        store.running = []
        XCTAssertEqual(Metrics(store, limit: 800).keys.count, 2)
    }
}
