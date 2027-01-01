import XCTest

@testable import DockDock

final class Island95Tests: XCTestCase {
    func testCustomTimerRoundTrip() throws {
        let now = Date()
        var timer = FocusTimer(seconds: 765)
        XCTAssertEqual(timer.text(at: now), "12:45")
        timer.toggle(at: now)
        let restored = FocusTimer.restore(try JSONEncoder().encode(timer), at: now.addingTimeInterval(20))
        XCTAssertEqual(restored.remaining(at: now.addingTimeInterval(20)), 745)
        XCTAssertEqual(restored.resetTimer.duration, 765)
        XCTAssertEqual(FocusTimer(seconds: -22).duration, 1)
        XCTAssertEqual(FocusTimer(seconds: 9999).duration, 3600)
        let broken = Data(#"{"minutes":1,"customSeconds":0,"paused":0}"#.utf8)
        XCTAssertEqual(FocusTimer.restore(broken, at: now), FocusTimer())
    }
    func testSprintBoundaryAndCustomReset() {
        let now = Date()
        var timer = FocusTimer.pomodoro(.init(focus: 17, rest: 2, rounds: 3), now: now)
        timer.toggle(at: now.addingTimeInterval(17 * 60))
        XCTAssertEqual(timer.plan?.resting, true)
        XCTAssertEqual(timer.resetTimer.duration, 17 * 60)
    }
    func testSessionRoundTripAndWake() throws {
        let start = Date()
        var value = FocusTimer.pomodoro(.init(focus: 17, rest: 3, rounds: 3), now: start)
        XCTAssertEqual(value.minutes, 17)
        XCTAssertTrue(value.finishIfDue(at: start.addingTimeInterval(17 * 60)))
        XCTAssertEqual(value.plan?.resting, true)
        XCTAssertEqual(value.minutes, 3)
        XCTAssertEqual(value.plan?.round, 1)
        let data = try JSONEncoder().encode(value)
        let restored = FocusTimer.restore(data, at: start.addingTimeInterval(42 * 60))
        XCTAssertEqual(restored.plan?.round, 3)
        XCTAssertEqual(restored.remaining(at: start.addingTimeInterval(42 * 60)), 15 * 60)
        let ended = FocusTimer.restore(data, at: start.addingTimeInterval(60 * 60))
        XCTAssertTrue(ended.finished)
        XCTAssertNil(ended.plan)
    }
    func testSkipPauseAndFinalRound() {
        let now = Date()
        var timer = FocusTimer.pomodoro(.init(focus: 25, rest: 5, rounds: 2), now: now)
        timer.toggle(at: now.addingTimeInterval(30))
        XCTAssertEqual(timer.remaining(at: now.addingTimeInterval(60)), 1470)
        timer.advance(at: now)
        XCTAssertEqual(timer.minutes, 5)
        timer.advance(at: now)
        XCTAssertEqual(timer.plan?.round, 2)
        timer.advance(at: now)
        XCTAssertTrue(timer.finished)
        XCTAssertNil(timer.end)
        XCTAssertFalse(SprintPlan(focus: 30, rest: 0, rounds: 2).valid)
        XCTAssertFalse(SprintPlan(focus: 30, rest: 5, rounds: 0).valid)
    }
    func testReorderKeepsNewTabsAndIgnoresUnknowns() {
        let order = IslandPage.ordered(["todo", "todo", "unknown", "scores", "tasks"])
        XCTAssertEqual(Array(order.prefix(3)), [.todo, .scores, .tasks])
        XCTAssertEqual(Set(order), Set(IslandPage.allCases))
        XCTAssertEqual(order.count, 10)
    }
    func testActivityRotation() {
        var rotation = IslandRotation()
        let items: [IslandActivity] = [
            .init(page: .tasks, left: "A", right: "B"), .init(page: .music, left: "C", right: "D"),
        ]
        let t = Date()
        XCTAssertEqual(rotation.select(items, rotate: true, at: t)?.page, .tasks)
        XCTAssertEqual(rotation.select(items, rotate: true, at: t.addingTimeInterval(14))?.page, .tasks)
        XCTAssertEqual(rotation.select(items, rotate: true, at: t.addingTimeInterval(15))?.page, .music)
        XCTAssertEqual(rotation.select(items, rotate: false, at: t.addingTimeInterval(20))?.page, .tasks)
        XCTAssertNil(rotation.select([], rotate: true, at: t.addingTimeInterval(22)))
    }
    @MainActor func testLocalDataPersistenceAndCorruptFile() async throws {
        let root = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let target = root.appendingPathComponent("items.json")
        let library = IslandLibrary(url: target)
        var one = IslandRecord(kind: .todo, name: "a", group: "A")
        let two = IslandRecord(kind: .todo, name: "b", group: "B")
        let text = IslandRecord(kind: .snippet, name: "ü", body: "Şehir")
        library.save(one)
        library.save(two)
        library.save(text)
        library.move(one.id, before: two.id)
        one.done = true
        library.save(one)
        XCTAssertEqual(library.error, "")
        XCTAssertEqual(IslandLibrary(url: target).entries, [text, one, two])
        library.remove(two.id)
        XCTAssertEqual(IslandLibrary(url: target).entries, [text, one])
        let permissions =
            try FileManager.default.attributesOfItem(atPath: target.path)[.posixPermissions] as? Int
        XCTAssertEqual(permissions, 0o600)
        let bad = Data("broken".utf8)
        try bad.write(to: target)
        let locked = IslandLibrary(url: target)
        locked.save(two)
        XCTAssertFalse(locked.error.isEmpty)
        XCTAssertEqual(try Data(contentsOf: target), bad)
    }
    func testMeetingDestinations() {
        XCTAssertEqual(
            MeetingLink.find(["Link https://meet.google.com/abc-test-xyz"])?.host, "meet.google.com")
        XCTAssertNotNil(MeetingLink.find([nil, "https://us02web.zoom.us/j/123"]))
        for bad in [
            "https://zoom.us.example.org/meeting", "http://zoom.us/j/123", "https://notzoom.us/j/2",
            "https://example.org/", "javascript:alert(1)",
        ] {
            XCTAssertNil(MeetingLink.find([bad]))
        }
    }
    func testChartValidation() throws {
        XCTAssertEqual(IslandQuote.validated("  thyAo.is "), "THYAO.IS")
        XCTAssertEqual(IslandQuote.validated("^IXIC"), "^IXIC")
        XCTAssertEqual(IslandQuote.validated("BTC-USD"), "BTC-USD")
        for value in ["../", "foo?range=1d", "x/y", "A B", "ZZ#", ""] {
            XCTAssertNil(IslandQuote.validated(value))
        }
        let data = Data(
            #"{"chart":{"result":[{"meta":{"currency":"USD","symbol":"TEST","regularMarketPrice":110,"chartPreviousClose":100,"regularMarketTime":1000},"indicators":{"quote":[{"close":[101,null,103,110]}]}}]}}"#
                .utf8)
        let quote = try IslandQuote.decode(data)
        XCTAssertEqual(quote.change, 10, accuracy: 0.001)
        XCTAssertEqual(quote.points, [101, 103, 110])
        XCTAssertThrowsError(try IslandQuote.decode(Data("{}".utf8)))
    }
    func testTeamOrderAndState() throws {
        let sample = Data(
            #"{"events":[{"id":"1","status":{"type":{"state":"in","shortDetail":"40"}},"competitions":[{"competitors":[{"homeAway":"away","team":{"abbreviation":"B"},"score":"1"},{"homeAway":"home","team":{"abbreviation":"A"},"score":"3"}]}]}]}"#
                .utf8)
        let result = try IslandGame.decode(sample)
        XCTAssertEqual(result.first?.compact, "A 3 : 1 B")
        XCTAssertEqual(result.first?.live, true)
        XCTAssertThrowsError(try IslandGame.decode(Data("[]".utf8)))
    }
    func testProviderResponseFixtures() throws {
        guard let path = ProcessInfo.processInfo.environment["DOCKDOCK_TEST_FEED_DIR"] else {
            throw XCTSkip("Optional snapshots from public feeds")
        }
        let dir = URL(fileURLWithPath: path)
        let games = try IslandGame.decode(Data(contentsOf: dir.appendingPathComponent("games.json")))
        let price = try IslandQuote.decode(Data(contentsOf: dir.appendingPathComponent("msft.json")))
        XCTAssertFalse(games.isEmpty)
        XCTAssertEqual(price.symbol, "MSFT")
        XCTAssertFalse(price.points.isEmpty)
    }
}
