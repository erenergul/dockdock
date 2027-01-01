import SwiftUI

enum FileShelf {
    // Keep references only. Do not resolve aliases, copy files or discard offline volumes.
    static func normalized(_ urls: [URL]) -> [URL] {
        var paths = Set<String>()
        return urls.compactMap { url in
            guard url.isFileURL, (url.host ?? "").isEmpty, url.path.hasPrefix("/"),
                url.user == nil, url.password == nil, url.port == nil,
                url.query == nil, url.fragment == nil, !url.path.contains("\0")
            else { return nil }
            let file = url.standardizedFileURL
            return paths.insert(file.path).inserted ? file : nil
        }
    }
}

extension Space {
    @discardableResult
    mutating func addToShelf(_ urls: [URL]) -> Bool {
        let previous = shelf ?? []
        let additions = FileShelf.normalized(urls)
        guard !additions.isEmpty else { return false }
        let updated = FileShelf.normalized(additions + previous)
        if updated != previous { shelf = updated }
        return true
    }

    mutating func removeFromShelf(_ url: URL) {
        shelf?.removeAll { $0 == url }
        if shelf?.isEmpty == true { shelf = nil }
    }

    mutating func acceptDrop(_ urls: [URL], onShelf: Bool) -> Bool {
        if onShelf && widgets.contains(.shelf) { return addToShelf(urls) }
        let before = pins.count
        for url in urls {
            if url.isFileURL {
                add(.file(url))
            } else if let link = Pin.web(url.absoluteString) {
                add(link)
            }
        }
        return pins.count > before
    }
}

struct FileShelfPanel: View {
    @ObservedObject var store: Store
    @State private var targeted = false
    @State private var query = ""
    private var files: [URL] { store.config.active.shelf ?? [] }
    private var filtered: [URL] {
        guard !query.isEmpty else { return files }
        return files.filter { $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
    }
    private var accent: Color {
        store.config.active.theme == .frost ? Color(hex: 0x1b5699) : Widget.shelf.accent
    }

    var body: some View {
        VStack(spacing: 12) {
            if files.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray.and.arrow.down.fill").font(.system(size: 30)).foregroundStyle(
                        accent)
                    Text(tr("Dosya veya klasör bırak", "Drop files or folders", "Suelta archivos o carpetas"))
                        .font(.headline)
                    Text(
                        tr(
                            "Bu çalışma alanına eklenir.", "Saved in this workspace.",
                            "Guardado en este espacio.")
                    )
                    .font(.callout).opacity(0.72)
                }.frame(maxWidth: .infinity, minHeight: 126)
                    .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
            } else {
                HStack {
                    Image(systemName: "magnifyingglass").opacity(0.65)
                    TextField(tr("Rafta ara", "Search shelf", "Buscar en la bandeja"), text: $query)
                        .textFieldStyle(.plain)
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .accessibilityLabel(tr("Aramayı temizle", "Clear search", "Borrar búsqueda"))
                    }
                }.padding(9).background(.primary.opacity(0.075), in: RoundedRectangle(cornerRadius: 10))
                ScrollView {
                    LazyVStack(spacing: 5) {
                        if filtered.isEmpty {
                            Text(tr("Eşleşen öğe yok", "No matching items", "Sin resultados")).padding()
                        }
                        ForEach(filtered, id: \.self) { file in
                            ShelfRow(file: file, open: { store.open(.file(file)) }) {
                                store.config.active.removeFromShelf(file)
                                if files.isEmpty { query = "" }
                            }
                        }
                    }
                }.frame(height: CGFloat(min(5, files.count) * 53 - 5))
            }
            HStack {
                Text(
                    tr(
                        "Raftan kaldırmak dosyayı silmez.", "Removing an item keeps the file.",
                        "Al quitar un elemento se conserva el archivo.")
                )
                .font(.caption).opacity(0.72)
                Spacer()
                Button(action: chooseFiles) {
                    Label(tr("Ekle", "Add", "Añadir"), systemImage: "plus")
                        .font(.callout.bold()).foregroundStyle(accent)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(accent.opacity(0.14), in: Capsule())
                }
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .overlay {
            if targeted {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4])).padding(-5)
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            let accepted = store.config.active.addToShelf(urls)
            if accepted { query = "" }
            return accepted
        } isTargeted: {
            targeted = $0
        }
    }

    private func chooseFiles() {
        let space = store.config.selected
        store.popover = nil
        let picker = NSOpenPanel()
        picker.canChooseFiles = true
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = true
        picker.prompt = tr("Rafa ekle", "Add to shelf", "Añadir a la bandeja")
        picker.begin { response in
            if response == .OK, let i = store.config.spaces.firstIndex(where: { $0.id == space }) {
                store.config.spaces[i].addToShelf(picker.urls)
            }
            if store.config.selected == space, store.config.active.widgets.contains(.shelf),
                store.popover == nil, !store.hidden
            {
                store.showCard?(.shelf)
            }
        }
    }
}

struct ShelfRow: View {
    let file: URL
    let open: () -> Void
    let remove: () -> Void
    @State private var available = false
    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: 10) {
            Button(action: open) {
                HStack(spacing: 9) {
                    Group {
                        if let icon {
                            Image(nsImage: icon).resizable()
                        } else {
                            Image(systemName: "questionmark.folder").font(.title2).foregroundStyle(.secondary)
                        }
                    }.frame(width: 29, height: 29)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(file.lastPathComponent).font(.body.weight(.medium)).truncationMode(.middle)
                        Text(
                            available
                                ? (file.deletingLastPathComponent().path as NSString)
                                    .abbreviatingWithTildeInPath
                                : tr("Öğeye erişilemiyor", "Item unavailable", "Elemento no disponible")
                        )
                        .font(.caption).truncationMode(.head).opacity(0.65)
                    }.lineLimit(1)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.disabled(!available).help(file.path)
                .onDrag { NSItemProvider(object: file as NSURL) }
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([file])
            } label: {
                Image(systemName: "magnifyingglass").frame(width: 22, height: 26)
            }
            .disabled(!available).help(tr("Finder’da göster", "Reveal in Finder", "Mostrar en Finder"))
            Button(action: remove) {
                Image(systemName: "minus.circle").frame(width: 22, height: 26)
            }.help(tr("Raftan kaldır", "Remove from shelf", "Quitar de la bandeja"))
        }
        .padding(.horizontal, 10).frame(height: 48)
        .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 11))
        .task(id: file) {
            let url = file
            let found = await Task.detached(priority: .utility) {
                FileManager.default.fileExists(atPath: url.path)
            }.value
            guard !Task.isCancelled else { return }
            available = found
            if found { icon = NSWorkspace.shared.icon(forFile: url.path) }
        }
    }
}
