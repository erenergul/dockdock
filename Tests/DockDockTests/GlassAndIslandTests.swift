import XCTest

@testable import DockDock

final class GlassAndIslandTests: XCTestCase {
    func testGlassLevelBelongsToWorkspaceAndSurvivesBackup() throws {
        var config = Configuration(first: Space(name: "One", symbol: "star", theme: .glass))
        config.spaces.append(Space(name: "Two", symbol: "sun", theme: .liquidGlass))
        XCTAssertNil(config.active.glassTransparency)
        XCTAssertEqual(config.active.transparency, 0.68)
        config.active.theme = .liquidGlass
        config.active.transparency = 0.87
        config.next()
        config.active.transparency = 0.18
        let saved = try Backup.decode(Backup.encode(config))
        XCTAssertEqual(saved.spaces.map(\.transparency), [0.87, 0.18])
        XCTAssertEqual(saved.active.theme, .liquidGlass)
        config.active.transparency = 2
        XCTAssertEqual(config.active.transparency, 1)
        config.active.transparency = -1
        XCTAssertEqual(config.active.transparency, 0)
    }

    func testTwoProvidersKeepStableSidesWhileTitlesRotate() {
        let reports: [Widget: AssistantReport] = [
            .antigravity: .init(tasks: ["C"]), .codex: .init(tasks: ["A", "B"]),
        ]
        let pair = IslandTaskLine.columns(reports, completions: [:], index: 1, hidden: false)
        XCTAssertEqual(pair.map(\.agent), [.codex, .antigravity])
        XCTAssertEqual(pair.compactMap(\.title), ["B", "C"])
        let privatePair = IslandTaskLine.columns(reports, completions: [:], index: 1, hidden: true)
        XCTAssertTrue(privatePair.allSatisfy { $0.title == nil })
        let one = IslandTaskLine.columns(
            [.codex: .init(tasks: ["A", "B"])], completions: [:],
            index: 1, hidden: false)
        XCTAssertEqual(one.compactMap(\.title), ["B"])
    }

    func testOneResultLeavesTheOtherTaskVisibleAlongsideMusic() {
        let reports: [Widget: AssistantReport] = [.antigravity: .init(tasks: ["Running"])]
        let event = IslandCompletion(
            agent: .codex, finish: .init(title: "Build", outcome: .finished), shown: .now)
        let pair = IslandTaskLine.columns(reports, completions: [.codex: event], index: 0, hidden: false)
        XCTAssertEqual(pair.map(\.outcome), [.finished, nil])
        XCTAssertEqual(pair.compactMap(\.title), ["Build", "Running"])
        XCTAssertEqual(
            IslandRows.mode(camera: true, enabled: true, tasks: 2, playing: true, paired: true),
            .live(.splitMusic))
        XCTAssertEqual(
            IslandRows.mode(camera: true, enabled: false, tasks: 2, playing: true, paired: true),
            .compact)
    }

    func testEmptyIslandKeepsCameraAndHandleReachable() {
        let frame = CGRect(x: 0, y: 0, width: 1800, height: 1169)
        let layout = IslandGeometry(
            screen: frame, visible: frame, inset: 38,
            left: CGRect(x: 0, y: 1131, width: 790, height: 38),
            right: CGRect(x: 1010, y: 1131, width: 790, height: 38), button: nil)
        let idle = layout.frame(.idle)
        XCTAssertLessThan(idle.width, layout.compactWidth)
        XCTAssertLessThan(idle.height, layout.frame(.compact).height)
        XCTAssertGreaterThan(idle.width, layout.cutout)
        XCTAssertTrue(layout.compactHit(CGPoint(x: 900, y: 1126), mode: .idle))
        XCTAssertEqual(layout.frame(.live(.split)).midX, idle.midX)
    }
}
