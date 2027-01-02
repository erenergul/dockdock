import SwiftUI

struct DockOrderList: View {
    @ObservedObject var store: Store
    @State private var target: String?
    private var space: Space { store.config.active }
    private var prefix: String { "dockdock:" + space.id.uuidString + ":" }

    var body: some View {
        let items = store.dockItems
        let keys = items.keys
        return VStack(alignment: .leading, spacing: 0) {
            Label(
                tr(
                    "Uygulamaları ve widget’ları birlikte sürükleyerek sırala. Sabitlemediğin uygulamalar yalnızca açıkken görünür.",
                    "Drag apps and widgets into any order. Unpinned apps appear only while running.",
                    "Arrastra apps y widgets en cualquier orden. Las apps sin fijar solo se ven mientras están abiertas."
                ),
                systemImage: "arrow.up.arrow.down"
            )
            .font(.callout).foregroundStyle(.secondary).padding(14)
            if keys.isEmpty {
                ContentUnavailableView(
                    tr("Henüz öğe yok", "No items yet", "Sin elementos"), systemImage: "square.stack",
                    description: Text(
                        tr(
                            "Ekle menüsünü kullan veya dosyaları Dock’a sürükle.",
                            "Use Add or drag files onto the dock.", "Usa Añadir o arrastra archivos al Dock.")
                    ))
            }
            ForEach(Array(keys.enumerated()), id: \.element) { i, key in
                Divider()
                HStack(spacing: 12) {
                    Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                    item(key, running: items.running)
                    Button {
                        if i > 0 { move(key, keys[i - 1]) }
                    } label: {
                        Image(systemName: "chevron.up").frame(width: 22, height: 28)
                    }.disabled(i == 0).help(tr("Yukarı taşı", "Move up", "Subir"))
                    Button {
                        if i + 1 < keys.count { move(key, keys[i + 1]) }
                    } label: {
                        Image(systemName: "chevron.down").frame(width: 22, height: 28)
                    }.disabled(i == keys.count - 1).help(tr("Aşağı taşı", "Move down", "Bajar"))
                }
                .buttonStyle(.plain).padding(.horizontal, 14).frame(height: 48)
                .contentShape(Rectangle())
                .background(target == key ? Color.accentColor.opacity(0.18) : .clear)
                .draggable(prefix + key)
                .dropDestination(for: DockDrop.self) { values, _ in
                    guard case .layout(let text) = values.first, text.hasPrefix(prefix) else { return false }
                    return move(String(text.dropFirst(prefix.count)), key)
                } isTargeted: { over in
                    if over { target = key } else if target == key { target = nil }
                }
            }
        }.background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }

    @discardableResult
    private func move(_ key: String, _ destination: String) -> Bool {
        withAnimation(.snappy) { store.arrange(key, at: destination) }
    }

    @ViewBuilder private func item(_ key: String, running: [Pin]) -> some View {
        if let widget = Widget(rawValue: key) {
            let custom = space.creation(widget)
            Image(systemName: custom?.kind.symbol ?? widget.symbol)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 30, height: 30)
                .foregroundStyle(widget.accent)
                .background(widget.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            Text(custom?.title ?? widget.title).fontWeight(.medium).lineLimit(1)
            Spacer()
            Text("Widget").font(.callout).foregroundStyle(.secondary)
            Button {
                store.config.active.remove(key)
            } label: {
                Image(systemName: "minus.circle").frame(width: 24, height: 28)
            }.help(tr("Widget’ı kaldır", "Remove widget", "Quitar widget"))
        } else {
            let live = running.first { $0.id.uuidString == key }
            if let pin = live ?? space.pins.first(where: { $0.id.uuidString == key }) {
                Image(nsImage: store.image(pin)).resizable().scaledToFit().frame(width: 30, height: 30)
                Text(pin.title).fontWeight(.medium).lineLimit(1).help(pin.url.absoluteString)
                Spacer()
                if live != nil {
                    Text(tr("Açık", "Running", "Abierta")).font(.callout).foregroundStyle(.secondary)
                }
                Button {
                    if live != nil { store.pinRunning(pin) } else { store.unpin(pin) }
                } label: {
                    Image(systemName: live != nil ? "pin" : "pin.fill")
                        .foregroundStyle(live != nil ? Color.secondary : Color.accentColor)
                        .frame(width: 24, height: 28)
                }.help(
                    live != nil
                        ? tr("Sabitle", "Pin", "Fijar") : tr("Sabitlemeyi kaldır", "Unpin", "Desfijar"))
            }
        }
    }
}
