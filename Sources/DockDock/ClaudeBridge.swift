import SwiftUI
import UserNotifications

/// A user-selected Claude Code --settings file. Never edits the user's CLI profile.
enum ClaudeBridge {
    struct Session: Codable {
        let name: String
        let active: Bool
        let updated: Date
        var outcome: AgentOutcome?
    }
    struct Quota: Codable {
        struct Bucket: Codable {
            let used_percentage: Double
            let resets_at: Double
        }
        let five_hour: Bucket?
        let seven_day: Bucket?
    }
    static var root: URL { URL.applicationSupportDirectory.appending(path: "DockDock/ClaudeCode") }
    static func readInput(_ file: FileHandle) throws -> Data {
        var data = Data()
        let maximum = 2_097_152
        while let part = try file.read(upToCount: min(65536, maximum + 1 - data.count)), !part.isEmpty {
            data.append(part)
            guard data.count <= maximum else { throw CocoaError(.fileReadTooLarge) }
        }
        return data
    }
    static func profile(binary: String, includeQuota: Bool) throws -> Data {
        let command = "'" + binary.replacingOccurrences(of: "'", with: "'\\''") + "'"
        var hooks: [String: Any] = [:]
        for event in ["UserPromptSubmit", "Stop", "StopFailure", "SessionEnd"] {
            hooks[event] = [
                ["hooks": [["type": "command", "command": command + " --claude-event", "timeout": 3]]]
            ]
        }
        var object: [String: Any] = ["hooks": hooks]
        if includeQuota {
            object["statusLine"] = ["type": "command", "command": command + " --claude-quota"]
        }
        return try JSONSerialization.data(
            withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }
    static func handle(_ data: Data, quota: Bool, at folder: URL, now: Date) throws -> String? {
        guard data.count <= 2_097_152,
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        if quota {
            guard let raw = object["rate_limits"] as? [String: Any] else { return nil }
            let limits = try JSONDecoder().decode(
                Quota.self, from: JSONSerialization.data(withJSONObject: raw))
            try JSONEncoder().encode(limits).write(
                to: folder.appendingPathComponent("limits.json"), options: .atomic)
            let remaining = buckets(limits, now: now).map { $0.period + " " + $0.percent }.joined(
                separator: " · ")
            return remaining.isEmpty ? nil : "Claude Code · " + remaining
        }
        guard let id = object["session_id"] as? String, !id.isEmpty, id.utf8.count <= 100,
            id.utf8.allSatisfy({
                (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45
                    || $0 == 95
            }),
            let event = object["hook_event_name"] as? String,
            ["UserPromptSubmit", "Stop", "StopFailure", "SessionEnd"].contains(event)
        else { return nil }
        let url = folder.appendingPathComponent("session-" + id + ".json")
        let project = (object["cwd"] as? String).map { ($0 as NSString).lastPathComponent } ?? "Claude Code"
        let previous = (try? Data(contentsOf: url)).flatMap {
            try? JSONDecoder().decode(Session.self, from: $0)
        }
        let title = AssistantActivity.title(object["session_title"] as? String ?? "", fallback: project)
        let active = event == "UserPromptSubmit"
        let outcome: AgentOutcome? =
            switch event {
            case "StopFailure": .failed
            case "Stop": .finished
            case "SessionEnd": previous?.outcome ?? .ended
            default: nil
            }
        let row = Session(
            name: active ? title : previous?.name ?? title, active: active,
            updated: now, outcome: outcome)
        try JSONEncoder().encode(row).write(to: url, options: .atomic)
        return nil
    }
    static func buckets(_ quota: Quota, now: Date) -> [UsageLimit] {
        [(300, quota.five_hour), (10080, quota.seven_day)].compactMap { minutes, value in
            guard let value else { return nil }
            return UsageLimit(
                group: "Claude Code", minutes: minutes, fraction: 1 - value.used_percentage / 100,
                reset: Date(timeIntervalSince1970: value.resets_at), now: now)
        }
    }
    static func report(at folder: URL, now: Date) -> AssistantReport {
        var report = AssistantReport()
        guard
            let files = try? FileManager.default.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.contentModificationDateKey, .isSymbolicLinkKey, .fileSizeKey])
        else { return report }
        var sessions: [(String, Session)] = []
        for file in files {
            guard
                let meta = try? file.resourceValues(forKeys: [
                    .contentModificationDateKey, .isSymbolicLinkKey, .fileSizeKey,
                ]),
                meta.isSymbolicLink != true, (meta.fileSize ?? 0) < 16384
            else { continue }
            if file.lastPathComponent == "limits.json", let data = try? Data(contentsOf: file),
                let value = try? JSONDecoder().decode(Quota.self, from: data)
            {
                report.limits = buckets(value, now: now)
                report.sampled = meta.contentModificationDate
            } else if file.lastPathComponent.hasPrefix("session-"), file.pathExtension == "json",
                let modified = meta.contentModificationDate, now.timeIntervalSince(modified) < 43200,
                let data = try? Data(contentsOf: file),
                let row = try? JSONDecoder().decode(Session.self, from: data),
                now.timeIntervalSince(row.updated) < 43200
            {
                if row.active {
                    sessions.append((file.lastPathComponent, row))
                } else {
                    report.ended[file.lastPathComponent] = row.outcome ?? .ended
                }
            }
        }
        sessions.sort { $0.1.updated > $1.1.updated }
        report.tasks = sessions.map { $0.1.name }
        report.activeIDs = sessions.map { $0.0 }
        return report
    }
}

enum AgentAlerts {
    static func request() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]))
            == true
    }
    static func send(_ widget: Widget) {
        let content = UNMutableNotificationContent()
        content.title = widget.title
        content.body = tr("Bir görev sona erdi.", "A task ended.", "Ha finalizado una tarea.")
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}

struct AgentSettings: View {
    @ObservedObject var store: Store
    @State private var quota = false
    @State private var message = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(
                tr(
                    "Yapay zekâ görevi bitince bildir", "Notify when an agent task ends",
                    "Avisar al finalizar una tarea de IA"),
                isOn: Binding(
                    get: { store.config.taskAlerts == true },
                    set: { on in
                        if !on {
                            store.config.taskAlerts = false
                            return
                        }
                        Task {
                            let allowed = await AgentAlerts.request()
                            store.config.taskAlerts = allowed
                            if !allowed {
                                message = tr(
                                    "Sistem Ayarları’ndan bildirimlere izin ver.",
                                    "Allow notifications in System Settings.",
                                    "Permite las notificaciones en Ajustes del Sistema.")
                            }
                        }
                    }))
            DisclosureGroup("Claude Code") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        tr(
                            "Widget’ı ekle ve yerel bağlantı dosyasını kaydet. Claude Code’u aşağıdaki komutla başlat. DockDock oturum adını veya proje klasörünün adını kullanır. İstem metni kaydedilmez.",
                            "Add the widget and save the local profile. Start Claude Code with the command below. DockDock stores the session name or project folder, never the prompt.",
                            "Añade el widget y guarda el perfil local. Inicia Claude Code con este comando. DockDock guarda el nombre de la sesión o la carpeta del proyecto y omite el mensaje."
                        )
                    ).fixedSize(horizontal: false, vertical: true)
                    Toggle(
                        tr(
                            "Bu oturumun durum satırında kalan kotayı göster",
                            "Show remaining quota in this session’s status line",
                            "Mostrar la cuota restante en la barra de estado de esta sesión"), isOn: $quota)
                    Button(
                        tr(
                            "Bağlantı dosyasını oluştur", "Create connection profile",
                            "Crear perfil de conexión")
                    ) {
                        do {
                            guard let binary = Bundle.main.executablePath else { return }
                            let data = try ClaudeBridge.profile(binary: binary, includeQuota: quota)
                            try FileManager.default.createDirectory(
                                at: ClaudeBridge.root, withIntermediateDirectories: true,
                                attributes: [.posixPermissions: 0o700])
                            try data.write(
                                to: ClaudeBridge.root.appendingPathComponent("dockdock.json"),
                                options: .atomic)
                            message = tr("Profil hazır.", "Profile ready.", "Perfil listo.")
                        } catch { message = error.localizedDescription }
                    }
                    Text(
                        "claude --settings \"$HOME/Library/Application Support/DockDock/ClaudeCode/dockdock.json\""
                    )
                    .font(.system(.caption, design: .monospaced)).textSelection(.enabled).fixedSize(
                        horizontal: false, vertical: true)
                }.padding(10)
            }
            if !message.isEmpty { Text(message).font(.callout) }
        }
    }
}
