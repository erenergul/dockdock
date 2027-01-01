import XCTest

@testable import DockDock

final class Island97Tests: XCTestCase {
    func testLiveModeUsesBothSourcesAndRespectsOptOut() {
        func mode(_ tasks: Int, _ playing: Bool) -> IslandMode {
            IslandRows.mode(camera: true, enabled: true, tasks: tasks, playing: playing)
        }
        XCTAssertEqual(mode(0, false), .compact)
        XCTAssertEqual(mode(2, false), .live(.tasks))
        XCTAssertEqual(mode(0, true), .live(.music))
        XCTAssertEqual(mode(2, true), .live(.both))
        XCTAssertEqual(IslandRows.mode(camera: false, enabled: true, tasks: 1, playing: true), .compact)
        XCTAssertEqual(IslandRows.mode(camera: true, enabled: false, tasks: 1, playing: true), .compact)
    }

    func testTitleAndPrivacyAcrossAgents() {
        let reports: [Widget: AssistantReport] = [
            .codex: .init(tasks: ["A", "B"]), .claude: .init(tasks: ["C"]),
            .antigravity: .init(), .music: .init(tasks: ["ignored"]),
        ]
        XCTAssertEqual(IslandTaskLine.selected(reports, index: 1, hideTitles: false)?.title, "B")
        let line = IslandTaskLine.selected(reports, index: 2, hideTitles: true)
        XCTAssertEqual(line?.agent, .claude)
        XCTAssertNil(line?.title)
        XCTAssertNil(IslandTaskLine.selected(reports, index: 3, hideTitles: false))
    }

    func testTaskRotationShrinksSafelyAndRespectsSetting() {
        let now = Date()
        var rotation = IslandTaskRotation()
        XCTAssertEqual(rotation.select(count: 3, rotate: true, now: now), 0)
        XCTAssertEqual(rotation.select(count: 3, rotate: true, now: now.addingTimeInterval(14)), 0)
        XCTAssertEqual(rotation.select(count: 3, rotate: true, now: now.addingTimeInterval(15)), 1)
        XCTAssertEqual(rotation.select(count: 3, rotate: true, now: now.addingTimeInterval(30)), 2)
        XCTAssertEqual(rotation.select(count: 2, rotate: true, now: now.addingTimeInterval(31)), 0)
        XCTAssertEqual(rotation.select(count: 2, rotate: false, now: now.addingTimeInterval(52)), 0)
    }

    func testHandleAndRowsAreBelowCamera() {
        let screen = CGRect(x: 0, y: 0, width: 1800, height: 1169)
        let layout = IslandGeometry(screen: screen, visible: screen, inset: 38,
            left: CGRect(x: 0, y: 1131, width: 790, height: 38),
            right: CGRect(x: 1010, y: 1131, width: 790, height: 38), button: nil)
        let handle = CGPoint(x: 900, y: 1123)
        XCTAssertTrue(layout.compactHit(handle))
        XCTAssertFalse(layout.compactHit(CGPoint(x: 900, y: 1090)))
        for mode in [IslandMode.live(.tasks), .live(.music), .live(.both)] {
            XCTAssertEqual(layout.frame(mode).maxY, layout.top)
            XCTAssertTrue(layout.compactHit(CGPoint(x: 900, y: 1090), mode: mode))
            XCTAssertFalse(mode.expanded)
        }
        XCTAssertTrue(layout.compactHit(CGPoint(x: 900, y: 1046), mode: .live(.both)))
    }
}
