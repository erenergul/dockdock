import AppKit
import XCTest

@testable import DockDock

final class NavigationMenuTests: XCTestCase {
    @MainActor func testKeyboardMenuIncludesOverflowWithoutRepeatingPinnedApps() {
        _ = NSApplication.shared
        let pins = (0...7).map {
            Pin(url: URL(fileURLWithPath: "/Applications/Test-\($0).app"), title: "Test \($0)")
        }
        var space = Space(
            name: "Test", symbol: "star", theme: .glass, pins: [pins[0]], widgets: [.clock, .antigravity])
        let status = PersonalWidget(kind: .status, name: "Build")
        space.save(status)
        space.place(status.key.rawValue, at: pins[0].id.uuidString)
        let store = Store(testConfiguration: Configuration(first: space))
        store.running = pins
        let menu = store.navigationMenu(target: self, action: #selector(choose(_:)))
        let items = menu.items.filter { !$0.isSeparatorItem }
        let expected =
            [status.key.rawValue, pins[0].id.uuidString, "clock"]
            + pins.dropFirst().map { $0.id.uuidString } + ["trash", "settings"]
        XCTAssertEqual(items.compactMap { $0.representedObject as? String }, expected)
        XCTAssertEqual(items.first?.title, "Build")
        XCTAssertTrue(items.allSatisfy { $0.target === self })
        XCTAssertFalse(Metrics(store, limit: 1200).overflow.isEmpty)
        store.config.showRunning = false
        store.config.active.showTrash = false
        let hidden = store.navigationMenu(target: self, action: #selector(choose(_:)))
        XCTAssertEqual(
            hidden.items.compactMap { $0.representedObject as? String },
            [status.key.rawValue, pins[0].id.uuidString, "clock", "settings"])
    }

    @MainActor func testEmptyWorkspaceStillOffersSettings() {
        _ = NSApplication.shared
        let space = Space(name: "Empty", symbol: "star", theme: .glass, widgets: [], showTrash: false)
        let store = Store(testConfiguration: Configuration(first: space))
        let menu = store.navigationMenu(target: self, action: #selector(choose(_:)))
        XCTAssertEqual(menu.items.count, 1)
        XCTAssertEqual(menu.items.first?.representedObject as? String, "settings")
    }

    @objc private func choose(_ item: NSMenuItem) {}
}
