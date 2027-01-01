import Carbon.HIToolbox
import SwiftUI
import XCTest

@testable import DockDock

final class WidgetBehaviorTests: XCTestCase {
    func testCalendarUsesLocalWeekStartAndIncludesLeapDay() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let now = try XCTUnwrap(cal.date(from: .init(year: 2024, month: 2, day: 29)))
        let grid = MonthGrid(now, calendar: cal)
        XCTAssertEqual(grid.days.count, 42)
        XCTAssertEqual(cal.component(.weekday, from: grid.days[0]), 2)
        XCTAssertEqual(grid.labels.first, cal.shortStandaloneWeekdaySymbols[1])
        XCTAssertTrue(grid.days.contains(now))
        XCTAssertEqual(grid.days.filter { cal.component(.month, from: $0) == 2 }.count, 29)
    }

    func testCalendarFiltersOverlappingDaysAcrossSpringDST() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let now = try XCTUnwrap(cal.date(from: .init(year: 2026, month: 3, day: 8)))
        let grid = MonthGrid(now, calendar: cal)
        let end = try XCTUnwrap(cal.date(byAdding: .day, value: 1, to: now))
        XCTAssertEqual(end.timeIntervalSince(now), 23 * 3600)
        let items: [Agenda.Meeting] = [
            .init(title: "Earlier", start: now - 500, end: now, allDay: false, color: .blue),
            .init(title: "Overnight", start: now - 500, end: now + 1, allDay: false, color: .red),
            .init(title: "All", start: now, end: end, allDay: true, color: .orange),
            .init(title: "Next", start: end, end: end + 10, allDay: false, color: .green),
        ]
        XCTAssertEqual(grid.events(items, on: now).map(\.title), ["Overnight", "All"])
        XCTAssertEqual(grid.events(items, on: end).map(\.title), ["Next"])
    }

    func testFocusPresetsCompleteOnceAndRestartAtChosenDuration() {
        let now = Date()
        for preset in FocusTimer.presets {
            var timer = FocusTimer(minutes: preset)
            XCTAssertEqual(timer.fraction(at: now), 1)
            timer.toggle(at: now)
            timer.toggle(at: now + 18.3)
            XCTAssertTrue(timer.inProgress)
            XCTAssertEqual(timer.remaining(at: now + 300), preset * 60 - 18)
            timer.toggle(at: now + 1000)
            let later = now + 5000
            XCTAssertTrue(timer.finishIfDue(at: later))
            XCTAssertFalse(timer.finishIfDue(at: later + 1))
            XCTAssertTrue(timer.finished)
            XCTAssertEqual(timer.text(at: later), "00:00")
            timer.toggle(at: later)
            XCTAssertEqual(timer.remaining(at: later), preset * 60)
            XCTAssertFalse(timer.finished)
        }
    }

    func testCodingAppsByBundleAndHiddenState() {
        let app = URL(fileURLWithPath: "/Applications/ChatGPT.app")
        let codex = DeveloperApp(bundleID: "com.openai.codex", url: app, active: false, hidden: false)
        XCTAssertEqual(codex?.title, "Codex")
        XCTAssertEqual(codex?.state, .background)
        XCTAssertEqual(
            DeveloperApp(
                bundleID: "com.anthropic.claudefordesktop", url: app,
                active: false, hidden: true)?.state, .hidden)
        XCTAssertNil(
            DeveloperApp(bundleID: "com.openai.codex.helper", url: app, active: true, hidden: false))
    }

    func testCodeMigrationOnlyOnce() {
        var config = Configuration(
            first: Space(name: "Kod", symbol: "chevron.left.forwardslash.chevron.right", theme: .dusk))
        config.upgradeCodePreset()
        XCTAssertEqual(config.active.widgets, [.clock, .developers])
        config.active.toggle(.developers)
        config.upgradeCodePreset()
        XCTAssertEqual(config.active.widgets, [.clock])
    }

    func testShortcutsRespectFlagsAndOptIn() {
        var config = Configuration.initial()
        XCTAssertEqual(DockShortcut.requested(config).map(\.id), [1])
        config.numberShortcuts = true
        config.historyEnabled = true
        config.switcherShortcut = true
        let keys = DockShortcut.requested(config)
        XCTAssertEqual(keys.map(\.id), [1, 20, 21, 2, 3, 4])
        for key in keys {
            XCTAssertTrue(key.matches(UInt16(key.key), flags: [.control, .option]))
            XCTAssertFalse(key.matches(UInt16(key.key), flags: [.option]))
            XCTAssertFalse(key.matches(UInt16(key.key), flags: [.control, .option, .command]))
        }
        config.optionTab = true
        let alt = DockShortcut.requested(config)[2]
        XCTAssertTrue(alt.matches(UInt16(kVK_Tab), flags: [.option]))
        XCTAssertFalse(alt.matches(UInt16(kVK_Tab), flags: [.control, .option]))
    }

    func testWorkspaceKeysSwapRemoveAndPersist() throws {
        var config = Configuration.initial()
        let ids = config.spaces.map(\.id)
        config.assignDigit(3, to: ids[0])
        XCTAssertEqual(config.workspaceDigits, [1: ids[2], 2: ids[1], 3: ids[0]])
        config.assignDigit(0, to: ids[2])
        config.assignDigit(9, to: ids[0])
        config.numberShortcuts = true
        let copy = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertEqual(copy.workspaceDigits, [2: ids[1], 9: ids[0]])
        XCTAssertEqual(DockShortcut.requested(copy).map(\.id), [1, 3, 10])
    }

    func testBaseStartsAtTileAndWidensToFillCard() {
        for pivot in [0.04, 0.5, 0.96] {
            var previous: CGFloat = 0
            for i in 0...100 {
                let foot = LiquidContour(
                    phase: Double(i) / 100, edge: .bottom, pivot: pivot,
                    sourceSpan: 95, miniature: false
                ).footprint(length: 500)
                XCTAssertTrue(foot.contains(500 * pivot))
                XCTAssertGreaterThanOrEqual(foot.lowerBound, 0)
                XCTAssertLessThanOrEqual(foot.upperBound, 500)
                let span = foot.upperBound - foot.lowerBound
                XCTAssertGreaterThanOrEqual(span, previous)
                if i == 0 { XCTAssertEqual(span, 95, accuracy: 0.001) }
                if i >= 54 { XCTAssertEqual(span, 500, accuracy: 0.001) }
                previous = span
            }
        }
    }
}
