import SQLite3
import XCTest

@testable import DockDock

final class AssistantActivityTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func withHome(_ body: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: url) }
        try body(url)
    }

    private func writeDB(_ url: URL, _ sql: String) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var pointer: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &pointer), SQLITE_OK)
        defer { sqlite3_close(pointer) }
        XCTAssertEqual(sqlite3_exec(pointer, sql, nil, nil, nil), SQLITE_OK)
    }

    func testLatestTurnOnlyAndNoStaleOrHelperTasks() throws {
        try withHome { home in
            try writeDB(
                home.appending(path: ".codex/state_5.sqlite"),
                """
                CREATE TABLE threads (id, name, rollout_path, updated_at, archived, source, updated_at_ms);
                INSERT INTO threads VALUES ('one','New task','',1799999980,0,'vscode',5),
                    ('two','Done','',1799999970,0,'vscode',4),('old','Old','',1799990000,0,'vscode',3),
                    ('helper','Hidden','',1799999960,0,'subagent',2),('other','Archived','',1799999920,1,'cli',1);
                """)
            try writeDB(
                home.appending(path: ".codex/thread_history_1.sqlite"),
                """
                CREATE TABLE thread_turns (thread_id,status,rollout_ordinal);
                INSERT INTO thread_turns VALUES ('one','inProgress',1),('two','inProgress',1),
                  ('two','completed',2),('old','inProgress',1),('helper','inProgress',1),('other','inProgress',1);
                """)
            var live = AssistantActivity.codex(home: home, now: now)
            XCTAssertEqual(live.tasks, ["New task"])
            XCTAssertEqual(live.ended["two"], .finished)
            let history = home.appending(path: ".codex/thread_history_1.sqlite")
            try writeDB(history, "INSERT INTO thread_turns VALUES ('one','failed',2),('two','interrupted',3)")
            let next = AssistantActivity.codex(home: home, now: now)
            XCTAssertEqual(next.ended["two"], .cancelled)
            XCTAssertTrue(live.updateTasks(from: next, now: now))
            XCTAssertEqual(live.lastFinish, AgentFinish(title: "New task", outcome: .failed))
        }
    }

    func testGravityFiltersIdleKilledAndChildTasks() throws {
        try withHome { home in
            let url = home.appending(path: ".gemini/antigravity/conversation_summaries.db")
            XCTAssertNil(AssistantActivity.gravityTasks(home: home))
            try writeDB(
                url,
                """
                CREATE TABLE conversation_summaries (title, status, killed, nesting_depth, not_fully_idle, last_modified_time);
                INSERT INTO conversation_summaries VALUES ('Running','CASCADE_RUN_STATUS_RUNNING',0,0,1,6),
                  ('Stopped','CASCADE_RUN_STATUS_RUNNING',1,0,1,5),('Done','CASCADE_RUN_STATUS_IDLE',0,0,0,4),
                  ('Nested','CASCADE_RUN_STATUS_RUNNING',0,1,1,3),('Parent','CASCADE_RUN_STATUS_IDLE',0,0,1,2);
                """)
            let report = AssistantActivity.gravityReport(home: home)
            XCTAssertEqual(report.tasks, ["Running", "Parent"])
            XCTAssertEqual(report.ended["2"], .cancelled)
            XCTAssertEqual(report.ended["3"], .finished)
        }
    }

    func testCodexEventConvertsUsedToRemainingAndExpires() throws {
        let line = Data(
            #"{"type":"event_msg","timestamp":"2027-01-01T00:55:00.000Z","payload":{"type":"token_count","rate_limits":{"limit_id":"codex","primary":{"used_percent":24,"window_minutes":300,"resets_at":1800000300},"secondary":{"used_percent":4,"window_minutes":10080,"resets_at":1800300000}}}}"#
                .utf8)
        let sample = try XCTUnwrap(AssistantActivity.codexLimits(line, now: now))
        XCTAssertEqual(sample.1.map(\.remaining), [76, 96])
        XCTAssertEqual(
            AssistantActivity.codexLimits(line, now: now.addingTimeInterval(301))?.1.map(\.remaining),
            [96])
        try withHome { home in
            let sessions = home.appending(path: "sessions")
            try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
            let path = sessions.appending(path: "rollout-a.jsonl")
            try (line + Data("\n{\"broken\":".utf8)).write(to: path)
            XCTAssertEqual(
                AssistantActivity.latestLimits(path: path.path, base: home, now: now)?.1, sample.1)
            let outside = home.appending(path: "rollout-outside.jsonl")
            try line.write(to: outside)
            XCTAssertNil(AssistantActivity.latestLimits(path: outside.path, base: home, now: now))
        }
    }

    func testGravityFractionIsAlreadyRemainingAndUnknownIsNotZero() throws {
        let json = Data(
            #"{"command":{"name":"usage","data":{"groups":[{"name":"Claude and GPT models","buckets":[{"window":"5h","remaining_fraction":1}]},{"name":"Gemini Models","buckets":[{"window":"weekly","remaining_fraction":0.65},{"window":"5h","remaining_fraction":0.8815},{"window":"5h","remaining_fraction":1.5},{"window":"weekly","remaining_fraction":null}]}]}}}"#
                .utf8)
        let limits = AssistantActivity.gravityLimits(json, now: now)
        XCTAssertEqual(limits.map(\.remaining), [100, 88, 65])
        XCTAssertEqual(AssistantReport(limits: limits).primary?.remaining, 88)
        XCTAssertTrue(AssistantActivity.gravityLimits(Data("{}".utf8), now: now).isEmpty)
        XCTAssertNil(AssistantReport().primary)
    }

    func testIslandQuotaShowsOnlyCurrentFiveHourRemaining() throws {
        let reset = now.addingTimeInterval(300)
        let weekly = try XCTUnwrap(UsageLimit(group: "Codex", minutes: 10080,
            fraction: 0.9, reset: nil, now: now))
        let short = try XCTUnwrap(UsageLimit(group: "Codex", minutes: 300,
            fraction: 0.76, reset: reset, now: now))
        var report = AssistantReport(limits: [weekly], sampled: now)
        XCTAssertNil(report.islandQuota(at: now))
        report.limits.append(short)
        XCTAssertEqual(report.islandQuota(at: now)?.remaining, 76)
        XCTAssertNil(report.islandQuota(at: reset))
        report.sampled = now.addingTimeInterval(-901)
        XCTAssertNil(report.islandQuota(at: now))
    }
}
