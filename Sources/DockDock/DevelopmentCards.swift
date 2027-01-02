import SwiftUI

struct LocalPort: Equatable, Identifiable {
    let app: String
    let id: Int
    static func parse(_ raw: String) -> [Self] {
        var name = ""
        var seen = Set<Int>()
        return raw.split(separator: "\n").compactMap { line in
            if line.first == "c" {
                name = String(line.dropFirst())
                return nil
            }
            guard line.first == "n", let sep = line.lastIndex(of: ":"),
                ["*", "127.0.0.1", "[::1]", "[::]", "0.0.0.0"].contains(String(line[..<sep].dropFirst())),
                let port = Int(line[line.index(after: sep)...]), (1...65535).contains(port),
                seen.insert(port).inserted
            else { return nil }
            return Self(app: name, id: port)
        }.sorted { $0.id < $1.id }
    }
}

struct LocalContainer: Identifiable, Equatable {
    let id: String
    let name: String
    let state: String
    var running: Bool { state == "running" }
    static func parse(_ raw: String) -> [Self] {
        raw.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t")
            guard parts.count == 3, (12...64).contains(parts[0].count), parts[0].allSatisfy(\.isHexDigit)
            else { return nil }
            return Self(id: String(parts[0]), name: String(parts[1]), state: String(parts[2]))
        }
    }
    static func run(_ args: [String]) async throws -> String {
        guard
            let bin = [
                "/Applications/Docker.app/Contents/Resources/bin/docker", "/opt/homebrew/bin/docker",
                "/usr/local/bin/docker",
            ].first(where: { FileManager.default.isExecutableFile(atPath: $0) })
        else {
            throw UtilityError.message(
                tr("Docker CLI bulunamadı.", "Docker CLI not found.", "Falta Docker CLI."))
        }
        let home = FileManager.default.homeDirectoryForCurrentUser
        guard
            let socket = [
                home.appendingPathComponent(".docker/run/docker.sock").path, "/var/run/docker.sock",
            ].first(where: { FileManager.default.fileExists(atPath: $0) })
        else {
            throw UtilityError.message(
                tr("Önce yerel Docker’ı başlat.", "Start local Docker first.", "Inicia Docker local."))
        }
        return String(
            decoding: try await LocalUtility.output(bin, ["--host", "unix://" + socket] + args), as: UTF8.self
        )
    }
}

struct RepoSummary: Equatable {
    var branch: String
    var changes: [String]
    var commit: String
    init(status: String, commit: String) {
        let lines = status.split(separator: "\n")
        branch = String(lines.first?.dropFirst(3) ?? "")
        changes = lines.dropFirst().map(String.init)
        self.commit = commit.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func read(_ dir: String) async throws -> Self {
        let prefix = [
            "--no-optional-locks", "-C", dir, "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null",
            "-c", "core.quotePath=false",
        ]
        let status = try await LocalUtility.output(
            "/usr/bin/git", prefix + ["status", "--porcelain=v1", "--branch", "--ignore-submodules=all"])
        let log = try? await LocalUtility.output(
            "/usr/bin/git", prefix + ["log", "-1", "--format=%h · %s", "--no-show-signature"])
        return Self(
            status: String(decoding: status, as: UTF8.self),
            commit: String(decoding: log ?? Data(), as: UTF8.self))
    }
}
struct DevelopmentCard: View {
    let tool: DockTool
    @ObservedObject var store: Store
    @State private var path = ""
    @State private var containers = [LocalContainer]()
    @State private var ports = [LocalPort]()
    @State private var repo: RepoSummary?
    @State private var pods = [String]()
    @State private var waiting = false
    @State private var message = ""
    @State private var selected: LocalContainer?
    @State private var job: Task<Void, Never>?
    private func reload(_ action: LocalContainer? = nil) {
        guard !waiting else { return }
        waiting = true
        message = ""
        selected = nil
        job = Task { @MainActor in
            defer { waiting = false }
            do {
                var summary = ""
                switch tool {
                case .localhost:
                    let data = try await LocalUtility.output(
                        "/usr/sbin/lsof",
                        ["-nP", "-a", "-u", String(getuid()), "-iTCP", "-sTCP:LISTEN", "-Fcn"])
                    ports = LocalPort.parse(String(decoding: data, as: UTF8.self))
                    summary = "\(ports.count) TCP"
                case .docker:
                    if let action {
                        _ = try await LocalContainer.run([action.running ? "stop" : "start", action.id])
                    }
                    containers = LocalContainer.parse(
                        try await LocalContainer.run([
                            "ps", "-a", "--format", "{{.ID}}\t{{.Names}}\t{{.State}}",
                        ]))
                    summary = "\(containers.filter(\.running).count) / \(containers.count)"
                case .git:
                    guard !path.isEmpty else { return }
                    let item = try await RepoSummary.read(path)
                    repo = item
                    summary = String(item.branch.prefix(18))
                case .airpods:
                    pods = try await PodBattery.connected()
                    summary =
                        pods.first?.components(separatedBy: " · ").dropFirst().joined(separator: " ") ?? ""
                default: return
                }
                if summary.isEmpty {
                    message = tr("Bağlı cihaz yok.", "No connected device.", "Sin conexión.")
                }
                store.tools.summaries[tool] = summary.isEmpty ? nil : summary
            } catch {
                message = error.localizedDescription
                store.tools.summaries[tool] = nil
                repo = nil
                ports = []
                containers = []
                pods = []
            }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                if tool == .git {
                    Button(tr("Depo seç…", "Choose repository…", "Elegir repositorio…")) {
                        let dialog = NSOpenPanel()
                        dialog.canChooseDirectories = true
                        dialog.canChooseFiles = false
                        if dialog.runModal() == .OK, let folder = dialog.url {
                            path = folder.path
                            UserDefaults.standard.set(path, forKey: "dev.repository")
                            repo = nil
                            reload()
                        }
                    }
                    if !path.isEmpty {
                        Button(URL(fileURLWithPath: path).lastPathComponent) {
                            NSWorkspace.shared.open(URL(fileURLWithPath: path))
                        }.lineLimit(1)
                    }
                } else {
                    Text(tool == .localhost ? "127.0.0.1" : tool == .docker ? "Docker · local" : "Bluetooth")
                        .font(.caption)
                }
                Spacer()
                if waiting { ProgressView().controlSize(.small) }
                Button {
                    reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }.accessibilityLabel(tr("Yenile", "Refresh", "Actualizar"))
            }.disabled(waiting)
            if !message.isEmpty { Text(message).foregroundStyle(.orange).font(.callout) }
            if tool == .git && path.isEmpty {
                Label(
                    tr(
                        "Bir proje klasörü seç. Dal, son commit ve değişen dosyalar burada görünür.",
                        "Choose a project to see its branch, last commit and changes.",
                        "Elige un proyecto para ver rama, commit y cambios."),
                    systemImage: "folder.badge.gearshape"
                ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if !waiting && message.isEmpty && tool == .docker && containers.isEmpty {
                Text(
                    tr(
                        "Bu Mac’te çalışan veya durmuş konteyner yok.", "No local containers.",
                        "No hay contenedores locales.")
                ).font(.callout).foregroundStyle(.secondary)
            }
            if let repo {
                Label(repo.branch, systemImage: "arrow.triangle.branch").font(.headline)
                Text(repo.commit).lineLimit(2).textSelection(.enabled)
                Text("\(repo.changes.count) " + tr("değişiklik", "changes", "cambios")).font(.caption)
                if !repo.changes.isEmpty {
                    ScrollView {
                        Text(repo.changes.prefix(200).joined(separator: "\n")).font(
                            .system(.caption, design: .monospaced)
                        ).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                    }.frame(height: 115)
                }
            }
            if let item = selected {
                Text(
                    item.name + " · "
                        + (item.running
                            ? tr("Durdurulsun mu?", "Stop?", "¿Detener?")
                            : tr("Başlatılsın mı?", "Start?", "¿Iniciar?")))
                HStack {
                    Button(tr("Vazgeç", "Cancel", "Cancelar")) { selected = nil }
                    Button(tr("Onayla", "Confirm", "Confirmar")) { reload(item) }
                }
            }
            if !containers.isEmpty || !ports.isEmpty || !pods.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(containers) { item in
                            HStack {
                                Circle().fill(item.running ? Color.mint : Color.gray).frame(
                                    width: 7, height: 7)
                                Text(item.name).lineLimit(1)
                                Spacer()
                                Text(item.state).font(.caption).opacity(0.7)
                                Button {
                                    selected = item
                                } label: {
                                    Image(systemName: item.running ? "stop.fill" : "play.fill")
                                }.disabled(waiting || !["running", "exited", "created"].contains(item.state))
                            }.frame(height: 27)
                        }
                        ForEach(ports) { item in
                            HStack {
                                Text(item.app).lineLimit(1)
                                Spacer()
                                if let url = URL(string: "http://localhost:\(item.id)/") {
                                    Link("localhost:\(item.id) ↗", destination: url).monospacedDigit()
                                }
                            }.frame(height: 27)
                        }
                        ForEach(pods, id: \.self) { line in
                            Label(line, systemImage: "airpodspro").frame(
                                maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }.frame(height: min(204, CGFloat(ports.count + containers.count + pods.count) * 39))
            }
        }.onAppear {
            if CommandLine.arguments.contains("--preview") {
                switch tool {
                case .localhost: ports = [.init(app: "node", id: 3000), .init(app: "swift", id: 8080)]
                case .git:
                    path = "/Example/dockdock"
                    repo = RepoSummary(
                        status:
                            "## main\n M Sources/DockDock/Bar.swift\n?? Tests/DockDockTests/NextTests.swift",
                        commit: "e4a952 · Improve the Island")
                case .docker:
                    containers = [
                        .init(id: "abcdef123456", name: "dockdock-api", state: "running"),
                        .init(id: "abcdef654321", name: "postgres", state: "exited"),
                    ]
                case .airpods: pods = ["AirPods Pro · L 80% · R 84% · ▢ 54%"]
                default: break
                }
            } else {
                if tool == .git { path = UserDefaults.standard.string(forKey: "dev.repository") ?? "" }
                reload()
            }
        }.onDisappear { job?.cancel() }
    }
}
enum PodBattery {
    static func connected() async throws -> [String] {
        let data = try await LocalUtility.output(
            "/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json", "-detailLevel", "basic"])
        return try parse(data)
    }
    static func parse(_ data: Data) throws -> [String] {
        try LocalUtility.bluetooth(data).filter {
            $0.localizedCaseInsensitiveContains("AirPods") || $0.contains(" · L ") || $0.contains(" · R ")
                || $0.contains(" · ▢ ")
        }.sorted()
    }
}
