import AppKit
import XCTest

@testable import DockDock

final class DesktopButtonTests: XCTestCase {
    func testOnlyVisibleApplicationWindowsAreGrouped() {
        func sample(_ pid: pid_t, _ layer: Int, _ height: CGFloat, _ alpha: Double = 1) -> [String: Any] {
            [
                kCGWindowOwnerPID as String: pid,
                kCGWindowLayer as String: layer,
                kCGWindowAlpha as String: alpha,
                kCGWindowBounds as String: CGRect(x: 70, y: 30, width: 800, height: height)
                    .dictionaryRepresentation,
            ]
        }
        let windows = DesktopWindows.group([
            sample(1, 0, 650), sample(1, 0, 400), sample(2, 0, 32), sample(3, 5, 400),
            sample(4, 0, 720, 0), sample(5, 0, 632),
        ])
        XCTAssertEqual(windows[1]?.count, 2)
        XCTAssertEqual(windows[5]?.count, 1)
        XCTAssertEqual(windows.count, 2)
    }

    func testWindowMatchesWithinRoundingToleranceOnly() {
        let area = CGRect(x: -736, y: 10, width: 672, height: 551)
        XCTAssertTrue(DesktopWindows.matches(area, area.offsetBy(dx: 0.5, dy: -1)))
        XCTAssertFalse(DesktopWindows.matches(area, area.offsetBy(dx: 55, dy: 0)))
        XCTAssertFalse(DesktopWindows.matches(area, area.insetBy(dx: 14, dy: 6)))
    }

    func testEditorArrowsPreserveWidgetSlotsWithPartialOrder() throws {
        let a = Pin.file(URL(fileURLWithPath: "/Applications/Xcode.app"))
        let b = Pin.file(URL(fileURLWithPath: "/Applications/Safari.app"))
        var space = Space(name: "Apps", symbol: "star", theme: .glass, pins: [a, b], widgets: [.clock])
        space.order = [a.id.uuidString, "clock"]
        space.move(b.id, by: -1)
        XCTAssertEqual(space.keys, [b.id.uuidString, "clock", a.id.uuidString])
        let restored = try JSONDecoder().decode(Space.self, from: JSONEncoder().encode(space))
        XCTAssertEqual(restored.keys, space.keys)
        XCTAssertEqual(restored.pins, [b, a])
    }
}
