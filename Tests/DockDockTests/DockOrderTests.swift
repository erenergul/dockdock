import AppKit
import XCTest

@testable import DockDock

final class DockOrderTests: XCTestCase {
    private func app(_ n: Int) -> Pin {
        Pin(url: URL(fileURLWithPath: "/Applications/Example \(n).app"), title: "App \(n)")
    }

    @MainActor func testAllDirectionsAndSurfacesAgree() throws {
        _ = NSApplication.shared
        let apps = (0...4).map(app)
        let space = Space(
            name: "Home", symbol: "star", theme: .glass,
            pins: Array(apps.prefix(2)), widgets: [.clock, .focus])
        let store = Store(testConfiguration: Configuration(first: space))
        store.running = apps
        var expected = space.keys + apps.dropFirst(2).map { $0.id.uuidString }
        XCTAssertEqual(store.dockItems.keys, expected)
        for (a, b) in [(6, 0), (2, 6), (1, 4), (5, 3), (0, 2), (6, 1)] {
            XCTAssertTrue(store.arrange(expected[a], at: expected[b]))
            expected.insert(expected.remove(at: a), at: b)
            XCTAssertEqual(store.dockItems.keys, expected)
            XCTAssertEqual(Metrics(store, limit: 1000).keys, expected)
            XCTAssertEqual(Metrics(store, limit: 750, preview: true).keys, expected)
            let menu = store.navigationMenu(target: self, action: #selector(choose(_:)))
            XCTAssertEqual(
                menu.items.compactMap { $0.representedObject as? String }, expected + ["trash", "settings"])
            XCTAssertEqual(store.config.active.pins.count, 2)
        }
    }

    @MainActor func testClosedRunningAppLeavesNoGapAndRetainsPlaceOnRestart() throws {
        let a = app(0)
        let b = app(1)
        let space = Space(name: "Home", symbol: "star", theme: .glass, pins: [a], widgets: [.clock, .focus])
        let store = Store(testConfiguration: Configuration(first: space))
        store.running = [b]
        XCTAssertTrue(store.arrange(b.id.uuidString, at: "clock"))
        store.running = []
        XCTAssertEqual(store.dockItems.keys, space.keys)
        XCTAssertFalse(store.arrange(b.id.uuidString, at: "clock"))
        XCTAssertTrue(store.arrange("focus", at: "clock"))
        let restored = try Configuration.load(JSONEncoder().encode(store.config))
        let second = Store(testConfiguration: restored)
        let reopened = app(1)
        second.running = [reopened]
        XCTAssertEqual(second.dockItems.keys, [a.id.uuidString, reopened.id.uuidString, "focus", "clock"])
        second.config.showRunning = false
        XCTAssertEqual(second.dockItems.keys, [a.id.uuidString, "focus", "clock"])
    }

    @MainActor func testPinningAndUnpinningKeepTheSamePosition() {
        let apps = (0...3).map(app)
        let space = Space(name: "Home", symbol: "star", theme: .glass, pins: [apps[0]])
        let store = Store(testConfiguration: Configuration(first: space))
        store.running = apps
        let expected = store.dockItems.keys
        store.pinRunning(apps[2])
        XCTAssertEqual(store.dockItems.keys, expected)
        XCTAssertEqual(store.config.active.pins.count, 2)
        store.unpin(apps[2])
        XCTAssertEqual(store.dockItems.keys, expected)
        XCTAssertEqual(store.config.active.pins, [apps[0]])
        store.running = []
        XCTAssertEqual(store.dockItems.keys, space.keys)
    }

    @MainActor func testOverflowAppCanMoveFromEditorToFirstSlot() {
        let store = Store(
            testConfiguration: Configuration(first: Space(name: "Home", symbol: "star", theme: .glass)))
        store.running = (0..<8).map(app)
        let last = store.running.last!
        XCTAssertEqual(Metrics(store, limit: 1000).overflow.last, last)
        XCTAssertTrue(store.arrange(last.id.uuidString, at: "clock"))
        let metrics = Metrics(store, limit: 1000)
        XCTAssertEqual(metrics.keys.first, last.id.uuidString)
        XCTAssertEqual(metrics.overflow.count, 4)
        XCTAssertFalse(metrics.overflow.contains(last))
        XCTAssertTrue(store.config.active.pins.isEmpty)
    }

    @MainActor func testWorkspacePositionsAreIndependent() {
        let home = Space(name: "Home", symbol: "house", theme: .glass, widgets: [.clock])
        let work = Space(name: "Work", symbol: "star", theme: .glass, widgets: [.clock])
        var config = Configuration(first: home)
        config.spaces.append(work)
        let store = Store(testConfiguration: config)
        let live = app(3)
        store.running = [live]
        XCTAssertTrue(store.arrange(live.id.uuidString, at: "clock"))
        store.config.selected = work.id
        XCTAssertEqual(store.dockItems.keys, ["clock", live.id.uuidString])
        XCTAssertNil(store.config.active.order)
        store.config.selected = home.id
        XCTAssertEqual(store.dockItems.keys, [live.id.uuidString, "clock"])
    }

    @objc private func choose(_ item: NSMenuItem) {}
}
