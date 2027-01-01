import SwiftUI

/// The command line accepts data only. Imported workspaces never execute scripts.
struct WidgetUpdate: Codable, Equatable {
    enum State: String, Codable {
        case running, success, error, idle
        var title: String {
            switch self {
            case .running: tr("Çalışıyor", "Running", "En curso")
            case .success: tr("Bitti", "Done", "Listo")
            case .error: tr("Hata", "Error", "Error")
            case .idle: tr("Bekliyor", "Idle", "En espera")
            }
        }
        var symbol: String {
            switch self {
            case .running: "arrow.triangle.2.circlepath"
            case .success: "checkmark"
            case .error: "exclamationmark"
            case .idle: "terminal"
            }
        }
    }
    let state: State
    let text: String
    let progress: Int?
    let updated: Date

    var valid: Bool {
        !text.isEmpty && text.utf8.count <= 512 && (0...100).contains(progress ?? 0)
            && text.rangeOfCharacter(from: .controlCharacters) == nil
    }

    var percent: String? {
        progress.map { (Double($0) / 100).formatted(.percent.precision(.fractionLength(0))) }
    }

    var summary: String {
        if let percent { return percent + " · " + text }
        return text
    }
    func tint(base: Color) -> Color {
        switch state {
        case .success: Color(hex: 0x68e0a4)
        case .error: Color(hex: 0xff8792)
        default: base
        }
    }
}

enum StatusCommand {
    enum Failure: Error { case usage, unknownWidget }
    static let usage = """
        DockDock --widget list
        DockDock --widget UUID running|success|error|idle "Text" [0-100]
        DockDock --widget UUID clear
        """
    static var root: URL {
        #if DEBUG
            if let test = ProcessInfo.processInfo.environment["DOCKDOCK_TEST_STATUS_DIR"] {
                return URL(fileURLWithPath: test, isDirectory: true)
            }
        #endif
        return URL.applicationSupportDirectory.appending(path: "DockDock")
    }
    static let changed = Notification.Name("org.dockdock.launcher.widget.changed")

    static func example(_ id: UUID) -> String {
        let path = Bundle.main.executableURL?.path ?? "/Applications/DockDock.app/Contents/MacOS/DockDock"
        let safePath = path.replacingOccurrences(of: "'", with: "'\\''")
        return "'\(safePath)' --widget \(id.uuidString) running 'Build' 65"
    }

    static func file(_ id: UUID, root: URL) -> URL {
        root.appending(path: "WidgetStatus").appending(path: id.uuidString + ".json")
    }

    static func load(_ id: UUID, root: URL = root) -> WidgetUpdate? {
        let path = file(id, root: root)
        guard
            let attributes = try? path.resourceValues(forKeys: [
                .isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey,
            ]),
            attributes.isRegularFile == true, attributes.isSymbolicLink != true,
            let size = attributes.fileSize, size <= 4096,
            let data = try? Data(contentsOf: path),
            let update = try? JSONDecoder().decode(WidgetUpdate.self, from: data), update.valid
        else { return nil }
        return update
    }

    static func clear(_ id: UUID, root: URL = root) throws {
        let url = file(id, root: root)
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
        signal(id)
    }

    private static func signal(_ id: UUID) {
        DistributedNotificationCenter.default().postNotificationName(
            changed, object: id.uuidString, userInfo: nil, deliverImmediately: true)
    }

    static func run(_ args: [String], root: URL = root, now: Date = .now) throws -> String {
        if args == ["--help"] || args == ["help"] { return usage }
        guard args == ["list"] || (2...4).contains(args.count) else { throw Failure.usage }
        let config = try Configuration.load(Data(contentsOf: root.appending(path: "config.json")))
        let items = config.spaces.flatMap { ($0.creations ?? []).filter { $0.kind == .status } }
        if args == ["list"] {
            return items.map {
                $0.id.uuidString + "\t" + $0.title.components(separatedBy: .newlines).joined(separator: " ")
            }
            .joined(separator: "\n")
        }
        guard let id = UUID(uuidString: args[0]), items.contains(where: { $0.id == id }) else {
            throw Failure.unknownWidget
        }
        if args.count == 2, args[1] == "clear" {
            try clear(id, root: root)
            return ""
        }
        guard args.count >= 3, let state = WidgetUpdate.State(rawValue: args[1]) else { throw Failure.usage }
        let progress = args.count == 4 ? Int(args[3]) : nil
        let update = WidgetUpdate(
            state: state, text: args[2].trimmingCharacters(in: .whitespacesAndNewlines),
            progress: progress, updated: now)
        guard args.count < 4 || progress != nil, update.valid else { throw Failure.usage }
        let url = file(id, root: root)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(update).write(to: url, options: .atomic)
        signal(id)
        return ""
    }
}

struct StatusContent<Content: View>: View {
    let id: UUID
    @ViewBuilder var content: (WidgetUpdate?) -> Content
    @SwiftUI.State private var update: WidgetUpdate?
    var body: some View {
        content(update)
            .onChange(of: id, initial: true) { update = StatusCommand.load(id) }
            .onReceive(
                DistributedNotificationCenter.default().publisher(
                    for: StatusCommand.changed, object: id.uuidString as NSString
                )
                .receive(on: RunLoop.main)
            ) { _ in update = StatusCommand.load(id) }
    }
}

private struct StatusBar: View {
    let progress: Int
    let tint: Color
    var body: some View {
        GeometryReader { space in
            Capsule().fill(tint.opacity(0.22))
                .overlay(alignment: .leading) {
                    Capsule().fill(tint).frame(width: space.size.width * CGFloat(progress) / 100)
                }
        }.accessibilityHidden(true)
    }
}

struct StatusFace: View {
    let item: PersonalWidget
    let size: CGFloat
    let vertical: Bool
    var body: some View {
        StatusContent(id: item.id) { update in
            let tint = update?.tint(base: item.color) ?? item.color
            let status = update?.state ?? .idle
            let badge = Image(systemName: status.symbol).font(.system(size: size * 0.30, weight: .bold))
                .foregroundStyle(Color(hex: 0x131725)).frame(width: size * 0.62, height: size * 0.62)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: size * 0.18))
            if vertical {
                VStack(spacing: 1) {
                    badge
                    Text(update?.percent ?? status.title)
                        .font(.system(size: size * 0.2)).lineLimit(1).minimumScaleFactor(0.6)
                }.help(update?.text ?? item.title)
            } else {
                HStack(spacing: size * 0.11) {
                    badge
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title.isEmpty ? item.kind.title : item.title).lineLimit(1)
                        Text(update?.summary ?? status.title).lineLimit(1).font(.system(size: size * 0.22))
                            .monospacedDigit().opacity(0.85)
                        if let progress = update?.progress {
                            StatusBar(progress: progress, tint: tint).frame(height: 3)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

struct StatusSetup: View {
    let item: PersonalWidget
    var compact = false
    @State private var copied = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !compact {
                Text(
                    tr(
                        "Kartı kaydet. Ardından örnek komutu Terminal’de çalıştır veya kendi betiğine ekle.",
                        "Save the card, then run this example in Terminal or add it to your script.",
                        "Guarda la tarjeta y ejecuta este ejemplo en Terminal o añádelo a tu script.")
                )
                .font(.callout).fixedSize(horizontal: false, vertical: true)
                Text(verbatim: StatusCommand.example(item.id)).font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    .padding(10).background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }
            Button {
                let board = NSPasteboard.general
                board.clearContents()
                copied = board.setString(StatusCommand.example(item.id), forType: .string)
            } label: {
                Label(
                    copied
                        ? tr("Kopyalandı", "Copied", "Copiado")
                        : tr("Komutu kopyala", "Copy command", "Copiar comando"),
                    systemImage: copied ? "checkmark" : "doc.on.doc")
            }
        }
    }
}

struct StatusPanel: View {
    let item: PersonalWidget
    @State private var failed = false
    var body: some View {
        StatusContent(id: item.id) { update in
            VStack(alignment: .leading, spacing: 12) {
                if let update {
                    let tint = update.tint(base: item.color)
                    HStack {
                        Label(update.state.title, systemImage: update.state.symbol).foregroundStyle(tint)
                        Spacer()
                        Text(update.updated, style: .relative).font(.caption).opacity(0.75)
                            .help(update.updated.formatted())
                    }
                    Text(verbatim: update.text).textSelection(.enabled).lineLimit(4)
                    if let progress = update.progress {
                        HStack(spacing: 10) {
                            StatusBar(progress: progress, tint: tint).frame(height: 7)
                            Text(update.percent ?? "").monospacedDigit().font(.callout.bold())
                        }
                    }
                    Divider()
                    HStack {
                        StatusSetup(item: item, compact: true)
                        Spacer()
                        Button(tr("Durumu temizle", "Clear status", "Borrar estado")) {
                            do {
                                try StatusCommand.clear(item.id)
                                failed = false
                            } catch { failed = true }
                        }
                    }
                    if failed {
                        Text(tr("Temizlenemedi", "Unable to clear", "No se pudo borrar")).foregroundStyle(
                            .red)
                    }
                } else {
                    StatusSetup(item: item)
                }
            }
        }
    }
}
