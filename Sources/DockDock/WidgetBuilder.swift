import SwiftUI

struct PersonalShelf: View {
    @ObservedObject var store: Store
    var search: String
    private struct Selection: Identifiable {
        let space: UUID
        let item: PersonalWidget
        var id: UUID { item.id }
    }
    @State private var draft: Selection?
    @State private var deleting: Selection?

    var body: some View {
        let space = store.config.active
        let list = (space.creations ?? []).filter {
            search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)
                || $0.kind.title.localizedCaseInsensitiveContains(search)
        }
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(tr("Widget’larım", "My widgets", "Mis widgets"), systemImage: "square.stack.3d.up.fill")
                    .font(.headline)
                Spacer()
                Button {
                    draft = Selection(space: space.id, item: PersonalWidget())
                } label: {
                    Label(tr("Yeni widget", "New widget", "Nuevo widget"), systemImage: "plus")
                }.buttonStyle(.borderedProminent).tint(Color.iris).foregroundStyle(.black)
            }
            if space.creations?.isEmpty != false {
                Text(
                    tr(
                        "Kısayol grubu, geri sayım, dünya saati, sistem veya komutla güncellenen durum kartı oluştur.",
                        "Create a shortcut group, countdown, world clock, system or script status card.",
                        "Crea un grupo de atajos, una cuenta atrás, un reloj mundial o una tarjeta del sistema o de estado."
                    )
                )
                .font(.callout).foregroundStyle(.secondary)
            }
            if !list.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 254), spacing: 10)], spacing: 10) {
                    ForEach(list) { item in
                        HStack(spacing: 10) {
                            Button {
                                store.config.active.toggle(item.key)
                            } label: {
                                HStack {
                                    Tile(
                                        widget: item.key, size: 44, vertical: false, theme: space.theme,
                                        store: store)
                                    Spacer(minLength: 0)
                                    Image(
                                        systemName: item.pinned ? "checkmark.circle.fill" : "plus.circle"
                                    )
                                    .font(.title3).foregroundStyle(item.pinned ? item.color : .secondary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain).help(
                                item.pinned
                                    ? tr("Panelden çıkar", "Unpin", "Desfijar")
                                    : tr("Panele ekle", "Pin", "Fijar"))
                            Menu {
                                Button(tr("Düzenle…", "Edit…", "Editar…")) {
                                    draft = Selection(space: space.id, item: item)
                                }
                                Button(tr("Çoğalt…", "Duplicate…", "Duplicar…")) {
                                    var copy = item
                                    copy.id = UUID()
                                    copy.pinned = true
                                    draft = Selection(space: space.id, item: copy)
                                }
                                Divider()
                                Button(tr("Sil…", "Delete…", "Eliminar…"), role: .destructive) {
                                    deleting = Selection(space: space.id, item: item)
                                }
                            } label: {
                                Image(systemName: "ellipsis").frame(width: 24, height: 24)
                            }.buttonStyle(.plain).menuStyle(.button).menuIndicator(.hidden).fixedSize()
                        }.padding(10).background(Color.panel, in: RoundedRectangle(cornerRadius: 13))
                    }
                }
            }
            Divider().padding(.vertical, 3)
        }
        .sheet(item: $draft) { initial in
            WidgetBuilder(store: store, spaceID: initial.space, draft: initial.item)
        }
        .alert(
            tr("Özel widget silinsin mi?", "Delete custom widget?", "¿Eliminar widget personalizado?"),
            isPresented: Binding(
                get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting
        ) { item in
            Button(tr("İptal", "Cancel", "Cancelar"), role: .cancel) {}
            Button(tr("Sil", "Delete", "Eliminar"), role: .destructive) {
                if let i = store.config.spaces.firstIndex(where: { $0.id == item.space }) {
                    store.config.spaces[i].deleteCreation(item.id)
                    if item.item.kind == .status
                        && !store.config.spaces.contains(where: {
                            $0.creation(item.item.key)?.kind == .status
                        })
                    {
                        try? StatusCommand.clear(item.id)
                    }
                }
            }
        } message: { item in
            Text(
                item.item.title
                    + tr(
                        " kaldırılacak. Dosyalar ve uygulamalar korunur.",
                        " will be removed. Files and apps are kept.",
                        " se eliminará. Se conservan los archivos y las apps."))
        }
    }
}

struct WidgetBuilder: View {
    @ObservedObject var store: Store
    let spaceID: UUID
    @State var draft: PersonalWidget
    @State private var address = ""
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var space: Space? { store.config.spaces.first { $0.id == spaceID } }
    private var isNew: Bool { space?.creation(draft.key) == nil }
    private var link: Pin? { Pin.web(address) }
    private var pendingLink: Bool { draft.kind == .group && !address.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(
                    isNew
                        ? tr("Yeni widget", "New widget", "Nuevo widget")
                        : tr("Widget’ı düzenle", "Edit widget", "Editar widget")
                )
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                Spacer()
                Text(space?.name ?? "").foregroundStyle(.secondary)
            }
            HStack(spacing: 20) {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    HStack(spacing: 7) {
                        PersonalFace(
                            item: draft, size: 54, vertical: false, now: tick.date,
                            metrics: store.metrics)
                    }.font(.system(size: 14, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 9).frame(width: 166, height: 54)
                        .background(.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 13))
                }
                VStack(alignment: .leading, spacing: 10) {
                    TextField(tr("Widget adı", "Widget name", "Nombre del widget"), text: $draft.name)
                        .textFieldStyle(.roundedBorder)
                    HStack(spacing: 9) {
                        ForEach(Array(PersonalWidget.palette.enumerated()), id: \.offset) { i, tint in
                            Button {
                                draft.tint = tint
                            } label: {
                                Circle().fill(Color(hex: tint)).frame(width: 21, height: 21)
                                    .overlay {
                                        if draft.tint == tint {
                                            Image(systemName: "checkmark").font(.caption.bold())
                                                .foregroundStyle(.black)
                                        }
                                    }
                            }.buttonStyle(.plain).accessibilityLabel(
                                tr("Renk", "Color", "Color") + " \(i + 1)")
                        }
                        Spacer()
                        Text("\(draft.title.count)/40").font(.caption).foregroundStyle(
                            draft.title.count > 40 ? Color.red : .secondary)
                    }
                }
            }.padding(18).background(
                LinearGradient(
                    colors: [draft.color.opacity(0.31), draft.color.opacity(0.08)],
                    startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 16))
            Picker("", selection: $draft.kind) {
                ForEach(PersonalWidget.Kind.allCases, id: \.self) { kind in Text(kind.title).tag(kind) }
            }.labelsHidden().pickerStyle(.segmented)
            Group {
                switch draft.kind {
                case .group: group
                case .status: StatusSetup(item: draft)
                case .countdown:
                    VStack(alignment: .leading, spacing: 14) {
                        DatePicker(
                            tr("Hedef", "Target", "Destino"), selection: $draft.target,
                            displayedComponents: [.date, .hourAndMinute])
                        Text(
                            tr(
                                "Süre dolduğunda kartta “Süre doldu” yazar.",
                                "The card shows “Time’s up” at the deadline.",
                                "La tarjeta indicará «Tiempo agotado» al vencer el plazo.")
                        )
                        .font(.callout).foregroundStyle(.secondary)
                    }
                case .system:
                    VStack(alignment: .leading, spacing: 12) {
                        Text(
                            tr(
                                "İlk iki ölçüm Dock’ta, tümü kartta görünür.",
                                "The first two appear in the dock. Open the card to see all.",
                                "Los dos primeros aparecen en el Dock. Abre la tarjeta para verlos todos.")
                        )
                        .foregroundStyle(.secondary)
                        ForEach(PersonalWidget.Metric.allCases, id: \.self) { metric in
                            HStack {
                                Toggle(
                                    metric.title,
                                    isOn: Binding(
                                        get: { draft.metrics.contains(metric) },
                                        set: { checked in
                                            draft.metrics.removeAll { $0 == metric }
                                            if checked { draft.metrics.append(metric) }
                                        }))
                                Spacer()
                                if let i = draft.metrics.firstIndex(of: metric) {
                                    Text("\(i + 1)").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                case .clock:
                    VStack(alignment: .leading, spacing: 9) {
                        TextField(
                            tr(
                                "Şehir veya saat dilimi ara", "Find a city or time zone",
                                "Buscar ciudad o zona horaria"), text: $query
                        )
                        .textFieldStyle(.roundedBorder)
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(
                                    TimeZone.knownTimeZoneIdentifiers.filter {
                                        query.isEmpty
                                            || $0.replacingOccurrences(of: "_", with: " ").folding(
                                                options: [.diacriticInsensitive, .caseInsensitive],
                                                locale: .current
                                            )
                                            .localizedCaseInsensitiveContains(
                                                query.folding(
                                                    options: [.diacriticInsensitive, .caseInsensitive],
                                                    locale: .current))
                                    }, id: \.self
                                ) { zone in
                                    Button {
                                        draft.zone = zone
                                    } label: {
                                        HStack {
                                            Text(zone.replacingOccurrences(of: "_", with: " "))
                                            Spacer()
                                            if draft.zone == zone { Image(systemName: "checkmark") }
                                            Text(WorldTime(Date(), zone: zone).text).monospacedDigit()
                                        }.padding(7).background(
                                            .white.opacity(draft.zone == zone ? 0.14 : 0.04),
                                            in: RoundedRectangle(cornerRadius: 7))
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                        Text(draft.zone).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.frame(maxWidth: .infinity, minHeight: 224, maxHeight: 224, alignment: .topLeading)
            Divider()
            HStack {
                Button(tr("İptal", "Cancel", "Cancelar")) { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(
                    isNew
                        ? tr("Panele ekle", "Add to dock", "Añadir al Dock") : tr("Kaydet", "Save", "Guardar")
                ) {
                    guard let i = store.config.spaces.firstIndex(where: { $0.id == spaceID }) else {
                        return
                    }
                    store.config.spaces[i].save(draft)
                    dismiss()
                }.keyboardShortcut(.defaultAction).disabled(!draft.valid || space == nil || pendingLink)
            }
        }.padding(24).frame(width: 508).background(Color(hex: 0x1c1c24)).preferredColorScheme(.dark)
    }

    private var group: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button(
                    tr(
                        "Uygulama, dosya veya klasör seç…", "Choose apps, files or folders…",
                        "Elegir apps, archivos o carpetas…")
                ) {
                    let panel = NSOpenPanel()
                    panel.canChooseFiles = true
                    panel.canChooseDirectories = true
                    panel.allowsMultipleSelection = true
                    if panel.runModal() == .OK { for url in panel.urls { draft.add(.file(url)) } }
                }
                Spacer()
                Text("\(draft.items.count) " + tr("öğe", "items", "elementos")).foregroundStyle(.secondary)
            }
            HStack {
                TextField("https://…", text: $address).textFieldStyle(.roundedBorder)
                Button(tr("Bağlantı ekle", "Add link", "Añadir enlace")) {
                    if let link {
                        draft.add(link)
                        address = ""
                    }
                }.disabled(link == nil)
            }
            if pendingLink && link == nil {
                Text(
                    tr(
                        "Tam bir HTTP veya HTTPS adresi gir.", "Enter a complete HTTP or HTTPS address.",
                        "Escribe una dirección HTTP o HTTPS completa.")
                )
                .foregroundStyle(.orange).font(.caption)
            }
            ScrollView {
                VStack(spacing: 5) {
                    ForEach(draft.items) { pin in
                        HStack {
                            Image(nsImage: store.image(pin)).resizable().frame(width: 23, height: 23)
                            Text(pin.title).lineLimit(1).help(pin.url.absoluteString)
                            Spacer()
                            Button {
                                draft.items.removeAll { $0.id == pin.id }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                        }.padding(5).background(
                            .white.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
                    }
                }
            }
        }
    }
}
