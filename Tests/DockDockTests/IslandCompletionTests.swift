import XCTest

@testable import DockDock

final class IslandCompletionTests: XCTestCase {
    func testOnlyTheMatchingSessionFinishesAndResultExpires() {
        var live = AssistantReport(tasks: ["First", "Second"], activeIDs: ["a", "b"])
        let result = AssistantReport(tasks: ["First"], activeIDs: ["a"], ended: ["b": .finished, "c": .failed])
        let now = Date()
        XCTAssertTrue(live.updateTasks(from: result, now: now))
        XCTAssertEqual(live.lastFinish, AgentFinish(title: "Second", outcome: .finished))
        XCTAssertEqual(live.tasks, ["First"])
        XCTAssertFalse(live.updateTasks(from: result, now: now.addingTimeInterval(10)))
        XCTAssertEqual(live.lastEnd, now)
        XCTAssertFalse(live.updateTasks(from: result, now: now.addingTimeInterval(91)))
        XCTAssertNil(live.lastEnd)
        XCTAssertNil(live.lastFinish)
    }

    func testMissingDataAndDisappearingSessionsAreNotSuccess() {
        let live = AssistantReport(tasks: ["Title"], activeIDs: ["one"])
        XCTAssertFalse(AssistantReport(ended: ["one": .finished]).hasEnded(since: live))
        XCTAssertFalse(AssistantReport(tasks: []).hasEnded(since: live))
        XCTAssertFalse(AssistantReport(tasks: [], ended: ["other": .finished]).hasEnded(since: live))
    }

    func testPrivacyAndLifetimeApplyToEveryOutcome() {
        let now = Date()
        for outcome in [AgentOutcome.finished, .cancelled, .failed, .ended] {
            let finish = AgentFinish(title: "Private task", outcome: outcome)
            let event = IslandCompletion(agent: .codex, finish: finish, shown: now)
            XCTAssertTrue(event.visible(at: now.addingTimeInterval(5)))
            XCTAssertFalse(event.visible(at: now.addingTimeInterval(6)))
            XCTAssertEqual(event.line(hidden: false).title, finish.title)
            XCTAssertNil(event.line(hidden: true).title)
            XCTAssertEqual(event.line(hidden: true).outcome, outcome)
            XCTAssertEqual(finish.summary(hidden: true), outcome.label)
        }
    }

    func testClaudeFailureSurvivesSessionEnd() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let now = Date()
        func send(_ event: String) throws {
            let data = try JSONSerialization.data(withJSONObject: [
                "hook_event_name": event, "session_id": "one", "session_title": "Test"
            ])
            _ = try ClaudeBridge.handle(data, quota: false, at: dir, now: now)
        }
        try send("UserPromptSubmit")
        var live = ClaudeBridge.report(at: dir, now: now)
        try send("StopFailure")
        try send("SessionEnd")
        XCTAssertTrue(live.updateTasks(from: ClaudeBridge.report(at: dir, now: now), now: now))
        XCTAssertEqual(live.lastFinish, AgentFinish(title: "Test", outcome: .failed))
    }
}
