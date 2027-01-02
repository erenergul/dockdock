import XCTest

@testable import DockDock

final class StudioTests: XCTestCase {
    private var space: Space { Space(name: "Demo", symbol: "star", theme: .glass) }

    func testExistingWireNamesStayCompatible() throws {
        let names = [
            "music", "date", "clock", "weather", "water", "focus", "memory", "battery", "quick",
            "downloads", "color", "note", "disk", "cpu", "rings", "network", "clipboard", "windows",
            "developers", "codex", "antigravity", "shelf", "reminders", "audio", "claude", "folders",
        ]
        let encoded = try JSONEncoder().encode(names + DockTool.allCases.map(\.rawValue))
        XCTAssertEqual(try JSONDecoder().decode([Widget].self, from: encoded), Widget.allCases)
        XCTAssertEqual(try JSONEncoder().encode(Widget.allCases), encoded)
        XCTAssertNil(Widget(rawValue: "custom:bogus"))
    }

    func testCustomWidgetsRoundTripAndEdit() throws {
        var config = Configuration(first: space)
        let time = PersonalWidget(kind: .clock, name: " Tokyo ", zone: "Asia/Tokyo")
        var second = PersonalWidget(kind: .clock, name: "New York", zone: "America/New_York")
        config.active.save(time)
        config.active.save(second)
        config.active.place(second.key.rawValue, at: "clock")
        second.name = "NY"
        config.active.save(second)
        config.windowLayout = .stage
        let copy = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertEqual(copy, config)
        XCTAssertEqual(copy.active.creation(second.key)?.title, "NY")
        XCTAssertEqual(copy.active.creation(time.key)?.name, "Tokyo")
        XCTAssertEqual(copy.active.keys, [second.key.rawValue, "clock", time.key.rawValue])
        XCTAssertEqual(copy.active.widgets, [.clock])
    }

    func testUnpinRetainsDefinitionAndDeleteCleansOrder() {
        var current = space
        let widget = PersonalWidget(kind: .system, name: "Mac")
        current.save(widget)
        current.place(widget.key.rawValue, at: "clock")
        XCTAssertTrue(current.needsMetrics)
        XCTAssertTrue(current.unpinDrop("dockdock:\(current.id.uuidString):\(widget.key.rawValue)"))
        XCTAssertFalse(current.needsMetrics)
        XCTAssertNotNil(current.creation(widget.key))
        current.save(widget)
        XCTAssertFalse(current.displayWidgets.contains(widget.key))
        current.toggle(widget.key)
        XCTAssertTrue(current.displayWidgets.contains(widget.key))
        current.deleteCreation(widget.id)
        XCTAssertNil(current.creation(widget.key))
        XCTAssertEqual(current.keys, ["clock"])
    }

    func testGroupsRejectInvalidAndRepeatedURLs() throws {
        var group = PersonalWidget(kind: .group, name: "Web")
        XCTAssertFalse(group.valid)
        group.add(Pin(url: URL(string: "custom://bad")!, title: "Bad"))
        XCTAssertTrue(group.items.isEmpty)
        group.add(try XCTUnwrap(Pin.web("https://swift.org")))
        group.add(try XCTUnwrap(Pin.web("https://swift.org")))
        XCTAssertTrue(group.valid)
        XCTAssertEqual(group.items.count, 1)
        group.items.append(Pin(url: URL(string: "custom://bad")!, title: "Bad"))
        var config = Configuration(first: space)
        config.active.creations = [group]
        XCTAssertThrowsError(try Configuration.load(JSONEncoder().encode(config)))
    }

    func testCountdownHandlesRoundingAndDeadline() {
        let now = Date()
        var count = PersonalWidget(kind: .countdown, name: "Test", target: now + 3660.1)
        XCTAssertEqual(count.countdown(now), "01:01:01")
        count.target = now + 86401
        XCTAssertTrue(count.countdown(now, full: true).hasSuffix("00:00:01"))
        XCTAssertEqual(count.countdown(now + 86401), count.countdown(now + 99999))
    }

    func testInvalidWidgetSettings() {
        XCTAssertFalse(PersonalWidget(kind: .system, name: " ", metrics: [.ram]).valid)
        XCTAssertFalse(PersonalWidget(kind: .system, name: "Mac", metrics: []).valid)
        XCTAssertFalse(PersonalWidget(kind: .system, name: "Mac", metrics: [.ram, .ram]).valid)
        XCTAssertFalse(PersonalWidget(kind: .clock, name: "Test", zone: "Invalid/Invalid").valid)
    }

    func testNavigationWrapsWithoutSelectingMissingCells() {
        for layout in SwitcherLayout.allCases {
            XCTAssertEqual(layout.move(0, count: 0, by: -1), 0)
            for count in 1...15 {
                for i in 0..<count {
                    let down = layout.move(i, count: count, by: layout.columns)
                    XCTAssertTrue((0..<count).contains(down))
                    XCTAssertEqual(layout.move(down, count: count, by: -layout.columns), i)
                    XCTAssertEqual(layout.move(i, count: count, by: 1), (i + 1) % count)
                }
            }
        }
    }

    @MainActor func testMultipleWidgetsOccupySpaceOnBothAxes() {
        let store = Store(testConfiguration: Configuration(first: space))
        let before = Metrics(store, limit: 2000)
        store.config.active.save(PersonalWidget(kind: .system, name: "CPU"))
        store.config.active.save(PersonalWidget(kind: .system, name: "RAM"))
        let after = Metrics(store, limit: 2000)
        XCTAssertGreaterThan(after.total, before.total + 5 * before.size)
        store.config.edge = .left
        let vertical = Metrics(store, limit: 2000)
        XCTAssertLessThan(vertical.total, after.total)
        XCTAssertGreaterThan(vertical.total, before.total)
    }
}
