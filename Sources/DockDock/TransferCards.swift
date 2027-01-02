import SwiftUI

enum Transfer {
    @MainActor @discardableResult static func share(_ files: [URL], store: Store) -> Bool {
        let valid = files.filter { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) }
        guard !valid.isEmpty, valid.count == files.count,
            let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: valid)
        else {
            store.tools.summaries[.airdrop] = tr("Kullanılamıyor", "Unavailable", "No disponible")
            return false
        }
        store.popover = nil
        service.perform(withItems: valid)
        return true
    }
    static func endpoint(_ text: String, ssh: Bool) -> URL? {
        if ssh {
            guard text.count <= 250,
                text.range(
                    of: #"^(?:[a-zA-Z0-9_][a-zA-Z0-9._-]*@)?[a-zA-Z0-9][a-zA-Z0-9.-]*(?::[0-9]{1,5})?$"#,
                    options: .regularExpression) != nil,
                !text.contains(where: \.isWhitespace), let url = URL(string: "ssh://" + text),
                url.host != nil,
                (1...65535).contains(url.port ?? 22)
            else { return nil }
            return url
        }
        guard let url = LocalUtility.website(text), url.query == nil, url.fragment == nil else { return nil }
        return url
    }
}

struct AirDropTarget: ViewModifier {
    let active: Bool
    let store: Store
    @State private var targeted = false
    @ViewBuilder func body(content: Content) -> some View {
        if active {
            content.overlay {
                if targeted { RoundedRectangle(cornerRadius: 11).stroke(Color.cyan, lineWidth: 2) }
            }
            .dropDestination(for: URL.self) { urls, _ in
                Transfer.share(urls, store: store)
            } isTargeted: {
                targeted = $0
            }
        } else {
            content
        }
    }
}

struct AirDropCard: View {
    let store: Store
    @State private var error = false
    var body: some View {
        VStack(spacing: 10) {
            Button {
                let dialog = NSOpenPanel()
                dialog.allowsMultipleSelection = true
                if dialog.runModal() == .OK { error = !Transfer.share(dialog.urls, store: store) }
            } label: {
                VStack(spacing: 8) {
                    Image(systemName: "airplayaudio").font(.system(size: 31)).foregroundStyle(.cyan)
                    Text(tr("Dosyaları bırak veya seç", "Drop or choose files", "Suelta o elige archivos"))
                        .font(.headline)
                    Text(
                        tr(
                            "Alıcıyı AirDrop’ta seç.", "Choose a recipient in AirDrop.",
                            "Elige el destinatario en AirDrop.")
                    ).font(.caption)
                }.frame(maxWidth: .infinity, minHeight: 112).background(
                    .cyan.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain)
            if error {
                Text(tr("AirDrop kullanılamıyor.", "AirDrop unavailable.", "AirDrop no disponible."))
                    .foregroundStyle(.orange)
            }
        }.dropDestination(for: URL.self) { urls, _ in
            error = !Transfer.share(urls, store: store)
            return !error
        }
    }
}

struct OCRCard: View {
    let store: Store
    var body: some View {
        Button {
            store.popover = nil
            store.cards.dismiss(immediately: true)
            Task {
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                defer { try? FileManager.default.removeItem(at: dir) }
                do {
                    try FileManager.default.createDirectory(
                        at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                    let file = dir.appendingPathComponent("area.png")
                    try await Task.sleep(for: .milliseconds(280))
                    _ = try await LocalUtility.output(
                        "/usr/sbin/screencapture", ["-i", "-s", "-x", file.path])
                    let text = try await Task.detached(priority: .userInitiated) {
                        try OnDeviceGuide.lines(in: Data(contentsOf: file)).map(\.text).joined(
                            separator: "\n")
                    }.value
                    guard !text.isEmpty else { throw UtilityError.unavailable }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    store.tools.summaries[.ocr] = "✓ \(text.count) " + tr("harf", "chars", "letras")
                } catch { store.tools.summaries[.ocr] = tr("Kopyalanmadı", "Not copied", "Sin copiar") }
            }
        } label: {
            Label(
                tr("Alan seç ve metni kopyala", "Select area and copy text", "Seleccionar y copiar texto"),
                systemImage: "text.viewfinder"
            ).frame(maxWidth: .infinity).padding(12).background(
                .primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain)
        Text(
            tr(
                "Mac’te tanınır · Esc ile iptal", "On-device recognition · Esc to cancel",
                "Reconocimiento local · Esc para cancelar")
        ).font(.caption)
    }
}

struct EndpointCard: View {
    let store: Store
    let ssh: Bool
    @State private var input = ""
    @State private var entries = [String]()
    @State private var status = [String: String]()
    @State private var error = ""
    @State private var live = false
    @State private var job: Task<Void, Never>?
    private var key: String { ssh ? "saved.ssh" : "saved.api" }
    private func save() { UserDefaults.standard.set(entries, forKey: key) }
    private func probe() {
        job?.cancel()
        guard !ssh else { return }
        job = Task { @MainActor in
            repeat {
                var good = 0
                for entry in entries {
                    guard !Task.isCancelled, let url = Transfer.endpoint(entry, ssh: false) else { return }
                    let result = (try? await LocalUtility.probe(url)) ?? "—"
                    guard !Task.isCancelled else { return }
                    status[entry] = result
                    if result.first == "2" { good += 1 }
                }
                store.tools.summaries[.api] = entries.isEmpty ? nil : "\(good) / \(entries.count) OK"
                guard live else { return }
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            } while !Task.isCancelled
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField(ssh ? "user@host:22" : "https://example.org/health", text: $input).textFieldStyle(
                    .roundedBorder)
                Button {
                    let entry = input.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard Transfer.endpoint(entry, ssh: ssh) != nil else {
                        error = UtilityError.invalid.localizedDescription
                        return
                    }
                    if !entries.contains(entry) { entries.append(entry) }
                    input = ""
                    error = ""
                    save()
                    if live { probe() }
                } label: {
                    Image(systemName: "plus.circle.fill")
                }.disabled(entries.count >= 8 || input.isEmpty)
            }
            Text(
                ssh
                    ? tr(
                        "Terminal’de açılır. Parola ekleme.", "Opens in Terminal. No passwords.",
                        "Abre Terminal. Sin contraseñas.")
                    : tr(
                        "Yalnızca HTTPS HEAD · Anahtar veya sorgu ekleme.",
                        "HTTPS HEAD only · No keys or queries.", "Solo HTTPS HEAD · Sin claves ni consultas.")
            ).font(.caption).foregroundStyle(.secondary)
            if !error.isEmpty { Text(error).foregroundStyle(.orange) }
            ForEach(entries, id: \.self) { entry in
                HStack {
                    Text(entry).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    if ssh {
                        Button(tr("Bağlan", "Connect", "Conectar")) {
                            if let url = Transfer.endpoint(entry, ssh: true),
                                let terminal = NSWorkspace.shared.urlForApplication(
                                    withBundleIdentifier: "com.apple.Terminal")
                            {
                                NSWorkspace.shared.open(
                                    [url], withApplicationAt: terminal, configuration: .init()
                                ) { _, err in
                                    if let err { Task { @MainActor in error = err.localizedDescription } }
                                }
                            }
                        }
                    } else {
                        let value = status[entry] ?? "—"
                        Text(value).monospacedDigit().font(.caption).foregroundStyle(
                            value.first == "2" ? Color.mint : Color.orange)
                    }
                    Button {
                        job?.cancel()
                        entries.removeAll { $0 == entry }
                        save()
                        if live { probe() }
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                }
            }
            if !ssh {
                HStack {
                    Toggle(
                        tr("Açıkken 30 sn’de bir", "Every 30s while open", "Cada 30 s al abrir"), isOn: $live
                    ).onChange(of: live) { _, on in if on { probe() } else { job?.cancel() } }
                    Spacer()
                    Button(tr("Sına", "Test", "Probar")) { probe() }
                }.disabled(entries.isEmpty)
            }
        }.onAppear {
            entries = Array(
                (UserDefaults.standard.stringArray(forKey: key) ?? []).filter {
                    Transfer.endpoint($0, ssh: ssh) != nil
                }.prefix(8))
        }
        .onDisappear { job?.cancel() }
    }
}
