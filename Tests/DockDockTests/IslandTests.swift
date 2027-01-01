import XCTest

@testable import DockDock

final class IslandTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1800, height: 1169)
    private func geometry(x: CGFloat = 0, y: CGFloat = 0) -> IslandGeometry {
        let frame = screen.offsetBy(dx: x, dy: y)
        return IslandGeometry(
            screen: frame, visible: frame.insetBy(dx: 0, dy: 40), inset: 38,
            left: CGRect(x: x, y: y + 1131, width: 790, height: 38),
            right: CGRect(x: x + 1010, y: y + 1131, width: 790, height: 38), button: nil)
    }
    func testSafeAreaAndEdges() {
        let layout = geometry()
        XCTAssertEqual(layout.cutout, 220)
        XCTAssertEqual(layout.band, 38)
        XCTAssertEqual(layout.frame(.compact), CGRect(x: 720, y: 1115, width: 360, height: 54))
        for mode in [IslandMode.compact, .open, .notice(.focus)] {
            let frame = layout.frame(mode)
            XCTAssertEqual(frame.midX, screen.midX)
            XCTAssertEqual(frame.maxY, screen.maxY)
            XCTAssertTrue(screen.contains(frame))
            XCTAssertGreaterThanOrEqual((frame.width - layout.cutout) / 2, 70)
        }
        XCTAssertLessThan(layout.frame(.notice(.codex)).height, layout.frame(.open).height)
    }
    func testOffsetDisplayAboveAndLeft() {
        let other = geometry(x: -1946, y: 430)
        XCTAssertEqual(other.center, -1046)
        XCTAssertEqual(other.frame(.open).maxY, 1599)
        XCTAssertEqual(other.frame(.notice(.codex)).midX, other.center)
    }
    func testFallbackNearBothMenuEdges() {
        let screen = CGRect(x: 70, y: 80, width: 1280, height: 800)
        for x in [70, 1328] {
            let layout = IslandGeometry(
                screen: screen, visible: CGRect(x: 70, y: 80, width: 1280, height: 774),
                inset: 0, left: nil, right: nil, button: CGRect(x: x, y: 854, width: 22, height: 26))
            XCTAssertFalse(layout.hasCamera)
            XCTAssertTrue(screen.contains(layout.frame(.open)))
            XCTAssertLessThan(layout.frame(.open).maxY, 854)
        }
    }
    func testMissingOrMirroredInsets() {
        let left = CGRect(x: 0, y: 1131, width: 900, height: 38)
        let layout = IslandGeometry(
            screen: screen, visible: screen, inset: 38, left: left, right: left, button: nil)
        XCTAssertFalse(layout.hasCamera)
        XCTAssertEqual(layout.center, screen.midX)
        XCTAssertLessThan(layout.frame(.open).maxY, screen.maxY)
    }
    func testCompletionShownOnceEvenAfterReappearing() {
        let date = Date()
        let event = AssistantReport(tasks: [], lastEnd: date)
        var tracker = IslandEvents()
        XCTAssertEqual(tracker.consume([.codex: event], now: date), .codex)
        XCTAssertNil(tracker.consume([.codex: event], now: date))
        XCTAssertNil(tracker.consume([:], now: date))
        XCTAssertNil(tracker.consume([.codex: event], now: date.addingTimeInterval(1)))
        XCTAssertEqual(tracker.consume([.claude: event], now: date), .claude)
        XCTAssertNil(tracker.consume([.antigravity: event], now: date.addingTimeInterval(30)))
        let later = AssistantReport(tasks: [], lastEnd: date.addingTimeInterval(15))
        XCTAssertEqual(tracker.consume([.codex: later], now: date.addingTimeInterval(16)), .codex)
    }
    func testMostRecentCompletionWins() {
        let now = Date()
        var tracker = IslandEvents()
        let reports: [Widget: AssistantReport] = [
            .codex: .init(lastEnd: now.addingTimeInterval(-3)),
            .claude: .init(lastEnd: now.addingTimeInterval(-1)),
            .antigravity: .init(lastEnd: now),
        ]
        XCTAssertEqual(tracker.consume(reports, now: now), .antigravity)
        XCTAssertNil(tracker.consume(reports, now: now))
    }
    func testSummaryOmitsUnreadableSources() {
        let reports: [Widget: AssistantReport] = [
            .codex: .init(tasks: ["A", "B"]), .claude: .init(tasks: ["C"]),
            .antigravity: .init(), .music: .init(tasks: ["ignored"]),
        ]
        XCTAssertEqual(IslandPage.taskCount(reports), 3)
        XCTAssertEqual(IslandPage.taskCount([:]), 0)
        XCTAssertEqual(IslandPage.preferred(count: 3, focusing: true, playing: true), .focus)
        XCTAssertEqual(IslandPage.preferred(count: 3, focusing: false, playing: true), .tasks)
        XCTAssertEqual(IslandPage.preferred(count: 0, focusing: false, playing: true), .music)
        XCTAssertEqual(IslandPage.preferred(count: 0, focusing: false, playing: false), .tasks)
    }
    func testSettingsCompatibleWithPreviousVersion() throws {
        var original = Configuration(first: Space(name: "A", symbol: "circle", theme: .eclipse))
        original.includeAssistantWidgets()
        let old = try JSONEncoder().encode(original)
        var updated = try Backup.decode(old)
        XCTAssertNil(updated.islandEnabled)
        XCTAssertNil(updated.islandHover)
        XCTAssertNil(updated.islandNotices)
        XCTAssertNil(updated.islandPrivate)
        updated.islandEnabled = false
        updated.islandHover = true
        updated.islandNotices = false
        updated.islandPrivate = true
        XCTAssertEqual(try Backup.decode(Backup.encode(updated)), updated)
    }
    func testShelfDropUsesCurrentSpaceWithoutAddingPins() {
        var settings = Configuration(first: Space(name: "A", symbol: "circle", theme: .glass))
        settings.spaces.append(Space(name: "B", symbol: "circle", theme: .pixel))
        let file = URL(fileURLWithPath: "/tmp/Example.txt")
        XCTAssertTrue(settings.active.addToShelf([file, file]))
        XCTAssertEqual(settings.active.shelf, [file])
        XCTAssertTrue(settings.active.pins.isEmpty)
        settings.next()
        XCTAssertNil(settings.active.shelf)
        XCTAssertFalse(settings.active.addToShelf([URL(string: "https://example.org")!]))
        XCTAssertNil(settings.active.shelf)
    }
}
