import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

enum IconPack: String, Codable, CaseIterable {
    case theme, original, pixel, symbols, graphite
    var label: String {
        switch self {
        case .graphite: tr("Grafit", "Graphite", "Grafito")
        case .theme: tr("Temaya göre", "Theme", "Tema")
        case .original: tr("Orijinal", "Original", "Original")
        case .pixel: tr("Piksel", "Pixel", "Píxel")
        case .symbols: tr("Simgeler", "Symbols", "Símbolos")
        }
    }
}

@MainActor final class CustomIcons {
    private var images = [URL: NSImage]()
    private var missing = Set<URL>()
    func load(_ url: URL?) -> NSImage? {
        guard let url, url.isFileURL, (url.host ?? "").isEmpty,
            ["png", "icns"].contains(url.pathExtension.lowercased()), !missing.contains(url)
        else { return nil }
        if let image = images[url] { return image }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let thumb = CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 256,
                ] as CFDictionary)
        else {
            missing.insert(url)
            return nil
        }
        let image = NSImage(cgImage: thumb, size: NSSize(width: thumb.width, height: thumb.height))
        images[url] = image
        return image
    }

    func importFolder(store: Store) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.message = tr(
            "Örneğin Safari.png veya Safari.icns içeren bir klasör seç.",
            "Choose a folder containing icons such as Safari.png or Safari.icns.",
            "Elige una carpeta con iconos como Safari.png o Safari.icns.")
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        images.removeAll()
        missing.removeAll()
        var space = store.config.active
        var matched = false
        for index in space.pins.indices {
            let name = space.pins[index].url.deletingPathExtension().lastPathComponent
            guard !name.isEmpty && !name.contains("/") && name != "." && name != ".." else { continue }
            for ext in ["png", "icns"] {
                let file = folder.appendingPathComponent(name).appendingPathExtension(ext)
                if load(file) != nil {
                    space.pins[index].customIcon = file
                    matched = true
                    break
                }
            }
        }
        if matched {
            store.config.active = space
        } else {
            store.error = tr(
                "Sabitlenmiş öğelerle eşleşen simge bulunamadı.", "No icons matched the pinned items.",
                "No hay iconos para los elementos fijados.")
        }
    }
}

struct IconOptions: View {
    @ObservedObject var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(
                tr("Simge paketi", "Icon pack", "Paquete de iconos"),
                selection:
                    Binding(
                        get: { store.config.active.pack ?? .theme }, set: { store.config.active.pack = $0 })
            ) {
                ForEach(IconPack.allCases, id: \.self) { Text($0.label).tag($0) }
            }.pickerStyle(.segmented)
            HStack {
                Button(tr("Klasörden simge seç…", "Load icons from folder…", "Cargar iconos de una carpeta…"))
                {
                    store.icons.importFolder(store: store)
                }
                if store.config.active.pins.contains(where: { $0.customIcon != nil }) {
                    Button(tr("Özel simgeleri sıfırla", "Reset custom icons", "Restablecer iconos")) {
                        var space = store.config.active
                        for i in space.pins.indices { space.pins[i].customIcon = nil }
                        store.config.active = space
                    }
                }
                Spacer()
                Text(
                    tr(
                        "Örnek dosya adı  Safari.png", "Example filename  Safari.png",
                        "Ejemplo de nombre  Safari.png")
                ).font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct LoginOption: View {
    @State private var status = SMAppService.mainApp.status
    @State private var failure = ""
    var body: some View {
        VStack(alignment: .leading) {
            Toggle(
                tr(
                    "Oturum açınca DockDock’u başlat", "Launch DockDock at login",
                    "Abrir DockDock al iniciar sesión"),
                isOn: Binding(
                    get: { status == .enabled || status == .requiresApproval },
                    set: { enabled in
                        do {
                            if enabled {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                            failure = ""
                        } catch { failure = error.localizedDescription }
                        status = SMAppService.mainApp.status
                    }))
            if status == .requiresApproval {
                Button(tr("Giriş öğelerini aç", "Open Login Items", "Abrir ítems de inicio")) {
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
            if !failure.isEmpty { Text(failure).font(.caption).foregroundStyle(.secondary) }
        }.onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in
            status = SMAppService.mainApp.status
        }
    }
}
