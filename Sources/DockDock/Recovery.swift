import AVFoundation
import EventKit
import Speech
import SwiftUI
import UniformTypeIdentifiers

enum Language {
    static func resolve(_ override: String?, system: String?) -> String {
        let supported = ["tr", "en", "es"]
        if let override, supported.contains(override) { return override }
        return supported.first { system?.hasPrefix($0) == true } ?? "en"
    }
    static let current = resolve(
        UserDefaults.standard.string(forKey: "uiLanguage"), system: Locale.preferredLanguages.first)
}
enum BuildInfo {
    static let version =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
}
extension Binding where Value == Bool? {
    var defaultTrue: Binding<Bool> {
        Binding<Bool>(get: { wrappedValue != false }, set: { wrappedValue = $0 })
    }
    var defaultFalse: Binding<Bool> {
        Binding<Bool>(get: { wrappedValue == true }, set: { wrappedValue = $0 })
    }
}
enum Backup {
    static let maximum = 8 * 1024 * 1024
    static func encode(_ value: Configuration) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(value)
        _ = try decode(data)
        return data
    }
    static func decode(_ data: Data) throws -> Configuration {
        guard data.count <= maximum else { throw CocoaError(.fileReadTooLarge) }
        let raw = try JSONDecoder().decode(Configuration.self, from: data)
        guard raw.spaces.contains(where: { $0.id == raw.selected }),
            (raw.generation ?? 1) <= 2, raw.spaces.count <= 512,
            raw.spaces.allSatisfy({ space in
                let files = space.shelf ?? []
                return space.pins.count <= 2048 && files.count <= 8192
                    && FileShelf.normalized(files).count == files.count
                    && (space.pins + (space.creations ?? []).flatMap(\.items)).allSatisfy {
                        guard let icon = $0.customIcon else { return true }
                        return FileShelf.normalized([icon]).count == 1
                            && ["png", "icns"].contains(icon.pathExtension.lowercased())
                    }
            })
        else { throw CocoaError(.fileReadCorruptFile) }
        var config = try Configuration.load(data)
        config.upgradeCodePreset()
        config.includeAssistantWidgets()
        return config
    }
    static func read(_ url: URL) throws -> Configuration {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        return try decode(file.read(upToCount: maximum + 1) ?? Data())
    }
    static func restore(_ candidate: Configuration, over old: Configuration, at url: URL) throws -> URL {
        let data = try encode(candidate)
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let copy = dir.appendingPathComponent("before-import-\(UUID().uuidString).json")
        try encode(old).write(to: copy, options: .atomic)
        try data.write(to: url, options: .atomic)
        return copy
    }
}
struct RecoveryPanel: View {
    @ObservedObject var store: Store
    @AppStorage("uiLanguage") var language = ""
    @State private var message = ""
    @State private var pending: Configuration?
    @State private var permissions: [Bool] = []
    @State private var duplicates = 0
    @State private var previous: URL?
    private func refresh() {
        permissions = [
            CGPreflightScreenCaptureAccess(), AXIsProcessTrusted(),
            EKEventStore.authorizationStatus(for: .event) == .fullAccess,
            EKEventStore.authorizationStatus(for: .reminder) == .fullAccess,
            AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
            SFSpeechRecognizer.authorizationStatus() == .authorized,
        ]
        if let id = Bundle.main.bundleIdentifier {
            duplicates = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: id).count
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("DockDock " + BuildInfo.version, systemImage: "checkmark.shield").font(.headline)
                Spacer()
                Button(tr("Yedekle…", "Export…", "Exportar…")) { export() }
                Button(tr("Geri yükle…", "Restore…", "Restaurar…")) { select() }
                if let previous {
                    Button(tr("Önceki yedek", "Previous backup", "Copia anterior")) {
                        NSWorkspace.shared.activateFileViewerSelecting([previous])
                    }
                }
            }
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
            } label: {
                Label((Bundle.main.bundlePath as NSString).abbreviatingWithTildeInPath, systemImage: "folder")
                    .lineLimit(1).truncationMode(.middle).font(.callout)
            }.buttonStyle(.plain).foregroundStyle(Color.iris)
            if duplicates > 1 {
                Text(
                    tr(
                        "macOS bu kimlik için birden fazla kopya buldu. Açık sürümün konumunu yukarıdan kontrol et.",
                        "Multiple copies registered. Check the running copy above.",
                        "Hay varias copias registradas. Comprueba la ruta de la copia activa.")
                ).foregroundStyle(.orange)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), alignment: .leading)], spacing: 10) {
                let names = [
                    tr("Ekran kaydı", "Screen recording", "Grabación de pantalla"),
                    tr("Erişilebilirlik", "Accessibility", "Accesibilidad"),
                    tr("Takvim", "Calendar", "Calendario"), tr("Anımsatıcılar", "Reminders", "Recordatorios"),
                    tr("Mikrofon", "Mic", "Micrófono"), tr("Konuşma", "Speech", "Voz"),
                ]
                let panes = [
                    "ScreenCapture", "Accessibility", "Calendars", "Reminders", "Microphone",
                    "SpeechRecognition",
                ]
                ForEach(permissions.indices, id: \.self) { i in
                    Button {
                        if let url = URL(
                            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_"
                                + panes[i])
                        {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Label(names[i], systemImage: permissions[i] ? "checkmark.circle.fill" : "circle")
                            .font(.callout).foregroundStyle(permissions[i] ? Color.mint : Color.secondary)
                    }.buttonStyle(.plain).accessibilityValue(
                        permissions[i]
                            ? tr("Açık", "Allowed", "Permitido") : tr("İzin yok", "No access", "Sin acceso"))
                }
                Button(action: refresh) { Image(systemName: "arrow.clockwise") }.accessibilityLabel(
                    tr("İzinleri yenile", "Refresh permissions", "Actualizar permisos"))
            }
            Text(
                tr(
                    "İzinleri yönetmek için adına tıkla. Yedek, çalışma alanlarını ve yerel yolları içerir. Dosya içerikleri, pano ve sistem izinleri aktarılmaz.",
                    "Click a permission to manage it. Backups contain workspaces and local paths. Files, clipboard and system permissions stay on this Mac.",
                    "Pulsa un permiso para gestionarlo. Las copias incluyen espacios y rutas locales. Los archivos, el portapapeles y los permisos permanecen en el Mac."
                )
            )
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Picker(
                tr("Dil · yeniden açınca", "Language · after restart", "Idioma al reiniciar"),
                selection: $language
            ) {
                Text(tr("Sistem", "System", "Sistema")).tag("")
                Text("Türkçe").tag("tr")
                Text("English").tag("en")
                Text("Español").tag("es")
            }.pickerStyle(.segmented)
            if !message.isEmpty { Text(message).font(.callout) }
        }.padding(14).background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
            .onAppear { refresh() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) {
                _ in refresh()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) {
                _ in refresh()
            }
            .alert(
                tr("Ayarlar değiştirilsin mi?", "Replace settings?", "¿Reemplazar ajustes?"),
                isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                presenting: pending
            ) { candidate in
                Button(tr("Geri yükle", "Restore", "Restaurar"), role: .destructive) {
                    do {
                        previous = try store.restore(candidate)
                        message = tr(
                            "Geri yüklendi. Eski düzen ayrıca yedeklendi.",
                            "Restored. Previous layout saved separately.",
                            "Restaurado. Se ha guardado la configuración anterior.")
                    } catch { message = error.localizedDescription }
                }
                Button(tr("Vazgeç", "Cancel", "Cancelar"), role: .cancel) {}
            } message: { candidate in
                Text(
                    tr(
                        "\(candidate.spaces.count) çalışma alanı mevcut düzenin yerine geçecek. Yalnızca güvendiğin yedekleri kullan. Pano izleme tercihin korunur.",
                        "This will replace your layout with \(candidate.spaces.count) workspaces. Only use trusted backups. Clipboard monitoring stays unchanged.",
                        "Se sustituirá tu diseño por \(candidate.spaces.count) espacios. Usa solo copias de confianza. Se conserva la configuración del portapapeles."
                    ))
            }
    }
    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "DockDock-\(BuildInfo.version).json"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try Backup.encode(store.config).write(to: url, options: .atomic)
                message = tr("Yedek kaydedildi.", "Backup saved.", "Copia guardada.")
            } catch { message = error.localizedDescription }
        }
    }
    private func select() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            do { pending = try Backup.read(url) } catch {
                message = tr(
                    "Yedek okunamadı. Ayarlar korundu.", "Could not read backup. Settings unchanged.",
                    "No se pudo leer la copia. Se conservan los ajustes.")
            }
        }
    }
}
