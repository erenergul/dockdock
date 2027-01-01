import XCTest

@testable import DockDock

final class DockOptionsTests: XCTestCase {
    private var config: Configuration {
        Configuration(first: Space(name: "A", symbol: "star", theme: .glass))
    }

    func testOnlyHoveredIconCanMagnify() {
        var lens = Lens(slots: ["A", "B", "C"], over: "B", fraction: 0.45, maximum: 1.3)
        XCTAssertGreaterThan(lens.scale("C"), 1)
        lens.neighbors = false
        XCTAssertEqual(lens.scale("C"), 1)
        XCTAssertEqual(lens.scale("B"), 1.3)
        XCTAssertEqual(lens.scale("A"), 1)
    }

    func testDockOptionsRoundTripAndValidate() throws {
        var options = config
        XCTAssertNil(options.indicatorRGB)
        XCTAssertNil(options.minimizeEffect)
        XCTAssertNil(options.previewDelay)
        options.previewDelay = .fast
        options.minimizeEffect = .funnel
        options.indicator = .twin
        options.indicatorRGB = 0x86d25f
        options.magnifyNeighbors = false
        let restored = try Backup.decode(Backup.encode(options))
        XCTAssertEqual(restored.previewDelay, .fast)
        XCTAssertEqual(restored.minimizeEffect, .funnel)
        XCTAssertEqual(restored.indicator, .twin)
        XCTAssertEqual(restored.indicatorRGB, 0x86d25f)
        XCTAssertEqual(restored.magnifyNeighbors, false)
        options.indicatorRGB = 0x1000000
        XCTAssertNil(try Backup.decode(Backup.encode(options)).indicatorRGB)
    }

    func testHoverTimingOverlapsLookupAndDoesNotSlowDownOnSwitch() {
        for delay in HoverDelay.allCases {
            let first = delay.timing(switching: false)
            let next = delay.timing(switching: true)
            XCTAssertLessThan(first.lookup, first.reveal)
            XCTAssertLessThan(next.lookup, next.reveal)
            XCTAssertLessThanOrEqual(next.reveal, first.reveal)
        }
        XCTAssertLessThan(
            HoverDelay.fast.timing(switching: false).reveal, HoverDelay.normal.timing(switching: false).reveal
        )
    }

    func testMinimizeOutlineEndsAtIconOnEveryEdge() {
        let window = CGRect(x: -1300, y: 50, width: 880, height: 540)
        let icon = CGRect(x: -300, y: 16, width: 44, height: 44)
        for edge in Edge.allCases {
            for style in [MinimizeEffect.scale, .funnel] {
                func frame(_ p: CGFloat) -> CGRect {
                    style.outline(from: window, to: icon, edge: edge, progress: p).boundingBoxOfPath
                }
                XCTAssertEqual(frame(0), window)
                XCTAssertEqual(frame(1), icon)
                XCTAssertTrue(window.union(icon).contains(frame(0.5)))
            }
        }
    }

    private func fixture(_ test: (URL, String) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var options = config
        let item = PersonalWidget(kind: .status, name: "Build")
        options.active.save(item)
        options.active.save(PersonalWidget(kind: .clock, name: "Clock"))
        try Backup.encode(options).write(to: folder.appending(path: "config.json"))
        try test(folder, item.id.uuidString)
    }

    func testStatusInputStaysSeparateFromSettings() throws {
        try fixture { root, key in
            let path = root.appending(path: "config.json")
            let original = try Data(contentsOf: path)
            let id = try XCTUnwrap(UUID(uuidString: key))
            XCTAssertEqual(try StatusCommand.run(["list"], root: root), key + "\tBuild")
            let now = Date(timeIntervalSinceReferenceDate: 1)
            _ = try StatusCommand.run([key, "running", "  Test  ", "65"], root: root, now: now)
            let update = try XCTUnwrap(StatusCommand.load(id, root: root))
            XCTAssertEqual(update.progress, 65)
            XCTAssertTrue(update.summary.hasSuffix(" · Test"))
            XCTAssertEqual(update.updated, now)
            _ = try StatusCommand.run([key, "success", "OK"], root: root)
            XCTAssertEqual(StatusCommand.load(id, root: root)?.state, .success)
            XCTAssertNil(StatusCommand.load(id, root: root)?.progress)
            _ = try StatusCommand.run([key, "clear"], root: root)
            XCTAssertNil(StatusCommand.load(id, root: root))
            XCTAssertEqual(try Data(contentsOf: path), original)
        }
    }

    func testInvalidStatusNeverReplacesPreviousData() throws {
        try fixture { root, key in
            let id = try XCTUnwrap(UUID(uuidString: key))
            _ = try StatusCommand.run([key, "idle", "Waiting"], root: root)
            let args = [
                ["../", "clear"], [UUID().uuidString, "running", "Job"], [key, "unknown", "Job"],
                [key, "running", "A", "101"], [key, "error", "A", "-1"], [key, "running", "A", "x"],
                [key, "idle", " "], [key, "success", "A\nB"],
                [key, "running", String(repeating: "x", count: 513)],
            ]
            for input in args { XCTAssertThrowsError(try StatusCommand.run(input, root: root)) }
            XCTAssertEqual(StatusCommand.load(id, root: root)?.text, "Waiting")
        }
    }
}
