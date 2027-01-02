import SwiftUI

struct GalleryDesign: Codable, Identifiable, Equatable {
    let name: String
    let author: String
    let style: ThemeFile
    var id: String { name + " · " + author }
    static func read(_ data: Data) throws -> [Self] {
        guard data.count <= 65536 else { throw UtilityError.invalid }
        let list = try JSONDecoder().decode([Self].self, from: data)
        guard (1...48).contains(list.count), Set(list.map(\.id)).count == list.count else {
            throw UtilityError.invalid
        }
        for design in list {
            for field in [design.name, design.author] {
                guard (1...40).contains(field.count),
                    !field.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    field.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) })
                else { throw UtilityError.invalid }
            }
            _ = try ThemeFile.decode(JSONEncoder().encode(design.style))
        }
        return list
    }
    static var bundled: [Self] {
        guard let url = Bundle.main.url(forResource: "Themes", withExtension: "json"),
            let data = try? Data(contentsOf: url)
        else { return [] }
        return (try? read(data)) ?? []
    }
    static func fetch() async throws -> [Self] {
        let url = URL(
            string: "https://raw.githubusercontent.com/erenergul/dockdock/main/Resources/Themes.json")!
        let client = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)
        defer { client.invalidateAndCancel() }
        let (stream, response) = try await client.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UtilityError.unavailable }
        var data = Data()
        for try await byte in stream {
            guard data.count < 65536 else { throw UtilityError.invalid }
            data.append(byte)
        }
        return try read(data)
    }
}

struct ThemeGallery: View {
    @ObservedObject var store: Store
    @State private var list = GalleryDesign.bundled
    @State private var previous: ThemeFile?
    @State private var original: UUID?
    @State private var loading = false
    @State private var issue = ""
    @State private var expanded = false
    private func apply(_ file: ThemeFile) {
        var config = store.config
        config.active.theme = file.theme
        config.active.customFinish = file.finish
        config.active.transparency = file.glass
        config.themeMotion = file.moving
        store.config = config
    }
    var body: some View {
        DisclosureGroup(tr("Tema galerisi", "Theme gallery", "Galería de temas"), isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        loading = true
                        issue = ""
                        Task {
                            defer { loading = false }
                            do { list = try await GalleryDesign.fetch() } catch {
                                issue = error.localizedDescription
                            }
                        }
                    } label: {
                        Label(
                            tr("Topluluk temalarını yenile", "Refresh community themes", "Actualizar temas"),
                            systemImage: "arrow.clockwise")
                    }.disabled(loading)
                    if loading { ProgressView().controlSize(.small) }
                    Spacer()
                    if let previous, original == store.config.selected {
                        Button(tr("Geri al", "Undo", "Deshacer")) {
                            apply(previous)
                            self.previous = nil
                        }
                    }
                    Link(
                        tr("Tema gönder ↗", "Submit theme ↗", "Enviar tema ↗"),
                        destination: URL(
                            string: "https://github.com/erenergul/dockdock/blob/main/CONTRIBUTING.md")!)
                }
                if !issue.isEmpty { Text(issue).font(.caption).foregroundStyle(.orange) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 167), spacing: 12)], spacing: 12) {
                    ForEach(list) { entry in
                        let style = entry.style
                        Button {
                            let active = store.config.active
                            previous = ThemeFile(
                                theme: active.theme, finish: active.customFinish, glass: active.transparency,
                                moving: store.config.themeMotion != false)
                            original = store.config.selected
                            apply(style)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Surface(theme: style.theme, radius: 14, finish: style.finish)
                                    .environment(\.dockTransparency, style.glass)
                                    .frame(height: 62)
                                    .overlay {
                                        HStack(spacing: 10) {
                                            ForEach(
                                                ["safari.fill", "music.note", "terminal.fill", "calendar"],
                                                id: \.self
                                            ) { symbol in
                                                Image(systemName: symbol).foregroundStyle(.white).frame(
                                                    width: 27, height: 27
                                                ).background(
                                                    .black.opacity(0.32),
                                                    in: RoundedRectangle(cornerRadius: 8))
                                            }
                                        }
                                    }
                                Text(entry.name).font(.headline).lineLimit(1)
                                Text(entry.author).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }.buttonStyle(.plain)
                    }
                }
                Text(
                    tr(
                        "Bir temaya tıklayınca etkin alana uygulanır. Hareket ayarı tüm alanları etkiler.",
                        "Click to apply to the current workspace. Motion applies to all workspaces.",
                        "Pulsa para aplicar. El movimiento afecta a todos los espacios.")
                ).font(.caption).foregroundStyle(.secondary)
            }.padding(.top, 12)
        }.padding(14).background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }
}
