import SwiftUI

enum UtilityError: LocalizedError {
    case invalid, unavailable
    case response(Int)
    case message(String)
    var errorDescription: String? {
        switch self {
        case .invalid: tr("Girdiyi kontrol et.", "Check your input.", "Comprueba los datos.")
        case .unavailable:
            tr(
                "Veri alınamadı. Bağlantıyı ve izinleri kontrol et.",
                "No data. Check connection and permissions.", "Comprueba la conexión y los permisos.")
        case .response(let code): "HTTP \(code)"
        case .message(let s): s
        }
    }
}

enum LocalUtility {
    static let commands = ["/usr/bin/uptime", "/bin/df", "/usr/bin/sw_vers", "/usr/bin/uname"]
    static let arguments = [[], ["-h", "/"], [], ["-m"]]
    static func output(_ path: String, _ args: [String]) async throws -> Data {
        try await Task.detached(priority: .utility) {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = args
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            process.standardInput = FileHandle.nullDevice
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw UtilityError.unavailable }
            return data
        }.value
    }
    static func bluetooth(_ data: Data) throws -> [String] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let rows = root["SPBluetoothDataType"] as? [[String: Any]]
        else { throw UtilityError.unavailable }
        var results = [String]()
        for row in rows {
            for item in row["device_connected"] as? [[String: Any]] ?? [] {
                for (name, details) in item {
                    let fields = details as? [String: Any] ?? [:]
                    let charge = fields.keys.sorted().filter { $0.contains("battery") }.compactMap {
                        key -> String? in
                        guard let value = fields[key] as? String else { return nil }
                        let prefix =
                            key.lowercased().contains("left")
                            ? "L "
                            : key.lowercased().contains("right")
                                ? "R " : key.lowercased().contains("case") ? "▢ " : ""
                        return prefix + value
                    }
                    results.append(([name] + charge).joined(separator: " · "))
                }
            }
        }
        return results
    }
    static func repository(_ input: String) -> String? {
        let parts = input.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
            parts.allSatisfy({ part in
                (1...100).contains(part.count) && part != "." && part != ".."
                    && part.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }
            })
        else { return nil }
        return input
    }
    static func website(_ input: String) -> URL? {
        let text = input.contains("://") ? input : "https://" + input
        guard text.utf8.count <= 2048, !text.contains(where: { $0.isWhitespace || $0.isNewline }),
            let url = URL(string: text), url.scheme == "https", let host = url.host, !host.isEmpty,
            url.user == nil, url.password == nil
        else { return nil }
        return url
    }
    static func failureReason(_ repo: String) async throws -> String {
        guard let repo = repository(repo) else { throw UtilityError.invalid }
        func fetch(_ path: String) async throws -> Any {
            let url = URL(string: "https://api.github.com/repos/" + repo + "/" + path)!
            let (data, r) = try await URLSession.shared.data(from: url)
            guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw UtilityError.unavailable }
            return try JSONSerialization.jsonObject(with: data)
        }
        guard let root = try await fetch("actions/runs?per_page=1") as? [String: Any],
            let latest = (root["workflow_runs"] as? [[String: Any]])?.first, let id = latest["id"] as? Int
        else { throw UtilityError.unavailable }
        let status = latest["conclusion"] as? String ?? latest["status"] as? String ?? "—"
        let head = repo + " · " + status
        guard status == "failure", let info = try await fetch("actions/runs/\(id)/jobs") as? [String: Any],
            let job = (info["jobs"] as? [[String: Any]])?.first(where: {
                ["failure", "cancelled", "timed_out"].contains($0["conclusion"] as? String ?? "")
            }), let jobID = job["id"] as? Int
        else { return head }
        let notes = try await fetch("check-runs/\(jobID)/annotations") as? [[String: Any]] ?? []
        return ([head] + notes.prefix(4).compactMap { $0["message"] as? String }).joined(separator: "\n")
    }
    static func github(_ repo: String) async throws -> [String] {
        guard let repo = repository(repo) else { throw UtilityError.invalid }
        func json(_ path: String) async throws -> Any {
            let url = URL(string: "https://api.github.com/repos/" + repo + "/" + path)!
            let (data, r) = try await URLSession.shared.data(from: url)
            guard let http = r as? HTTPURLResponse else { throw UtilityError.unavailable }
            guard http.statusCode == 200 else { throw UtilityError.response(http.statusCode) }
            return try JSONSerialization.jsonObject(with: data)
        }
        let response = try await json("actions/runs?per_page=1") as? [String: Any]
        let latest = (response?["workflow_runs"] as? [[String: Any]])?.first
        let status = latest?["conclusion"] as? String ?? latest?["status"] as? String ?? "—"
        var rows = ["Actions · " + status]
        if let prs = try await json("pulls?per_page=4") as? [[String: Any]] {
            rows.append(contentsOf: prs.compactMap { ($0["title"] as? String).map { "PR · " + $0 } })
        }
        if let commits = try await json("commits?per_page=4") as? [[String: Any]] {
            for item in commits {
                if let inner = item["commit"] as? [String: Any], let title = inner["message"] as? String {
                    rows.append("⑂ " + String(title.prefix(120)))
                }
            }
        }
        return rows
    }
    static func connectionSummary(_ values: [String]) -> String? {
        let times = values.compactMap { $0.split(separator: " ").dropLast().last.flatMap { Int($0) } }
        guard times.count == values.count, !times.isEmpty, times.allSatisfy({ (0...999999).contains($0) })
        else { return nil }
        let sorted = times.sorted()
        return tr("Ortanca", "Median", "Mediana") + " · " + String(sorted[sorted.count / 2]) + " ms"
    }
    static func probe(_ url: URL) async throws -> String {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.httpMethod = "HEAD"
        let start = ContinuousClock.now
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        let client = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
        defer { client.invalidateAndCancel() }
        let (_, response) = try await client.data(for: req)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw UtilityError.unavailable }
        let time = start.duration(to: .now).components
        let ms = time.seconds * 1000 + time.attoseconds / 1_000_000_000_000_000
        return "\(status) · \(ms) ms"
    }
}

struct QueryCard: View {
    let tool: DockTool
    let state: ToolState
    @State private var input = ""
    @State private var rows = [String]()
    @State private var task: Task<Void, Never>?
    @State private var failure = ""
    @State private var command = 0
    @State private var shortcut: String?
    private var inputKey: String { "docktool." + tool.rawValue }
    private var usesField: Bool { [.github, .internet, .server].contains(tool) }
    private var label: String {
        switch tool {
        case .shortcuts: tr("Kestirmeleri listele", "List shortcuts", "Ver atajos")
        case .terminal: tr("Çalıştır", "Run", "Ejecutar")
        case .mail: tr("Mail’e bağlan", "Check Mail", "Consultar Mail")
        case .bluetooth: tr("Bağlı cihazları göster", "Show connected devices", "Ver dispositivos")
        default: tr("Kontrol et", "Check", "Comprobar")
        }
    }
    private func run() {
        guard task == nil else { return }
        failure = ""
        rows = []
        shortcut = nil
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        task = Task { @MainActor in
            defer { task = nil }
            do {
                var values = [String]()
                var summary: String?
                switch tool {
                case .github:
                    values = try await LocalUtility.github(value)
                case .internet, .server:
                    guard let url = LocalUtility.website(value) else { throw UtilityError.invalid }
                    var measurements = [String]()
                    for _ in 0..<(tool == .internet ? 3 : 1) {
                        try Task.checkCancellation()
                        measurements.append(try await LocalUtility.probe(url))
                    }
                    values = measurements
                    if tool == .internet { summary = LocalUtility.connectionSummary(measurements) }
                case .terminal:
                    let data = try await LocalUtility.output(
                        LocalUtility.commands[command], LocalUtility.arguments[command])
                    values = [String(decoding: data, as: UTF8.self)]
                case .bluetooth:
                    values = try LocalUtility.bluetooth(
                        await LocalUtility.output(
                            "/usr/sbin/system_profiler",
                            ["SPBluetoothDataType", "-json", "-detailLevel", "basic"]))
                    summary = "\(values.count) " + tr("bağlı", "connected", "conectados")
                case .shortcuts:
                    let data = try await LocalUtility.output("/usr/bin/shortcuts", ["list"])
                    values = String(decoding: data, as: UTF8.self).components(separatedBy: .newlines).filter {
                        !$0.isEmpty && !$0.hasPrefix("-")
                    }
                    summary = "\(values.count) " + tool.title
                case .mail:
                    let script = """
                        with timeout of 10 seconds
                        tell application "Mail"
                        set n to unread count of inbox
                        set output to (n as text)
                        if n > 0 then
                        repeat with msg in (messages of inbox whose read status is false)
                        set output to output & linefeed & (sender of msg) & " · " & (subject of msg)
                        if (count paragraphs of output) >= 6 then exit repeat
                        end repeat
                        end if
                        return output
                        end tell
                        end timeout
                        """
                    let data = try await LocalUtility.output("/usr/bin/osascript", ["-e", script])
                    values = String(decoding: data, as: UTF8.self).components(separatedBy: .newlines).filter {
                        !$0.isEmpty
                    }
                    if !values.isEmpty { values[0] += " " + tr("okunmamış", "unread", "sin leer") }
                default: break
                }
                try Task.checkCancellation()
                if usesField {
                    // Keep tokens and signed query strings out of persistent preferences.
                    let remembered = tool == .github ? value : LocalUtility.website(value)?.host
                    UserDefaults.standard.set(remembered, forKey: inputKey)
                }
                state.summaries[tool] = summary ?? values.first.map { String($0.prefix(60)) }
                rows = values.isEmpty ? [tr("Sonuç yok", "No results", "Sin resultados")] : values
            } catch {
                if !Task.isCancelled {
                    failure = error.localizedDescription
                    state.summaries[tool] = "⚠︎"
                }
            }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if usesField {
                TextField(tool == .github ? "owner/repo" : "https://example.org", text: $input)
                    .textFieldStyle(.roundedBorder).onSubmit(run).disabled(task != nil).onChange(of: input) {
                        rows = []
                        failure = ""
                    }
                if tool == .internet {
                    Text(
                        tr(
                            "3 HTTPS isteğinin gidiş dönüş süresi", "Round trip for 3 HTTPS requests",
                            "Duración de 3 solicitudes HTTPS")
                    ).font(.caption)
                }
            }
            if tool == .terminal {
                Picker("", selection: $command) {
                    ForEach(0..<4, id: \.self) { i in
                        Text(
                            ([String(LocalUtility.commands[i].split(separator: "/").last!)]
                                + LocalUtility.arguments[i]).joined(separator: " ")
                        ).tag(i)
                    }
                }.labelsHidden().disabled(task != nil).onChange(of: command) {
                    rows = []
                    failure = ""
                }
            }
            HStack {
                Button(label, action: run).disabled(task != nil)
                if task != nil {
                    ProgressView().controlSize(.small)
                    if usesField { Button(tr("İptal", "Cancel", "Cancelar")) { task?.cancel() } }
                }
                Spacer()
                if tool == .mail {
                    Button(tr("Aç", "Open", "Abrir")) {
                        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mail.app"))
                    }
                }
                if tool == .github, let repo = LocalUtility.repository(input),
                    let url = URL(string: "https://github.com/" + repo + "/actions")
                {
                    Link("Actions ↗", destination: url)
                }
            }
            if !failure.isEmpty {
                Text(failure).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            if let name = shortcut {
                VStack(alignment: .leading, spacing: 6) {
                    Text(name).font(.headline).lineLimit(2)
                    HStack {
                        Button(tr("İptal", "Cancel", "Cancelar")) { shortcut = nil }
                        Button(tr("Kestirmeyi çalıştır", "Run shortcut", "Ejecutar atajo")) {
                            shortcut = nil
                            failure = ""
                            task = Task {
                                defer { task = nil }
                                do {
                                    _ = try await LocalUtility.output("/usr/bin/shortcuts", ["run", name])
                                    state.summaries[tool] = "✓ " + name
                                } catch { failure = error.localizedDescription }
                            }
                        }.buttonStyle(.borderedProminent)
                    }
                }.padding(10).background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }
            if !rows.isEmpty {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            if tool == .shortcuts && row != tr("Sonuç yok", "No results", "Sin resultados") {
                                Button {
                                    shortcut = row
                                } label: {
                                    Label(row, systemImage: "play.circle")
                                }.buttonStyle(.plain).disabled(task != nil)
                            } else {
                                Text(row).font(
                                    tool == .terminal ? .system(.caption, design: .monospaced) : .callout
                                ).textSelection(.enabled).lineLimit(4)
                            }
                            Divider()
                        }
                    }
                }.frame(height: min(215, CGFloat(rows.count) * 49 + 20))
            }
        }.onAppear {
            input =
                UserDefaults.standard.string(forKey: inputKey)
                ?? (tool == .github ? "erenergul/dockdock" : tool == .internet ? "https://www.apple.com" : "")
        }.onDisappear { task?.cancel() }
    }
}
