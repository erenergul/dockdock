import Combine
import Foundation
import SQLite3
import Security

struct UsageLimit: Equatable {
    let group: String
    let minutes: Int
    let remaining: Int
    let reset: Date?

    init?(group: String, minutes: Int, fraction: Double, reset: Date?, now: Date) {
        guard minutes > 0, (0...1).contains(fraction), reset.map({ $0 > now }) ?? true else {
            return nil
        }
        self.group = group
        self.minutes = minutes
        self.remaining = Int((fraction * 100).rounded())
        self.reset = reset
    }

    var period: String {
        if minutes == 10080 { return tr("Hafta", "Week", "Semana") }
        if minutes.isMultiple(of: 60) { return "\(minutes / 60)" + tr(" sa", "h", "h") }
        return "\(minutes)" + tr(" dk", "m", "min")
    }
    var percent: String { tr("%\(remaining)", "\(remaining)%", "\(remaining) %") }
}

enum AgentOutcome: String, Codable {
    case finished, failed, cancelled, ended

    var label: String {
        switch self {
        case .finished: tr("Bitti", "Done", "Listo")
        case .failed: tr("Hata", "Failed", "Error")
        case .cancelled: tr("İptal edildi", "Cancelled", "Cancelada")
        case .ended: tr("Sona erdi", "Ended", "Finalizada")
        }
    }
    var symbol: String {
        switch self {
        case .finished: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        case .cancelled: "xmark.circle.fill"
        case .ended: "stop.circle.fill"
        }
    }
}

struct AgentFinish: Equatable {
    let title: String
    let outcome: AgentOutcome

    func summary(hidden: Bool) -> String {
        hidden ? outcome.label : "\(outcome.label) · \(title)"
    }
}

struct AssistantReport: Equatable {
    var tasks: [String]?
    var limits: [UsageLimit] = []
    var sampled: Date?
    var issue: String?
    // Same order as tasks, so identical titles from separate sessions stay distinct.
    var activeIDs: [String] = []
    var ended: [String: AgentOutcome] = [:]
    var lastFinish: AgentFinish?
    var lastEnd: Date?
    func stale(at now: Date) -> Bool {
        guard let sampled else { return false }
        return now.timeIntervalSince(sampled) > 900
    }
    func hasEnded(since previous: AssistantReport) -> Bool {
        finish(since: previous) != nil
    }
    private func finish(since previous: AssistantReport) -> AgentFinish? {
        guard tasks != nil, let titles = previous.tasks else { return nil }
        for (id, title) in zip(previous.activeIDs, titles) {
            if let outcome = ended[id] { return AgentFinish(title: title, outcome: outcome) }
        }
        return nil
    }

    mutating func updateTasks(from snapshot: AssistantReport, now: Date) -> Bool {
        let finish = snapshot.finish(since: self)
        if let finish {
            lastEnd = now
            lastFinish = finish
        } else if let lastEnd, now.timeIntervalSince(lastEnd) > 90 {
            self.lastEnd = nil
            lastFinish = nil
        }
        tasks = snapshot.tasks
        activeIDs = snapshot.activeIDs
        return finish != nil
    }
    var primary: UsageLimit? {
        let short = limits.filter { $0.minutes == 300 }
        return short.first { $0.group == "Gemini" } ?? short.first
    }
}

private final class MetadataDB {
    let db: OpaquePointer
    init?(_ file: URL, snapshot: Bool = false) {
        let path = snapshot ? file.absoluteString + "?immutable=1" : file.path
        let flags = snapshot ? SQLITE_OPEN_READONLY | SQLITE_OPEN_URI : SQLITE_OPEN_READONLY
        var pointer: OpaquePointer?
        guard sqlite3_open_v2(path, &pointer, flags, nil) == SQLITE_OK,
            let pointer
        else {
            sqlite3_close(pointer)
            return nil
        }
        db = pointer
        sqlite3_busy_timeout(db, 100)
    }
    deinit { sqlite3_close(db) }

    func rows(_ sql: String, parameter: String? = nil) -> [[String]]? {
        var query: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &query, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(query) }
        if let parameter {
            sqlite3_bind_text(
                query, 1, parameter, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }
        var result: [[String]] = []
        while true {
            switch sqlite3_step(query) {
            case SQLITE_ROW:
                result.append(
                    (0..<sqlite3_column_count(query)).map { index in
                        sqlite3_column_text(query, index).map { String(cString: $0) } ?? ""
                    })
            case SQLITE_DONE: return result
            default: return nil
            }
        }
    }
}

enum AssistantActivity {
    static func date(_ text: String) -> Date? {
        let format = ISO8601DateFormatter()
        if let parsed = format.date(from: text) { return parsed }
        format.formatOptions.insert(.withFractionalSeconds)
        return format.date(from: text)
    }

    static func title(_ text: String, fallback: String) -> String {
        let label = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return label.isEmpty ? fallback : String(label.prefix(120))
    }

    static func gravityTasks(home: URL) -> [String]? { gravityReport(home: home).tasks }
    static func gravityReport(home: URL) -> AssistantReport {
        let file = home.appending(path: ".gemini/antigravity/conversation_summaries.db")
        let sql = """
            SELECT rowid,substr(title,1,160),status,not_fully_idle,killed FROM conversation_summaries
            WHERE coalesce(nesting_depth,0)=0
            ORDER BY last_modified_time DESC LIMIT 200
            """
        // Without a WAL, read a single checkpoint without creating side files.
        // Discard it if Antigravity began writing while the query ran.
        func checkpoint() -> Date? {
            guard !FileManager.default.fileExists(atPath: file.path + "-wal"),
                !FileManager.default.fileExists(atPath: file.path + "-journal")
            else { return nil }
            return try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        }
        let before = checkpoint()
        let rows: [[String]]?
        if let before, let snapshot = MetadataDB(file, snapshot: true)?.rows(sql), checkpoint() == before {
            rows = snapshot
        } else {
            rows = MetadataDB(file)?.rows(sql)
        }
        guard let rows else { return AssistantReport() }
        var report = AssistantReport(tasks: [])
        for row in rows {
            let running = ["CASCADE_RUN_STATUS_RUNNING", "CASCADE_RUN_STATUS_IN_PROGRESS", "RUNNING"]
                .contains(row[2])
            let failed = ["CASCADE_RUN_STATUS_CANCELLED", "CASCADE_RUN_STATUS_FAILED"].contains(row[2])
            if row[4] != "1" && !failed && (running || row[3] == "1") {
                report.tasks?.append(
                    title(row[1], fallback: tr("Adsız görev", "Untitled task", "Tarea sin título")))
                report.activeIDs.append(row[0])
            } else if failed || row[4] == "1"
                || ["CASCADE_RUN_STATUS_IDLE", "IDLE", "COMPLETED"].contains(row[2])
            {
                if row[2] == "CASCADE_RUN_STATUS_FAILED" {
                    report.ended[row[0]] = .failed
                } else if failed || row[4] == "1" {
                    report.ended[row[0]] = .cancelled
                } else {
                    report.ended[row[0]] = .finished
                }
            }
        }
        return report
    }

    static func codex(home: URL, now: Date, readLimits: Bool = true) -> AssistantReport {
        let base = home.appending(path: ".codex")
        guard let state = MetadataDB(base.appending(path: "state_5.sqlite")),
            let recent = state.rows(
                """
                SELECT id,substr(name,1,160),rollout_path,updated_at FROM threads
                WHERE archived=0 AND source IN ('vscode','cli','appServer','desktop')
                ORDER BY updated_at_ms DESC LIMIT 64
                """)
        else { return AssistantReport() }
        let history = MetadataDB(base.appending(path: "thread_history_1.sqlite"))
        var result = AssistantReport(tasks: history == nil ? nil : [])
        for (index, row) in recent.enumerated() {
            let age = now.timeIntervalSince1970 - (Double(row[3]) ?? 0)
            if age < 3600, let history {
                let sql = """
                    SELECT status FROM thread_turns WHERE thread_id=?1
                    ORDER BY rollout_ordinal DESC LIMIT 1
                    """
                if let turns = history.rows(sql, parameter: row[0]) {
                    if turns.first?.first == "inProgress" {
                        result.tasks?.append(
                            title(row[1], fallback: tr("Adsız görev", "Untitled task", "Tarea sin título")))
                        result.activeIDs.append(row[0])
                    } else if let status = turns.first?.first,
                        ["completed", "failed", "interrupted", "cancelled"].contains(status)
                    {
                        result.ended[row[0]] =
                            switch status {
                            case "completed": .finished
                            case "failed": .failed
                            default: .cancelled
                            }
                    }
                } else {
                    result.tasks = nil
                }
            }
            if readLimits, index < 4, age < 7 * 86400, result.sampled == nil,
                let sample = latestLimits(path: row[2], base: base, now: now)
            {
                result.sampled = sample.0
                result.limits = sample.1
            }
        }
        return result
    }

    // Inspect bounded tails for quota events only. No conversation content is retained.
    static func latestLimits(path: String, base: URL, now: Date) -> (Date, [UsageLimit])? {
        let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        let folder = base.appending(path: "sessions").resolvingSymlinksInPath().path
        guard file.path.hasPrefix(folder + "/"), file.pathExtension == "jsonl",
            file.lastPathComponent.hasPrefix("rollout-"),
            (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
            let handle = try? FileHandle(forReadingFrom: file)
        else { return nil }
        defer { try? handle.close() }
        guard let length = try? handle.seekToEnd() else { return nil }
        let size: UInt64 = 512 * 1024
        do {
            try handle.seek(toOffset: length > size ? length - size : 0)
            guard let tail = try handle.read(upToCount: Int(size)) else { return nil }
            let key = Data("\"rate_limits\"".utf8)
            for line in tail.split(separator: 10).reversed() where line.count < 65536 {
                guard line.range(of: key) != nil, let sample = codexLimits(Data(line), now: now) else {
                    continue
                }
                return sample
            }
        } catch { return nil }
        return nil
    }

    static func codexLimits(_ data: Data, now: Date) -> (Date, [UsageLimit])? {
        guard let row = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            row["type"] as? String == "event_msg",
            let payload = row["payload"] as? [String: Any], payload["type"] as? String == "token_count",
            let limits = payload["rate_limits"] as? [String: Any],
            (limits["limit_id"] as? String ?? "codex") == "codex",
            let timestamp = date(row["timestamp"] as? String ?? "")
        else { return nil }
        let buckets = ["primary", "secondary"].compactMap { key -> UsageLimit? in
            guard let bucket = limits[key] as? [String: Any],
                let used = bucket["used_percent"] as? Double,
                let minutes = bucket["window_minutes"] as? Int,
                let seconds = bucket["resets_at"] as? Double
            else { return nil }
            return UsageLimit(
                group: "Codex", minutes: minutes, fraction: 1 - used / 100,
                reset: Date(timeIntervalSince1970: seconds), now: now)
        }
        return (timestamp, buckets)
    }

    static func gravityLimits(_ data: Data, now: Date) -> [UsageLimit] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let command = json["command"] as? [String: Any], command["name"] as? String == "usage",
            let info = command["data"] as? [String: Any],
            let groups = info["groups"] as? [[String: Any]]
        else { return [] }
        return groups.flatMap { group -> [UsageLimit] in
            guard let name = group["name"] as? String, let buckets = group["buckets"] as? [[String: Any]]
            else { return [] }
            let label =
                ["Gemini Models": "Gemini", "Claude and GPT models": "Claude / GPT"][name] ?? name
            return buckets.compactMap { bucket in
                guard let window = bucket["window"] as? String,
                    let minutes = ["5h": 300, "weekly": 10080, "daily": 1440][window],
                    let fraction = bucket["remaining_fraction"] as? Double
                else { return nil }
                let reset = (bucket["reset_time"] as? String).flatMap(date)
                return UsageLimit(
                    group: label, minutes: minutes, fraction: fraction, reset: reset, now: now)
            }.sorted { $0.minutes < $1.minutes }
        }
    }

    static func queryGravity(home: URL) -> [UsageLimit] {
        let paths = [
            home.appending(path: "Library/Application Support/DockDock/Tools/agy"),
            home.appending(path: ".local/bin/agy"), URL(fileURLWithPath: "/opt/homebrew/bin/agy"),
            URL(fileURLWithPath: "/usr/local/bin/agy"),
        ]
        guard let binary = paths.first(where: { FileManager.default.isExecutableFile(atPath: $0.path) })
        else { return [] }
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let policy =
            #"anchor apple generic and certificate leaf[subject.OU] = "EQHXZ8M8AV" and identifier "cli""#
        guard SecStaticCodeCreateWithPath(binary as CFURL, [], &code) == errSecSuccess, let code,
            SecRequirementCreateWithString(policy as CFString, [], &requirement) == errSecSuccess,
            let requirement, SecStaticCodeCheckValidity(code, [], requirement) == errSecSuccess
        else { return [] }
        let process = Process()
        process.executableURL = binary
        process.arguments = ["usage", "--json"]
        process.currentDirectoryURL = home
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        do { try process.run() } catch { return [] }
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: timeout)
        defer { timeout.cancel() }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return [] }
        return gravityLimits(output, now: .now)
    }
}

@MainActor
final class AssistantMonitor: ObservableObject {
    @Published private(set) var reports: [Widget: AssistantReport] = [:]
    @Published private(set) var querying = false
    private var enabled = Set<Widget>()
    var alerts = false
    private var reading = false
    private var nextQuota = Date.distantPast
    private var nextCodex = Date.distantPast

    func update(_ widgets: Set<Widget>) {
        let removed = enabled.subtracting(widgets)
        enabled = widgets
        for widget in removed { reports[widget] = nil }
        if removed.contains(.antigravity) { nextQuota = .distantPast }
        if removed.contains(.codex) { nextCodex = .distantPast }
        guard !enabled.isEmpty else { return }
        guard !reading else { return }
        reading = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        let refreshLimits = nextCodex <= Date.now
        if refreshLimits && widgets.contains(.codex) { nextCodex = .now.addingTimeInterval(30) }
        Task {
            let snapshot = await Task.detached(priority: .utility) {
                var values: [Widget: AssistantReport] = [:]
                if widgets.contains(.codex) {
                    values[.codex] = AssistantActivity.codex(
                        home: home, now: .now, readLimits: refreshLimits)
                }
                if widgets.contains(.antigravity) {
                    values[.antigravity] = AssistantActivity.gravityReport(home: home)
                }
                if widgets.contains(.claude) {
                    values[.claude] = ClaudeBridge.report(at: ClaudeBridge.root, now: .now)
                }
                return values
            }.value
            for (widget, value) in snapshot where enabled.contains(widget) {
                var report = reports[widget] ?? AssistantReport()
                if report.updateTasks(from: value, now: .now), alerts { AgentAlerts.send(widget) }
                if widget == .claude || (widget == .codex && refreshLimits) {
                    report.sampled = value.sampled
                    report.limits = value.limits
                    if widget == .codex, let reset = value.limits.compactMap(\.reset).min() {
                        nextCodex = min(nextCodex, reset)
                    }
                }
                report.limits.removeAll { ($0.reset ?? .distantFuture) <= Date.now }
                if report != reports[widget] { reports[widget] = report }
            }
            reading = false
            if nextQuota <= Date.now { refreshGravity() }
        }
    }

    func refresh(_ widget: Widget) {
        if widget == .antigravity {
            nextQuota = .distantPast
            update(enabled)
        } else {
            nextCodex = .distantPast
            update(enabled)
        }
    }

    private func refreshGravity() {
        guard !querying, enabled.contains(.antigravity) else { return }
        querying = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        Task {
            let limits = await Task.detached(priority: .utility) {
                AssistantActivity.queryGravity(home: home)
            }.value
            querying = false
            guard enabled.contains(.antigravity) else { return }
            var report = reports[.antigravity] ?? AssistantReport()
            report.issue =
                limits.isEmpty
                ? tr(
                    "Kota alınamadı. agy oturumunu kontrol et.",
                    "Quota unavailable. Check agy sign-in.", "Cuota no disponible. Revisa la sesión de agy.")
                : nil
            report.limits = limits
            report.sampled = limits.isEmpty ? nil : .now
            reports[.antigravity] = report
            nextQuota = min(
                Date.now.addingTimeInterval(300), limits.compactMap(\.reset).min() ?? .distantFuture)
        }
    }
}

extension Store {
    func updateAssistantReports(widgets: [Widget]? = nil) {
        var available = Set(developers.compactMap(\.assistantWidget))
        available.insert(.claude)
        let visible = available.intersection(widgets ?? config.active.widgets)
        assistantMonitor.alerts = config.taskAlerts == true
        assistantMonitor.update(visible)
    }
}

#if DEBUG
    extension AssistantMonitor {
        func demoTask() {
            let now = Date()
            let limit = UsageLimit(group: "Codex", minutes: 300, fraction: 0.76,
                reset: now.addingTimeInterval(7200), now: now)
            reports = [.codex: AssistantReport(tasks: ["Takvim görünümünü düzenle"],
                limits: [limit].compactMap { $0 }, sampled: now, activeIDs: ["demo"])]
        }
        func demoPartner() {
            reports[.antigravity] = AssistantReport(tasks: ["Widget tasarımı"])
        }
        func demoFinish(_ outcome: AgentOutcome) {
            guard var report = reports[.codex] else { return }
            let snapshot = AssistantReport(tasks: [], ended: ["demo": outcome])
            if report.updateTasks(from: snapshot, now: .now) { reports[.codex] = report }
        }
        func clearDemo() { reports = [:] }
        func demo() {
            let five = Date.now.addingTimeInterval(7200)
            let week = Date.now.addingTimeInterval(172800)
            for widget in Widget.assistants {
                let groups = widget == .codex ? ["Codex"] : ["Gemini", "Claude / GPT"]
                let limits = groups.flatMap { group in
                    [
                        UsageLimit(
                            group: group, minutes: 300, fraction: group == "Gemini" ? 0.42 : 0.76,
                            reset: five, now: .now),
                        UsageLimit(group: group, minutes: 10080, fraction: 0.65, reset: week, now: .now),
                    ].compactMap { $0 }
                }
                reports[widget] = AssistantReport(
                    tasks: widget == .codex
                        ? ["Takvim görünümü", "Kısayol testleri"] : ["Widget tasarımı"], limits: limits,
                    sampled: .now)
            }
        }
    }
#endif
