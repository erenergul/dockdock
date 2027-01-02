import SwiftUI

struct Editor: View {
    @ObservedObject var store: Store
    @State private var search = ""
    @State private var dialog: Dialog?
    @State private var deleting = false
    @State private var name = ""
    @State private var symbol = ""
    @State private var address = ""

    enum Dialog: String, Identifiable {
        case add, edit, link
        var id: String { rawValue }
        var title: String {
            switch self {
            case .add: tr("Yeni çalışma alanı", "New workspace", "Nuevo espacio")
            case .edit: tr("Alanı düzenle", "Edit workspace", "Editar espacio")
            case .link: tr("Bağlantı ekle", "Add link", "Añadir enlace")
            }
        }
    }
    var space: Space { store.config.active }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                ZStack(alignment: .bottom) {
                    Landscape(theme: space.theme)
                    LinearGradient(
                        colors: [.black.opacity(0.36), .clear, .black.opacity(0.16)], startPoint: .top,
                        endPoint: .bottom)
                    VStack(spacing: 0) {
                        HStack(spacing: 10) {
                            Image(nsImage: NSApp.applicationIconImage).resizable().frame(
                                width: 40, height: 40)
                            Text("DockDock").font(.system(size: 23, weight: .bold, design: .rounded))
                            if let version = Bundle.main.object(
                                forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                            {
                                Text(version).font(.caption.weight(.semibold)).monospacedDigit()
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(.black.opacity(0.24), in: Capsule())
                                    .accessibilityLabel(tr("Sürüm ", "Version ", "Versión ") + version)
                            }
                            Spacer()
                            Button {
                                store.hidden.toggle()
                            } label: {
                                Label(
                                    store.hidden
                                        ? tr("Paneli göster", "Show dock", "Mostrar Dock")
                                        : tr("Paneli gizle", "Hide dock", "Ocultar Dock"),
                                    systemImage: store.hidden ? "eye" : "eye.slash")
                            }.buttonStyle(.plain).padding(.horizontal, 13).padding(.vertical, 8)
                                .background(.black.opacity(0.25), in: Capsule())
                            Menu {
                                Button(tr("Yeni çalışma alanı…", "New workspace…", "Nuevo espacio…")) {
                                    addSpace()
                                }
                                Button(
                                    tr(
                                        "macOS Dock’undan içe aktar", "Import macOS Dock",
                                        "Importar Dock de macOS")
                                ) {
                                    store.importDock()
                                }
                                Button(tr("DockDock’tan çık", "Quit DockDock", "Salir de DockDock")) {
                                    NSApp.terminate(nil)
                                }
                            } label: {
                                Image(systemName: "ellipsis").frame(width: 34, height: 34).background(
                                    .black.opacity(0.25), in: Circle())
                            }.menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).fixedSize()
                        }.padding(.horizontal, 24).padding(.top, 36)
                        Spacer()
                        DockBar(store: store, limit: proxy.size.width - 56, preview: true)
                            .shadow(color: .black.opacity(0.38), radius: 12, y: 6)
                            .padding(.bottom, 20)
                    }
                }
            }.frame(height: 204)
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(store.config.spaces) { item in
                            Button {
                                store.config.selected = item.id
                            } label: {
                                Label(item.name, systemImage: item.symbol).font(
                                    .system(size: 13, weight: .semibold)
                                )
                                .padding(.horizontal, 15).frame(height: 33)
                                .foregroundStyle(
                                    space.id == item.id ? item.theme.tint : .white.opacity(0.68)
                                )
                                .background(
                                    space.id == item.id ? item.theme.tint.opacity(0.14) : .clear,
                                    in: Capsule())
                            }.buttonStyle(.plain)
                        }
                        Button {
                            addSpace()
                        } label: {
                            Image(systemName: "plus").frame(width: 30, height: 30).background(
                                .white.opacity(0.075), in: Circle())
                        }
                        .buttonStyle(.plain).help(tr("Yeni alan", "New workspace", "Nuevo espacio"))
                    }
                }
                Button {
                    name = space.name
                    symbol = space.symbol
                    dialog = .edit
                } label: {
                    Label(tr("Alanı düzenle", "Edit workspace", "Editar espacio"), systemImage: "pencil")
                }.buttonStyle(.plain).foregroundStyle(.secondary)
                if store.shortcutAvailable {
                    Text(store.config.shortcutOverrides?[1]?.label ?? "⌃⌥W").font(.caption).foregroundStyle(
                        .secondary
                    ).padding(5).background(
                        .white.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
                }
            }.padding(.horizontal, 26).frame(height: 57).background(.white.opacity(0.035))
            Divider()
            HStack(spacing: 22) {
                ForEach(
                    Array(
                        [
                            tr("Uygulamalar", "Apps", "Apps"), tr("Widget’lar", "Widgets", "Widgets"),
                            tr("Temalar", "Themes", "Temas"),
                            tr("Ayarlar", "Settings", "Ajustes"),
                        ].enumerated()), id: \.offset
                ) { i, text in
                    Button {
                        store.page = i
                    } label: {
                        Label(
                            text,
                            systemImage: [
                                "square.grid.2x2", "rectangle.3.group", "paintpalette",
                                "slider.horizontal.3",
                            ][i]
                        )
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(
                            store.page == i ? .white : .white.opacity(0.52)
                        )
                        .frame(height: 54).overlay(alignment: .bottom) {
                            if store.page == i { Capsule().fill(space.theme.tint).frame(height: 2) }
                        }
                    }.buttonStyle(.plain)
                }
                Spacer()
                if store.page == 0 {
                    Menu {
                        Button(
                            tr(
                                "Uygulama, dosya veya klasör…", "App, file or folder…",
                                "App, archivo o carpeta…")
                        ) {
                            store.pickFiles()
                        }
                        Button(tr("Web bağlantısı…", "Web link…", "Enlace web…")) {
                            name = ""
                            address = "https://"
                            dialog = .link
                        }
                        Divider()
                        Button(
                            tr(
                                "macOS Dock’unu yeni alana aktar", "Import macOS Dock as workspace",
                                "Importar el Dock de macOS como espacio")
                        ) {
                            store.importDock()
                        }
                    } label: {
                        Label(tr("Ekle", "Add", "Añadir"), systemImage: "plus")
                    }.fixedSize()
                } else if store.page == 1 {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField(tr("Widget ara", "Search widgets", "Buscar widgets"), text: $search)
                            .textFieldStyle(
                                .plain)
                        if !search.isEmpty {
                            Button {
                                search = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                            }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 10).frame(width: 175, height: 29).background(
                        .white.opacity(0.065), in: Capsule())
                } else if store.page == 2 {
                    Text(space.theme.title).foregroundStyle(space.theme.tint)
                }
            }.overlay(alignment: .bottom) { Divider() }.padding(.horizontal, 28)
            ScrollView {
                Group {
                    switch store.page {
                    case 0: pins
                    case 1: widgets
                    case 2: appearance
                    default: behavior
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28).padding(
                    .vertical, 18)
            }.id(store.page)
        }
        .frame(minWidth: 850, minHeight: 620)
        .ignoresSafeArea()
        .foregroundStyle(.white).tint(Color.iris)
        .background(Color(hex: 0x18181e))
        .preferredColorScheme(.dark)
        .sheet(item: $dialog) { editorSheet($0) }
        .alert(
            tr("Bu alan silinsin mi?", "Delete this workspace?", "¿Eliminar este espacio?"),
            isPresented: $deleting
        ) {
            Button(tr("İptal", "Cancel", "Cancelar"), role: .cancel) {}
            Button(tr("Sil", "Delete", "Eliminar"), role: .destructive) { store.config.removeActive() }
        } message: {
            Text(
                tr(
                    "Dosyalar ve uygulamalar bilgisayarında kalır.",
                    "Your files and apps will remain on your Mac.", "Tus archivos y apps seguirán en el Mac.")
            )
        }
        .alert(
            tr("DockDock uyarısı", "DockDock notice", "Aviso de DockDock"),
            isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })
        ) {
            Button(tr("Tamam", "OK", "Aceptar")) { store.error = nil }
        } message: {
            Text(store.error ?? "")
        }
    }

    private func addSpace() {
        name = ""
        symbol = "star.fill"
        dialog = .add
    }

    private var pins: some View {
        VStack(spacing: 0) {
            Label(
                tr("Simgeleri ve widget’ları üstteki Dock’ta sürükle. Uygulamaların sırasını aşağıdaki oklarla da değiştirebilirsin.",
                   "Drag icons and widgets in the Dock above, or use the arrows below to reorder apps.",
                   "Arrastra iconos y widgets en el Dock superior o usa las flechas para ordenar las apps."),
                systemImage: "arrow.left.and.right")
                .font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            Divider()
            if space.pins.isEmpty {
                ContentUnavailableView(
                    tr("Henüz öğe yok", "No items yet", "Sin elementos"), systemImage: "square.stack",
                    description: Text(
                        tr(
                            "Ekle menüsünü kullan veya dosyaları Dock’a sürükle.",
                            "Use Add or drag files onto the dock.", "Usa Añadir o arrastra archivos al Dock.")
                    ))
            }
            ForEach(Array(space.pins.enumerated()), id: \.element.id) { i, pin in
                HStack(spacing: 12) {
                    Image(nsImage: store.image(pin)).resizable().scaledToFit().frame(
                        width: 32, height: 32)
                    Text(pin.title).fontWeight(.medium).lineLimit(1).help(pin.url.absoluteString)
                    Spacer()
                    Button {
                        store.config.active.move(pin.id, by: -1)
                    } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(i == 0).help(tr("Yukarı taşı", "Move up", "Subir"))
                    Button {
                        store.config.active.move(pin.id, by: 1)
                    } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(i == space.pins.count - 1).help(tr("Aşağı taşı", "Move down", "Bajar"))
                    Divider().frame(height: 15)
                    Button {
                        store.config.active.remove(pin.id.uuidString)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .help(tr("Sabitlemeyi kaldır", "Unpin", "Desfijar"))
                }.buttonStyle(.plain).padding(.horizontal, 14).frame(height: 49)
                if i < space.pins.count - 1 { Divider().padding(.leading, 58) }
            }
        }.background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }

    private var widgets: some View {
        let filtered = Widget.allCases.filter {
            search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)
        }
        return VStack(alignment: .leading, spacing: 12) {
            DockCapacity(store: store)
            PersonalShelf(store: store, search: search)
            if filtered.contains(where: { $0.isAssistant }) {
                Label(
                    tr(
                        "Codex ve Antigravity kartları açık uygulamaların görev adlarını ve kalan kotayı gösterir.",
                        "Codex and Antigravity show task titles and remaining quota while running.",
                        "Codex y Antigravity muestran las tareas y la cuota restante mientras están abiertos."
                    ),
                    systemImage: "sparkles"
                ).font(.callout).foregroundStyle(.secondary)
            }
            if filtered.isEmpty
                && !(space.creations ?? []).contains(where: {
                    $0.title.localizedCaseInsensitiveContains(search)
                        || $0.kind.title.localizedCaseInsensitiveContains(search)
                })
            {
                ContentUnavailableView.search(text: search)
            }
            if !filtered.isEmpty {
                Text(tr("Yerleşik", "Built-in", "Integrados") + " · \(filtered.count)").font(.headline)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 182), spacing: 14)], spacing: 14) {
                ForEach(filtered, id: \.self) { widget in
                    let selected = space.widgets.contains(widget)
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { store.config.active.toggle(widget) }
                    } label: {
                        VStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12).fill(
                                    LinearGradient(
                                        colors: [
                                            widget.accent.opacity(0.27), widget.accent.opacity(0.075),
                                        ],
                                        startPoint: .topLeading, endPoint: .bottomTrailing))
                                Tile(
                                    widget: widget, size: 43, vertical: false, theme: space.theme,
                                    store: store
                                )
                                .background(Surface(theme: space.theme, radius: 12))
                                .environment(\.dockTransparency, space.transparency).shadow(
                                    color: .black.opacity(0.22), radius: 6, y: 4)
                            }.frame(height: 76)
                            HStack {
                                Text(widget.title).font(.system(size: 13, weight: .semibold))
                                Spacer()
                                Image(systemName: selected ? "checkmark.circle.fill" : "plus.circle")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(selected ? space.theme.tint : .white.opacity(0.56))
                            }.padding(.horizontal, 4)
                        }.padding(10).padding(.bottom, 3)
                            .background(Color.panel, in: RoundedRectangle(cornerRadius: 18))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18).strokeBorder(
                                    selected ? space.theme.tint.opacity(0.7) : .white.opacity(0.08))
                            )
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).help(
                        selected
                            ? tr("Panelden çıkar", "Remove from dock", "Quitar del Dock")
                            : tr("Panele ekle", "Add to dock", "Añadir al Dock")
                    )
                }
            }
            Text(
                tr(
                    "Kartlara tıkla. Sırayı değiştirmek için yukarıdaki panelde sürükle.",
                    "Click cards to toggle. Drag items in the dock above to reorder.",
                    "Pulsa las tarjetas para activarlas. Arrastra los elementos del Dock superior para ordenarlos."
                )
            ).font(.callout).foregroundStyle(.secondary)
        }
    }

    private var appearance: some View {
        VStack(alignment: .leading, spacing: 18) {
            if space.theme == .liquidGlass {
                HStack(spacing: 12) {
                    Label(
                        tr("Şeffaflık", "Transparency", "Transparencia"),
                        systemImage: "circle.lefthalf.filled")
                    Slider(value: $store.config.active.transparency, in: 0...1)
                        .accessibilityLabel(tr("Şeffaflık", "Transparency", "Transparencia"))
                    Text(space.transparency, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit().frame(width: 55, alignment: .trailing)
                }.padding(14).background(Color.panel, in: RoundedRectangle(cornerRadius: 12))
            }
            ThemeGallery(store: store)
            ThemeWorkshop(store: store)
            IconOptions(store: store)
            CompanionOptions(store: store)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 154), spacing: 16)], spacing: 16) {
                ForEach(Theme.allCases, id: \.self) { theme in
                    Button {
                        store.config.active.customFinish = nil
                        store.config.active.theme = theme
                    } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            ZStack(alignment: .bottom) {
                                Landscape(theme: theme)
                                HStack(spacing: 3) {
                                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(
                                        width: 25, height: 25)
                                    ForEach(space.pins.prefix(2)) { pin in
                                        PinArtwork(pin: pin, theme: theme, size: 25, store: store).frame(
                                            width: 25, height: 25)
                                    }
                                    Tile(
                                        widget: .clock, size: 25, vertical: false, theme: theme,
                                        store: store)
                                }.padding(5).background(Surface(theme: theme, radius: 10))
                                    .environment(\.dockTransparency, space.transparency)
                                    .overlay(alignment: .top) {
                                        if theme.illustrated {
                                            let h = theme.height(icon: 25)
                                            Canopy(theme: theme, moving: false).frame(height: h).padding(
                                                .horizontal, 3
                                            )
                                            .offset(y: 1 - h)
                                        }
                                    }.padding(.bottom, 10)
                            }.frame(height: 94).clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12).strokeBorder(
                                        theme == space.theme ? theme.tint : .clear, lineWidth: 2))
                            HStack {
                                Text(theme.title).fontWeight(.medium)
                                if theme.illustrated {
                                    Image(systemName: "sparkles").foregroundStyle(theme.tint)
                                }
                                Spacer()
                                if theme == space.theme {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(
                                        theme.tint)
                                }
                            }
                        }
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Text(tr("Simge boyutu", "Icon size", "Tamaño de iconos"))
                Slider(value: $store.config.active.size, in: 32...68, step: 2)
                Text("\(Int(space.size)) pt").monospacedDigit()
            }.padding(16).background(Color.panel, in: RoundedRectangle(cornerRadius: 12))
            Toggle(
                tr("Çöp Sepeti’ni göster", "Show Trash", "Mostrar papelera"),
                isOn: Binding(
                    get: { space.showTrash ?? true }, set: { store.config.active.showTrash = $0 })
            ).toggleStyle(.switch)
            Button(tr("Çalışma alanını sil…", "Delete workspace…", "Eliminar espacio…"), role: .destructive) {
                deleting = true
            }.disabled(
                store.config.spaces.count == 1)
        }
    }

    private var behavior: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(
                tr(
                    "Tüm çalışma alanlarına uygulanır.", "Applies to all workspaces.",
                    "Se aplica a todos los espacios.")
            ).foregroundStyle(
                .secondary)
            SystemDockOptions()
            RecoveryPanel(store: store)
            UpdateOptions()
            IslandSettings(store: store)
            PreviewOptions(store: store)
            PanelChoices(store: store)
            Toggle(
                tr("Asistan kısayolu", "Assistant shortcut", "Atajo del asistente"),
                isOn: Binding(
                    get: { store.config.voiceShortcut == true }, set: { store.config.voiceShortcut = $0 }))
            DokiSettings(doki: store.doki)
            WidgetPreferences(store: store)
            Divider()
            Picker(tr("Ekran", "Display", "Pantalla"), selection: $store.config.displayID) {
                Text(tr("Birincil ekran", "Primary display", "Pantalla principal")).tag(UInt32?.none)
                ForEach(NSScreen.screens, id: \.displayID) { screen in
                    Text(screen.localizedName).tag(screen.displayID)
                }
            }
            DisplayOptions(store: store)
            Picker(tr("Ekran kenarı", "Screen edge", "Borde de pantalla"), selection: $store.config.edge) {
                ForEach(Edge.allCases, id: \.self) { Text($0.title).tag($0) }
            }.pickerStyle(.segmented)
            HStack {
                Text(tr("Kenardan uzaklık", "Edge gap", "Distancia al borde"))
                Slider(value: $store.config.offset, in: 0...80, step: 2)
                Text("\(Int(store.config.offset)) pt").monospacedDigit()
            }
            Toggle(
                tr(
                    "Üzerine gelince simgeleri büyüt", "Magnify icons on hover",
                    "Ampliar iconos al pasar el cursor"),
                isOn: $store.config.magnify
            )
            if store.config.magnify {
                Toggle(
                    tr("Komşu simgeleri de büyüt", "Magnify nearby icons", "Ampliar iconos cercanos"),
                    isOn: $store.config.magnifyNeighbors.defaultTrue)
                HStack {
                    Text(tr("Büyütme", "Magnification", "Ampliación"))
                    Slider(
                        value: Binding(get: { store.config.zoom ?? 1.28 }, set: { store.config.zoom = $0 }),
                        in: 1.05...1.36)
                    Text(store.config.zoom ?? 1.28, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                }
            }
            Toggle(
                tr("Tema hareketleri", "Animate theme scenery", "Animar el paisaje del tema"),
                isOn: Binding(
                    get: { store.config.themeMotion ?? true }, set: { store.config.themeMotion = $0 }))
            LoginOption()
            Toggle(
                tr(
                    "Tam ekranda DockDock’u gizle", "Hide DockDock in full screen",
                    "Ocultar DockDock en pantalla completa"),
                isOn: $store.config.hideFullScreen.defaultTrue)
            ClipboardSwitch(store: store)
            Toggle(
                tr(
                    "Pencere değiştirici kısayolu", "Window switcher shortcut",
                    "Atajo del selector de ventanas"),
                isOn: Binding(
                    get: { store.config.switcherShortcut == true },
                    set: { store.config.switcherShortcut = $0 }))
            if store.config.switcherShortcut == true && store.config.shortcutOverrides?[21] == nil {
                Picker(
                    tr("Pencere değiştirici", "Window switcher", "Selector de ventanas"),
                    selection: Binding(
                        get: { store.config.optionTab == true }, set: { store.config.optionTab = $0 })
                ) {
                    Text("⌃⌥Tab").tag(false)
                    Text("⌥Tab").tag(true)
                }.pickerStyle(.segmented)
            }
            HStack {
                Text(tr("Pencere görünümü", "Window layout", "Diseño de ventanas"))
                LayoutSelector(store: store).frame(width: 415)
            }
            Toggle(
                tr("Açık uygulamaları göster", "Show running apps", "Mostrar apps abiertas"),
                isOn: $store.config.showRunning)
            Picker(tr("Görünürlük", "Visibility", "Visibilidad"), selection: $store.config.visibility) {
                ForEach(VisibilityRule.allCases, id: \.self) { rule in Text(rule.label).tag(rule) }
            }.pickerStyle(.segmented)
            if store.config.visibility != .always {
                Text(
                    tr(
                        "Paneli geri getirmek için imleci seçilen kenarın ortasına götür.",
                        "Move the pointer to the middle of the chosen edge to reveal the dock.",
                        "Mueve el cursor al centro del borde para ver el Dock.")
                )
                .font(.callout).foregroundStyle(.secondary)
            }
            Toggle(
                tr(
                    "Açık uygulamaları dört simgeden sonra grupla", "Group running apps after four icons",
                    "Agrupar apps a partir del quinto icono"),
                isOn: Binding(
                    get: { store.config.compactRunning ?? true },
                    set: { store.config.compactRunning = $0 }))
            WorkspaceKeys(store: store)
            Toggle(
                tr("Dock’ta klavyeyle gezin", "Keyboard navigation", "Navegación por teclado") + "   "
                    + (store.config.shortcutOverrides?[22]?.label ?? "⌃⌥D"),
                isOn: $store.config.keyboardNav.defaultFalse)
            KeyEditor(store: store)
            Toggle(
                tr(
                    "Klasörlere Dock’ta göz at", "Browse folders inside the dock",
                    "Explorar carpetas en el Dock"),
                isOn: $store.config.browseFolders.defaultTrue)
            Toggle(
                tr(
                    "Simgeye tekrar tıklayınca etkin pencereyi küçült",
                    "Click the icon again to minimize the active window",
                    "Volver a pulsar el icono para minimizar la ventana activa"),
                isOn: $store.config.hideFrontOnClick.defaultTrue
            )
            .help(
                tr(
                    "Erişilebilirlik izni yoksa uygulama gizlenir. Simgeye tekrar tıklayarak geri getir.",
                    "Without Accessibility access, the app is hidden. Click again to bring it back.",
                    "Sin acceso a Accesibilidad, se oculta la app. Vuelve a pulsar para mostrarla."))
            if store.config.togglesActiveWindow {
                MinimizePicker(store: store)
            }
            Toggle(
                tr("Simge adlarını göster", "Show icon labels", "Mostrar etiquetas"),
                isOn: $store.config.hoverTitles.defaultTrue)
            AgentSettings(store: store)
            Toggle(
                tr("Başlangıçta ayarları aç", "Open settings on launch", "Abrir ajustes al iniciar"),
                isOn: Binding(
                    get: { store.config.openEditorOnLaunch ?? false },
                    set: { store.config.openEditorOnLaunch = $0 }))
            Divider()
            HStack {
                Text(
                    tr(
                        "macOS Dock’unu göstermek veya gizlemek için ⌥⌘D tuşlarına bas.",
                        "Press ⌥⌘D to show or hide the macOS Dock.",
                        "Pulsa ⌥⌘D para mostrar u ocultar el Dock de macOS."))
                Spacer()
                Button(tr("Masaüstü ve Dock…", "Desktop & Dock…", "Escritorio y Dock…")) {
                    NSWorkspace.shared.open(
                        URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!)
                }
            }
            Text("DockDock " + BuildInfo.version + "   ·   GPLv3").font(.caption).foregroundStyle(.secondary)
            if !store.shortcutAvailable {
                Text(
                    tr(
                        "Çalışma alanı kısayolu kullanılamıyor.", "Workspace shortcut unavailable.",
                        "Atajo de espacio no disponible."))
            }
        }.toggleStyle(.switch).padding(16).background(
            Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }

    private func editorSheet(_ mode: Dialog) -> some View {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 18) {
            Text(mode.title).font(.title2.bold())
            TextField(
                mode == .link
                    ? tr("Ad (isteğe bağlı)", "Name (optional)", "Nombre (opcional)")
                    : tr("Ad", "Name", "Nombre"),
                text: $name)
            if mode == .link {
                TextField("https://example.org", text: $address)
            } else {
                HStack(spacing: 10) {
                    ForEach(
                        [
                            "sun.max.fill", "briefcase.fill", "chevron.left.forwardslash.chevron.right",
                            "star.fill",
                            "moon.fill", "heart.fill", "paintpalette.fill", "music.note",
                        ], id: \.self
                    ) { icon in
                        Button {
                            symbol = icon
                        } label: {
                            Image(systemName: icon).frame(width: 32, height: 32)
                                .background(
                                    symbol == icon ? Color.iris.opacity(0.4) : Color.panel,
                                    in: RoundedRectangle(cornerRadius: 9))
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Spacer()
                Button(tr("İptal", "Cancel", "Cancelar")) { dialog = nil }.keyboardShortcut(.cancelAction)
                Button(tr("Kaydet", "Save", "Guardar")) {
                    switch mode {
                    case .link:
                        if let pin = Pin.web(address, title: name) { store.config.active.add(pin) }
                    case .add:
                        var new = Space(name: trimmed, symbol: symbol, theme: .frost)
                        new.includeAssistantWidgets()
                        store.config.spaces.append(new)
                        store.config.selected = new.id
                        store.page = 0
                    case .edit:
                        store.config.active.name = trimmed
                        store.config.active.symbol = symbol
                    }
                    dialog = nil
                }.keyboardShortcut(.defaultAction).disabled(
                    mode == .link ? Pin.web(address) == nil : trimmed.isEmpty)
            }
        }.padding(24).frame(width: 400).textFieldStyle(.roundedBorder)
    }
}
