import SwiftUI

extension Pin {
    var isBrowsable: Bool {
        guard url.isFileURL, !isApp,
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        else { return false }
        return values.isDirectory == true && values.isPackage != true
    }
}
extension Store {
    func browse(_ pin: Pin, local: CGRect) {
        if popover == Widget.folders.rawValue, folderURL == pin.url {
            popover = nil
            return
        }
        popover = nil
        folderSource = (panelFrame?()).flatMap { TileBounds.screenRect(local, dock: $0) }
        folderURL = pin.url
        openingFolder = true
        popover = Widget.folders.rawValue
        openingFolder = false
    }
}
struct FolderItem: Identifiable {
    let url: URL
    let folder: Bool
    var id: URL { url }
    static func list(_ folder: URL) throws -> [Self] {
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: [.skipsHiddenFiles])
        return urls.map { Self(url: $0, folder: Pin(url: $0, title: "").isBrowsable) }.sorted {
            if $0.folder != $1.folder { return $0.folder }
            return $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent)
                == .orderedAscending
        }
    }
}
struct FolderPanel: View {
    @ObservedObject var store: Store
    @State private var path: [URL] = []
    @State private var files: [FolderItem] = []
    @State private var query = ""
    @State private var failed = false
    @State private var loading = false
    @State private var revision = 0
    var current: URL? { path.last ?? store.folderURL }
    var body: some View {
        VStack(spacing: 10) {
            if let current {
                HStack {
                    Button {
                        if path.isEmpty { store.popover = nil } else { path.removeLast() }
                    } label: {
                        Image(systemName: "chevron.left")
                    }.accessibilityLabel(tr("Geri", "Back", "Atrás"))
                    Text(current.lastPathComponent).lineLimit(1).fontWeight(.semibold).help(current.path)
                    Spacer()
                    Button {
                        revision += 1
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }.accessibilityLabel(tr("Yenile", "Refresh", "Actualizar"))
                    Button(tr("Finder’da aç", "Open in Finder", "Abrir en Finder")) {
                        store.open(.file(current))
                    }
                }
                TextField(tr("Klasörde ara", "Search folder", "Buscar en la carpeta"), text: $query)
                    .textFieldStyle(.roundedBorder)
                let filtered = files.filter {
                    query.isEmpty || $0.url.lastPathComponent.localizedCaseInsensitiveContains(query)
                }
                ScrollView {
                    LazyVStack(spacing: 4) {
                        if loading {
                            ProgressView().padding()
                        } else if failed {
                            Text(
                                tr(
                                    "Klasör okunamadı. Finder’dan konumu ve erişimi kontrol et.",
                                    "Cannot read folder. Check its location and access in Finder.",
                                    "No se puede leer la carpeta. Revisa su ubicación y los permisos en Finder."
                                ))
                        } else if filtered.isEmpty {
                            Text(tr("Öğe yok", "No items", "Sin elementos")).foregroundStyle(.secondary)
                                .padding()
                        }
                        ForEach(filtered) { item in
                            HStack {
                                Button {
                                    if item.folder {
                                        path.append(item.url)
                                    } else {
                                        store.open(.file(item.url))
                                    }
                                } label: {
                                    HStack {
                                        Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                                            .resizable().frame(width: 26, height: 26)
                                        Text(item.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                                        Spacer()
                                        if item.folder {
                                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                        }
                                    }.contentShape(Rectangle())
                                }.onDrag { NSItemProvider(object: item.url as NSURL) }
                                Button {
                                    NSWorkspace.shared.activateFileViewerSelecting([item.url])
                                } label: {
                                    Image(systemName: "magnifyingglass").padding(6)
                                }.accessibilityLabel(
                                    tr("Finder’da göster", "Reveal in Finder", "Mostrar en Finder"))
                            }.buttonStyle(.plain).padding(7).background(
                                .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }.frame(height: 252)
                    .task(id: current.absoluteString + "#" + String(revision)) {
                        loading = true
                        failed = false
                        files = []
                        query = ""
                        let result = await Task.detached(priority: .userInitiated) {
                            try? FolderItem.list(current)
                        }.value
                        guard !Task.isCancelled else { return }
                        loading = false
                        failed = result == nil
                        files = result ?? []
                    }
            } else {
                ForEach(
                    [URL.downloadsDirectory, .documentsDirectory, .desktopDirectory, .applicationDirectory],
                    id: \.self
                ) { url in
                    Button {
                        path.append(url)
                    } label: {
                        HStack {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(
                                width: 26, height: 26)
                            Text(FileManager.default.displayName(atPath: url.path))
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.padding(9).background(
                            .primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}
