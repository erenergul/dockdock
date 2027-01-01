import AppKit
import XCTest

@testable import DockDock

final class DockBehaviorTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1800, height: 1169)

    func testFullScreenAndIconDefaultsAreIndependentOfAutoHide() throws {
        let defaults = Configuration(first: Space(name: "Test", symbol: "star", theme: .dusk))
        var config = try Configuration.load(JSONEncoder().encode(defaults))
        XCTAssertTrue(config.hidesInFullScreen)
        XCTAssertTrue(config.dockBehavior.contains(.fullScreenNone))
        XCTAssertTrue(config.togglesActiveWindow)
        XCTAssertEqual(config.visibility, .always)
        config.hideFullScreen = false
        config.hideFrontOnClick = false
        config.visibility = .automatic
        let saved = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertFalse(saved.hidesInFullScreen)
        XCTAssertTrue(saved.dockBehavior.contains(.fullScreenAuxiliary))
        XCTAssertFalse(saved.togglesActiveWindow)
        XCTAssertEqual(saved.visibility, .automatic)
    }

    func testNotchedFullScreenAndZoomedDesktopAreDistinct() {
        func full(_ bounds: CGRect) -> Bool {
            Obstruction.fillsDisplay(bounds, screen: screen, inset: 38, primaryHeight: screen.height)
        }
        XCTAssertTrue(full(screen))
        XCTAssertTrue(full(CGRect(x: 0, y: 38, width: 1800, height: 1131)))
        XCTAssertFalse(full(CGRect(x: 0, y: 39, width: 1800, height: 1055)))
        XCTAssertFalse(full(CGRect(x: 0, y: 39, width: 1800, height: 1130)))
        XCTAssertFalse(full(CGRect(x: 0, y: 0, width: 900, height: 1169)))
    }

    func testFullScreenOnlyMatchesTheCoveredDisplay() {
        let second = CGRect(x: -1440, y: 800, width: 1440, height: 900)
        let full = CGRect(x: -1440, y: -531, width: 1440, height: 900)
        XCTAssertTrue(Obstruction.fillsDisplay(full, screen: second, inset: 0, primaryHeight: screen.height))
        XCTAssertFalse(Obstruction.fillsDisplay(full, screen: screen, inset: 38, primaryHeight: screen.height))
        XCTAssertFalse(Obstruction.fillsDisplay(screen, screen: second, inset: 0, primaryHeight: screen.height))
    }
}
