import SwiftUI

struct IslandSettings: View {
    @ObservedObject var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("DockDock Island", systemImage: "capsule.tophalf.filled").font(.headline)
                Spacer()
                Button(tr("Çentiği aç", "Open Island", "Abrir isla")) { store.openIsland?() }
                    .disabled(store.config.islandEnabled == false)
                Toggle("DockDock Island", isOn: $store.config.islandEnabled.defaultTrue).labelsHidden()
                    .toggleStyle(.switch)
            }
            if store.config.islandEnabled != false {
                Toggle(
                    tr(
                        "Yalnızca menü çubuğunda göster", "Show in menu bar only", "Solo en la barra de menús"
                    ), isOn: $store.config.islandMinimized.defaultFalse)
                Toggle(
                    tr(
                        "Canlı bilgileri 15 saniyede bir değiştir", "Rotate activities every 15 seconds",
                        "Alternar cada 15 segundos"), isOn: $store.config.islandRotate.defaultTrue)
                Toggle(
                    tr(
                        "Görevleri ve çalan parçayı çentiğin altında göster",
                        "Show live tasks and music below the notch", "Mostrar tareas y música bajo la muesca"),
                    isOn: $store.config.islandLive.defaultTrue)
                IslandOrder(store: store)
                SignalOptions()
                Text(
                    tr(
                        "Çentiğe tıkla veya üzerine dosya bırak. Çentiksiz ekranda menü çubuğundaki DockDock simgesini kullan.",
                        "Click the notch or drop files on it. On displays without a notch, use the DockDock menu bar icon.",
                        "Pulsa la muesca o suelta archivos encima. En pantallas sin muesca, usa el icono de DockDock en la barra de menús."
                    )
                )
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Toggle(
                    tr(
                        "İmleci çentikte bekletince tam paneli aç", "Open full panel on hover",
                        "Abrir el panel al pasar el cursor"),
                    isOn: $store.config.islandHover.defaultFalse)
                Toggle(
                    tr(
                        "Görev ve odak bildirimlerini çentikte göster",
                        "Show task and focus updates in the Island",
                        "Mostrar avisos de tareas y concentración"),
                    isOn: $store.config.islandNotices.defaultTrue)
                Toggle(
                    tr(
                        "Çentikte görev adlarını gizle", "Hide task names in the Island",
                        "Ocultar nombres de tareas en la isla"),
                    isOn: $store.config.islandPrivate.defaultFalse)
            }
        }.padding(14).background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
    }
}

// Animate only the mask. The tab row and all editors always lay out at their final size.
struct IslandContour: Shape {
    let camera: Bool
    var size: CGSize
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(size.width, size.height) }
        set { size = CGSize(width: newValue.first, height: newValue.second) }
    }
    func path(in rect: CGRect) -> Path {
        let w = size.width
        let h = size.height
        let origin = CGPoint(x: rect.midX - w / 2, y: rect.minY)
        guard camera else {
            return RoundedRectangle(cornerRadius: 24, style: .continuous)
                .path(in: CGRect(origin: origin, size: size))
        }
        let lip = min(14, max(8, h * 0.08))
        let r = min(32, h * 0.40)
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: lip, y: lip), control: CGPoint(x: lip, y: 0))
        p.addLine(to: CGPoint(x: lip, y: h - r))
        p.addCurve(
            to: CGPoint(x: lip + r, y: h), control1: CGPoint(x: lip, y: h - r * 0.31),
            control2: CGPoint(x: lip + r * 0.31, y: h))
        p.addLine(to: CGPoint(x: w - r - lip, y: h))
        p.addCurve(
            to: CGPoint(x: w - lip, y: h - r), control1: CGPoint(x: w - lip - r * 0.31, y: h),
            control2: CGPoint(x: w - lip, y: h - r * 0.31))
        p.addLine(to: CGPoint(x: w - lip, y: lip))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - lip, y: 0))
        p.closeSubpath()
        return p.offsetBy(dx: origin.x, dy: origin.y)
    }
}

struct IslandSurface: View {
    @ObservedObject var store: Store
    @ObservedObject var state: IslandState
    @ObservedObject private var monitor: AssistantMonitor
    @ObservedObject private var media: MusicSession
    let layout: IslandGeometry
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var targeted = false
    @State private var hovered = false
    @State private var hoveredPage: IslandPage?
    @Namespace private var selection
    init(store: Store, state: IslandState, layout: IslandGeometry) {
        self.store = store
        self.state = state
        self.layout = layout
        monitor = store.assistantMonitor
        media = store.media
    }
    private var count: Int { IslandPage.taskCount(monitor.reports) }
    private var lines: [IslandTaskLine] {
        guard state.showingTask else { return [] }
        return IslandTaskLine.columns(
            monitor.reports, completions: state.completions,
            index: state.taskIndex, hidden: store.config.islandPrivate == true)
    }
    private var files: Int { store.config.active.shelf?.count ?? 0 }
    private var tint: Color {
        if targeted { return IslandPage.shelf.tint }
        if case .notice = state.mode { return .mint }
        return state.page.tint
    }
    var body: some View {
        let size = layout.frame(state.mode).size
        let shape = IslandContour(camera: layout.hasCamera, size: size)
        let full = layout.frame(.open).size
        let columns = lines
        let split = state.split && columns.count == 2
        let second = split ? columns[1] : nil
        GeometryReader { bounds in
            ZStack(alignment: .top) {
                if state.mode.voiceActive {
                    IslandTaskGlass(shape: shape, tint: .cyan, trailingTint: Color(hex: 0xa974ff))
                        .frame(width: size.width, height: size.height).allowsHitTesting(false)
                } else if state.mode == .signal, let item = state.signal {
                    IslandTaskGlass(shape: shape, tint: item.tint, trailingTint: item.tint).frame(
                        width: size.width, height: size.height
                    ).allowsHitTesting(false)
                } else if let task = columns.first {
                    IslandTaskGlass(
                        shape: shape, tint: task.outcome?.tint ?? task.agent.accent,
                        trailingTint: second?.outcome?.tint ?? second?.agent.accent
                    )
                    .frame(width: size.width, height: size.height)
                    .allowsHitTesting(false)
                } else {
                    Color.black
                }
                if state.mode.voiceActive {
                    DokiView(doki: store.doki, layout: layout)
                        .frame(width: size.width, height: size.height, alignment: .top)
                        .transition(.opacity.combined(with: .offset(y: reduced ? 0 : -8)))
                } else if state.mode == .signal, let item = state.signal {
                    Button {
                        if let target = item.target { store.showCard?(target) } else { state.open?(nil) }
                    } label: {
                        SignalStrip(item: item, layout: layout).frame(
                            width: size.width, height: size.height, alignment: .top
                        ).contentShape(Rectangle())
                    }
                    .transition(.opacity.combined(with: .offset(y: reduced ? 0 : -6)))
                } else if !state.mode.expanded {
                    VStack(spacing: 0) {
                        if split {
                            SplitTaskStrip(
                                lines: columns, reports: monitor.reports, layout: layout,
                                open: { state.openAgent?($0) }
                            )
                            .frame(width: size.width).transition(.opacity)
                        } else if let task = columns.first {
                            IslandTaskStrip(
                                task: task, layout: layout,
                                quota: monitor.reports[task.agent]?.islandQuota(at: .now),
                                index: state.taskIndex < count ? state.taskIndex : 0,
                                count: count, open: { state.open?(.tasks) }
                            )
                            .frame(width: size.width)
                            .transition(.opacity.combined(with: .offset(y: reduced ? 0 : -7)))
                        } else {
                            compact.frame(width: size.width, height: layout.band)
                        }
                        if case .live(let rows) = state.mode {
                            if rows.hasMusic, media.playing {
                                IslandMusicGlance(media: media, open: { state.open?($0) })
                                    .frame(width: size.width).padding(.top, rows == .music ? 3 : 0)
                                    .transition(.opacity)
                            }
                        } else {
                            Button {
                                state.open?(nil)
                            } label: {
                                Capsule().fill(.white.opacity(hovered ? 0.88 : 0.43))
                                    .frame(width: hovered ? 54 : 38, height: 4)
                                    .frame(width: size.width - 42, height: size.height - layout.band)
                                    .contentShape(Rectangle())
                            }.accessibilityLabel(tr("Çentiği aç", "Open Island", "Abrir isla"))
                        }
                    }.transition(.opacity)
                } else {
                    VStack(spacing: 0) {
                        header
                        switch state.mode {
                        case .notice(let widget): notice(widget)
                        case .open:
                            tabs
                            Group {
                                switch state.page {
                                case .tasks:
                                    IslandTasks(
                                        store: store, monitor: monitor, close: { state.close?() },
                                        selected: $state.agentDetail)
                                case .focus:
                                    VStack(spacing: 12) {
                                        IslandFocus(store: store)
                                        SprintOptions(store: store)
                                    }
                                case .calendar: IslandAgenda(agenda: store.agenda, book: store.reminders)
                                case .todo: IslandTodo(library: store.islandLibrary, book: store.reminders)
                                case .notes, .snippets:
                                    IslandWriting(
                                        library: store.islandLibrary, store: store,
                                        kind: state.page == .notes ? .note : .snippet)
                                case .markets: IslandMarkets(feeds: store.islandFeeds)
                                case .music: IslandMusic(media: media)
                                case .shelf: IslandFiles(store: store, close: { state.close?() })
                                }
                            }.id(state.page).transition(.opacity).padding(.horizontal, 26)
                                .frame(height: 264)
                        case .idle, .compact, .live, .voice, .signal: EmptyView()
                        }
                    }
                    .frame(width: full.width, height: full.height, alignment: .top)
                    .background {
                        LinearGradient(
                            colors: [.black, Color(hex: 0x101115)], startPoint: .top, endPoint: .bottom
                        )
                        .overlay {
                            RadialGradient(
                                colors: [tint.opacity(0.13), .clear], center: .bottomLeading,
                                startRadius: 0, endRadius: 360)
                        }.padding(.top, layout.band)
                    }
                    .transition(
                        .asymmetric(
                            insertion: .opacity.combined(with: .offset(y: reduced ? 0 : -9)),
                            removal: .opacity))
                }
            }
            .frame(width: full.width, height: full.height, alignment: .top)
            .clipShape(shape)
            .overlay {
                shape.stroke(
                    LinearGradient(
                        colors: [Color.clear, targeted ? Color.cyan : .white.opacity(hovered ? 0.24 : 0.12)],
                        startPoint: .top, endPoint: .bottom),
                    lineWidth: targeted ? 3 : 1
                ).allowsHitTesting(false)
            }
            .contentShape(shape)
            .position(x: bounds.size.width / 2, y: full.height / 2)
        }
        .foregroundStyle(.white).buttonStyle(.plain).environment(\.colorScheme, .dark)
        .onChange(of: state.mode) { _, mode in
            if mode != .open { hoveredPage = nil }
        }
        .onHover { inside in
            withAnimation(reduced ? nil : .easeOut(duration: 0.14)) { hovered = inside }
            state.hover?(inside)
        }
        .dropDestination(for: URL.self) { items, _ in
            state.dropped?(items) ?? false
        } isTargeted: {
            targeted = $0
        }
    }

    private var compact: some View {
        HStack(spacing: 0) {
            Button {
                state.open?(state.leftPage(count: count))
            } label: {
                HStack(spacing: 5) {
                    if targeted {
                        Image(systemName: "tray.and.arrow.down.fill").foregroundStyle(IslandPage.shelf.tint)
                    } else if let live = state.current,
                        live.page == .tasks || (live.page == .focus && count > 0)
                    {
                        Image(systemName: "square.stack.3d.up.fill").foregroundStyle(IslandPage.tasks.tint)
                        Text(String(count)).monospacedDigit()
                    } else if let live = state.current {
                        if [.calendar, .music, .focus].contains(live.page) {
                            Image(systemName: live.page.symbol).foregroundStyle(live.page.tint)
                        } else {
                            Text(live.left).foregroundStyle(live.page.tint).lineLimit(1).minimumScaleFactor(
                                0.66
                            )
                            .frame(width: 50)
                        }
                    } else {
                        Image(systemName: count > 0 ? "square.stack.3d.up.fill" : "square.grid.2x2.fill")
                            .foregroundStyle(IslandPage.tasks.tint)
                        if count > 0 { Text(String(count)).monospacedDigit() }
                    }
                }.frame(maxWidth: .infinity, minHeight: layout.band).padding(.leading, 8).contentShape(
                    Rectangle())
            }.accessibilityLabel("DockDock Island")
            Button {
                state.open?(nil)
            } label: {
                Color.black.frame(width: layout.cutout, height: layout.band).contentShape(Rectangle())
            }.accessibilityLabel((state.current?.page ?? state.page).title)
            Button {
                state.open?(state.rightPage(focusing: store.focus.inProgress, playing: media.playing))
            } label: {
                Group {
                    if targeted {
                        Image(systemName: "plus.circle.fill").foregroundStyle(IslandPage.shelf.tint)
                    } else if let live = state.current {
                        Text(live.right).foregroundStyle(live.page.tint).lineLimit(1).monospacedDigit()
                            .minimumScaleFactor(0.65).frame(width: 50)
                            .contentTransition(reduced ? .identity : .numericText(countsDown: true))
                            .animation(reduced ? nil : .easeOut(duration: 0.18), value: live.right)
                    } else if store.focus.inProgress {
                        TimelineView(.periodic(from: .now, by: 1)) { time in
                            Text(store.focus.text(at: time.date)).font(
                                .system(size: 12, weight: .semibold, design: .rounded)
                            )
                            .monospacedDigit().foregroundStyle(IslandPage.focus.tint)
                        }
                    } else if media.playing {
                        Image(systemName: "waveform").foregroundStyle(IslandPage.music.tint)
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "tray.fill").foregroundStyle(IslandPage.shelf.tint)
                            if files > 0 { Text(files > 99 ? "99+" : String(files)) }
                        }
                    }
                }.frame(maxWidth: .infinity, minHeight: layout.band).padding(.trailing, 8).contentShape(
                    Rectangle())
            }.accessibilityLabel(
                state.current?.page.title
                    ?? (store.focus.inProgress
                        ? IslandPage.focus.title
                        : media.playing ? IslandPage.music.title : IslandPage.shelf.title))
        }.font(.system(size: 13, weight: .semibold, design: .rounded))
    }

    private var header: some View {
        HStack(spacing: 0) {
            HStack(spacing: 7) {
                if state.mode == .open {
                    Image(systemName: state.page.symbol).foregroundStyle(tint)
                    Text(state.page.title).font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.8)
                    if state.page == .tasks && count > 0 {
                        Text(String(count)).font(.caption.bold()).foregroundStyle(tint)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(tint.opacity(0.17), in: Capsule())
                    }
                } else {
                    Image(systemName: "square.grid.2x2.fill").foregroundStyle(tint)
                    Text("DockDock").font(.system(size: 13, weight: .bold, design: .rounded))
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle()).onTapGesture { state.close?() }
            Button {
                state.close?()
            } label: {
                Color.black.frame(width: layout.cutout + 8).contentShape(Rectangle())
            }.accessibilityLabel(tr("Kapat", "Close", "Cerrar"))
            HStack(spacing: 12) {
                if state.mode == .open {
                    Button {
                        state.pinned.toggle()
                    } label: {
                        Image(systemName: state.pinned ? "pin.fill" : "pin").foregroundStyle(
                            state.pinned ? Color.orange : .white
                        ).frame(width: 24, height: 24)
                    }.help(tr("Açık tut", "Pin open", "Mantener abierto"))
                    if layout.hasCamera {
                        Button {
                            state.close?()
                            store.config.islandMinimized = true
                        } label: {
                            Image(systemName: "arrow.down.right.and.arrow.up.left").frame(
                                width: 24, height: 24)
                        }.help(tr("Menüye küçült", "Minimize to menu", "Minimizar al menú"))
                    }
                }
                Button {
                    state.close?()
                    store.page = 3
                    store.openSettings?()
                } label: {
                    Image(systemName: "gearshape.fill").frame(width: 24, height: 24).foregroundStyle(
                        .white.opacity(0.62))
                }.accessibilityLabel(tr("Ayarlar", "Settings", "Ajustes"))
                Button {
                    state.close?()
                } label: {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                        .frame(width: 22, height: 22).background(.white.opacity(0.14), in: Circle())
                }.accessibilityLabel(tr("Kapat", "Close", "Cerrar"))
            }.frame(maxWidth: .infinity, alignment: .trailing)
        }.padding(.horizontal, 26).frame(height: layout.band)
    }

    private var tabs: some View {
        HStack(spacing: 4) {
            ForEach(IslandPage.ordered(store.config.islandOrder), id: \.self) { page in
                let chosen = page == state.page
                let over = hoveredPage == page
                Button {
                    withAnimation(reduced ? nil : .easeOut(duration: 0.18)) {
                        state.page = page
                    }
                } label: {
                    Image(systemName: page.symbol)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(chosen ? .black : over ? .white : .white.opacity(0.64))
                        .frame(maxWidth: .infinity).frame(height: 34)
                        .background {
                            if chosen {
                                Capsule().fill(page.tint.gradient)
                                    .matchedGeometryEffect(id: "tab", in: selection)
                            } else if over {
                                Capsule().fill(.white.opacity(0.11))
                            }
                        }
                        .contentShape(Rectangle())
                }
                .onHover { inside in
                    if inside { hoveredPage = page } else if hoveredPage == page { hoveredPage = nil }
                }
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityLabel(page.title).help(page.title)
            }
        }
        .padding(4).background(.white.opacity(0.07), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.055)))
        .padding(.horizontal, 26).frame(height: 48)
    }

    private func notice(_ widget: Widget) -> some View {
        let finish = monitor.reports[widget]?.lastFinish
        let accent = finish?.outcome.tint ?? Color.mint
        return Button {
            state.open?(widget == .focus ? .focus : .tasks)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: finish?.outcome.symbol ?? "checkmark.circle.fill").foregroundStyle(accent)
                    .font(.title2)
                Text(widget.title).fontWeight(.semibold)
                Text(
                    widget == .focus
                        ? (store.focus.plan != nil
                            ? store.focus.status : tr("Süre doldu", "Time’s up", "Tiempo agotado"))
                        : finish?.summary(hidden: store.config.islandPrivate == true)
                            ?? tr("Görev sona erdi", "Task ended", "Tarea finalizada")
                ).lineLimit(1)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.padding(.horizontal, 15).frame(height: 42).background(accent.opacity(0.10), in: Capsule())
        }.padding(.horizontal, 23)
    }
}

private struct IslandTasks: View {
    @ObservedObject var store: Store
    @ObservedObject var monitor: AssistantMonitor
    let close: () -> Void
    @Binding var selected: Widget?
    var body: some View {
        VStack(spacing: 6) {
            if let selected, let report = monitor.reports[selected] {
                HStack {
                    Button {
                        self.selected = nil
                    } label: {
                        Label(selected.title, systemImage: "chevron.left").font(.headline)
                    }
                    Spacer()
                    Button {
                        monitor.refresh(selected)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel(tr("Yenile", "Refresh", "Actualizar"))
                    if selected == .claude {
                        Button {
                            close()
                            store.page = 3
                            store.openSettings?()
                        } label: {
                            Image(systemName: "gearshape").frame(width: 25, height: 25)
                        }.accessibilityLabel(
                            tr("Bağlantı ayarları", "Connection settings", "Ajustes de conexión"))
                    }
                    if let app = store.assistant(selected) {
                        Button {
                            close()
                            store.open(.file(app.url))
                        } label: {
                            Label(
                                tr("Öne getir", "Bring to front", "Traer al frente"),
                                systemImage: "arrow.up.right"
                            )
                            .font(.caption.bold()).padding(8).background(.white.opacity(0.09), in: Capsule())
                        }
                    }
                }.frame(height: 32)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if let tasks = report.tasks, !tasks.isEmpty, store.config.islandPrivate != true {
                            ForEach(tasks.indices, id: \.self) { i in
                                Label(tasks[i], systemImage: "circle.fill").lineLimit(2).font(.callout)
                            }
                        } else {
                            Text(summary(selected, report)).foregroundStyle(.secondary)
                        }
                        if let finish = report.lastFinish, report.tasks?.isEmpty == false {
                            Label(
                                finish.summary(hidden: store.config.islandPrivate == true),
                                systemImage: finish.outcome.symbol
                            )
                            .foregroundStyle(finish.outcome.tint).lineLimit(1).font(.caption)
                        }
                        Divider()
                        if report.limits.isEmpty {
                            Text(
                                tr(
                                    "Güncel kota verisi yok", "No recent quota data",
                                    "Sin datos recientes de cuota")
                            ).foregroundStyle(.secondary)
                        }
                        ForEach(report.limits.indices, id: \.self) { i in
                            let limit = report.limits[i]
                            HStack {
                                Text(limit.group).lineLimit(1)
                                Text(limit.period).foregroundStyle(.secondary)
                                Spacer()
                                if let reset = limit.reset {
                                    Text(reset, style: .relative).foregroundStyle(.secondary)
                                }
                                Text(limit.percent).monospacedDigit().fontWeight(.bold).foregroundStyle(
                                    limit.remaining < 15 ? Color.orange : .mint)
                            }.font(.callout)
                        }
                        if report.stale(at: .now) {
                            Label(
                                tr(
                                    "Kota verisi 15 dakikadan eski", "Quota is over 15 minutes old",
                                    "Cuota de hace más de 15 minutos"),
                                systemImage: "clock.badge.exclamationmark"
                            ).foregroundStyle(.orange).font(.caption)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack {
                    Text(tr("Uygulama ve son görev", "App and latest task", "App y última tarea"))
                    Spacer()
                    Text(tr("Kalan kota", "Quota left", "Cuota restante")).padding(.trailing, 22)
                }.font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                    .padding(.horizontal, 13).frame(height: 24)
                ForEach(IslandPage.agents, id: \.self) { agent in
                    let report = monitor.reports[agent]
                    let count = report?.tasks?.count ?? 0
                    Button {
                        if agent == .claude && report != nil && report?.tasks == nil {
                            close()
                            store.page = 3
                            store.openSettings?()
                        } else if report != nil {
                            selected = agent
                        } else if !store.config.active.widgets.contains(agent) {
                            store.config.active.widgets.append(agent)
                            if agent == .claude {
                                close()
                                store.page = 3
                                store.openSettings?()
                            }
                        } else if agent == .claude {
                            close()
                            store.page = 3
                            store.openSettings?()
                        } else if let url = application(agent) {
                            close()
                            store.open(.file(url))
                        }
                    } label: {
                        HStack(spacing: 11) {
                            Image(systemName: agent.symbol).font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(agent.accent).frame(width: 34, height: 34)
                                .background(
                                    agent.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 11))
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 7) {
                                    Text(agent.title).font(.system(size: 13, weight: .semibold))
                                    if count > 0 {
                                        Text("\(count)").font(.caption2.bold()).foregroundStyle(.mint)
                                            .padding(.horizontal, 5).background(
                                                .mint.opacity(0.13), in: Capsule())
                                    }
                                }
                                Text(summary(agent, report)).font(.system(size: 11.5)).foregroundStyle(
                                    .white.opacity(0.63)
                                ).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            if let limit = report?.primary ?? report?.limits.first {
                                if report?.stale(at: .now) == true {
                                    Image(systemName: "clock.badge.exclamationmark").foregroundStyle(.orange)
                                }
                                VStack(spacing: 5) {
                                    HStack {
                                        Text(limit.period).foregroundStyle(.secondary)
                                        Spacer()
                                        Text(limit.percent).monospacedDigit().bold()
                                    }.font(.caption)
                                    GeometryReader { proxy in
                                        Capsule().fill(.white.opacity(0.12)).overlay(alignment: .leading) {
                                            Capsule().fill(limit.remaining < 15 ? Color.orange : Color.mint)
                                                .frame(
                                                    width: proxy.size.width * Double(limit.remaining) / 100)
                                        }
                                    }.frame(height: 4)
                                }.frame(width: 100)
                            }
                            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(
                                .tertiary)
                        }.padding(.horizontal, 13).frame(height: 66)
                            .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.045)))
                            .contentShape(Rectangle())
                    }.disabled(
                        report == nil && store.config.active.widgets.contains(agent) && agent != .claude
                            && application(agent) == nil)
                }
            }
        }
    }
    private func application(_ agent: Widget) -> URL? {
        guard agent == .codex || agent == .antigravity else { return nil }
        return store.assistant(agent)?.url
            ?? NSWorkspace.shared.urlForApplication(
                withBundleIdentifier: agent == .codex ? "com.openai.codex" : "com.google.antigravity")
    }
    private func summary(_ agent: Widget, _ report: AssistantReport?) -> String {
        guard let report else {
            if !store.config.active.widgets.contains(agent) {
                return tr("Widget’ı ekle", "Add widget", "Añadir widget")
            }
            if agent == .claude {
                return tr("Bağlantı ayarları", "Connection settings", "Ajustes de conexión")
            }
            if store.assistant(agent) != nil { return tr("Yükleniyor", "Loading", "Cargando") }
            return application(agent) == nil
                ? tr("Uygulama bulunamadı", "App not found", "App no encontrada")
                : tr("Uygulamayı aç", "Open app", "Abrir app")
        }
        guard let tasks = report.tasks else {
            return agent == .claude
                ? tr("Bağlantı ayarları", "Connection settings", "Ajustes de conexión")
                : tr("Görev verisi yok", "Tasks unavailable", "Tareas no disponibles")
        }
        if let first = tasks.first {
            return store.config.islandPrivate == true
                ? tr("\(tasks.count) aktif görev", "\(tasks.count) active", "\(tasks.count) en curso")
                : first
        }
        if let finish = report.lastFinish {
            return finish.summary(hidden: store.config.islandPrivate == true)
        }
        return tr("Aktif görev yok", "No active tasks", "Sin tareas activas")
    }
}

private struct IslandFocus: View {
    @ObservedObject var store: Store
    private var tint: Color { IslandPage.focus.tint }
    var body: some View {
        let timer = store.focus
        HStack(spacing: 27) {
            TimelineView(.periodic(from: .now, by: 1)) { tick in
                ZStack {
                    Circle().stroke(.white.opacity(0.1), lineWidth: 7)
                    Circle().trim(from: 0, to: timer.fraction(at: tick.date))
                        .stroke(
                            AngularGradient(colors: [tint, Color(hex: 0xff855c), tint], center: .center),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 5) {
                        Text(timer.text(at: tick.date)).font(
                            .system(size: 29, weight: .semibold, design: .rounded)
                        ).monospacedDigit()
                        Text(timer.status).font(.caption).foregroundStyle(tint)
                    }
                }.frame(width: 128, height: 128)
            }
            VStack(spacing: 13) {
                HStack(spacing: 4) {
                    ForEach(FocusTimer.presets, id: \.self) { mins in
                        Button {
                            store.focus = FocusTimer(minutes: mins)
                        } label: {
                            Text("\(mins)" + tr(" dk", "m", " min")).font(.caption.bold())
                                .foregroundStyle(
                                    timer.duration == Double(mins * 60) ? tint : .white.opacity(0.7)
                                )
                                .frame(maxWidth: .infinity).frame(height: 31)
                                .background(.white.opacity(0.07), in: Capsule())
                        }.disabled(timer.inProgress)
                    }
                }
                HStack(spacing: 8) {
                    Button {
                        store.toggleFocus()
                    } label: {
                        Label(timer.action, systemImage: timer.end == nil ? "play.fill" : "pause.fill")
                            .font(.headline).foregroundStyle(.black).frame(maxWidth: .infinity)
                            .frame(height: 40).background(tint, in: Capsule())
                    }
                    Button {
                        store.focus = timer.resetTimer
                    } label: {
                        Image(systemName: "arrow.counterclockwise").frame(width: 40, height: 40).background(
                            .white.opacity(0.1), in: Circle())
                    }.disabled(!timer.inProgress && !timer.finished).accessibilityLabel(
                        tr("Sıfırla", "Reset", "Reiniciar"))
                }
            }
        }.padding(.horizontal, 12)
    }
}

private struct IslandMusic: View {
    @ObservedObject var media: MusicSession
    var body: some View {
        HStack(spacing: 20) {
            ZStack {
                Circle().fill(
                    AngularGradient(
                        colors: [.black, .white.opacity(0.19), .black, .white.opacity(0.17), .black],
                        center: .center))
                ForEach(0..<9, id: \.self) { i in
                    Circle().stroke(.white.opacity(0.08), lineWidth: 0.8).padding(CGFloat(i * 4))
                }
                Circle().fill(IslandPage.music.tint.gradient).frame(width: 47, height: 47)
                Image(systemName: "music.note").foregroundStyle(.black).font(.title3.bold())
            }.frame(width: 118, height: 118).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                if let player = media.player {
                    HStack {
                        Text(player.rawValue).font(.caption.bold()).foregroundStyle(IslandPage.music.tint)
                        Spacer()
                        Button(tr("Bağlantıyı kes", "Disconnect", "Desconectar")) { media.connect(nil) }.font(
                            .caption
                        ).foregroundStyle(.secondary)
                    }
                    Text(media.title.isEmpty ? player.rawValue : media.title).font(.headline).lineLimit(1)
                    Text(media.message.isEmpty ? media.artist : media.message).font(.callout).foregroundStyle(
                        .secondary
                    ).lineLimit(2)
                    IslandSeek(media: media)
                    HStack(spacing: 20) {
                        Button {
                            media.update(.previous)
                        } label: {
                            Image(systemName: "backward.fill").font(.title3)
                        }
                        .accessibilityLabel(tr("Önceki", "Previous", "Anterior"))
                        Button {
                            media.update(.toggle)
                        } label: {
                            Image(systemName: media.playing ? "pause.fill" : "play.fill").foregroundStyle(
                                .black
                            )
                            .frame(width: 40, height: 40).background(IslandPage.music.tint, in: Circle())
                        }.accessibilityLabel(tr("Çal veya duraklat", "Play or pause", "Reproducir o pausar"))
                        Button {
                            media.update(.next)
                        } label: {
                            Image(systemName: "forward.fill").font(.title3)
                        }
                        .accessibilityLabel(tr("Sonraki", "Next", "Siguiente"))
                    }
                } else {
                    Text(tr("Oynatıcı seç", "Choose player", "Elige un reproductor")).font(.headline)
                    Text(
                        tr(
                            "Önce oynatıcıyı aç. macOS Otomasyon izni isteyebilir.",
                            "Open the player first. macOS may ask for Automation access.",
                            "Abre el reproductor. macOS puede solicitar permiso de Automatización.")
                    ).font(.callout).foregroundStyle(.secondary)
                    HStack {
                        ForEach(MusicSession.Player.allCases, id: \.self) { player in
                            Button {
                                media.connect(player)
                            } label: {
                                Text(player.rawValue).fontWeight(.semibold).frame(maxWidth: .infinity).frame(
                                    height: 34
                                )
                                .background(.white.opacity(0.1), in: Capsule())
                            }
                        }
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 10)
    }
}

private struct IslandFiles: View {
    @ObservedObject var store: Store
    let close: () -> Void
    var body: some View {
        let files = store.config.active.shelf ?? []
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "tray.fill").foregroundStyle(IslandPage.shelf.tint)
                Text(store.config.active.name).fontWeight(.semibold).lineLimit(1)
                Text("· \(files.count)").foregroundStyle(.secondary)
                Spacer()
                Button {
                    close()
                    store.showCard?(.shelf)
                } label: {
                    Label(tr("Tüm raf", "Full shelf", "Ver bandeja"), systemImage: "arrow.up.right")
                        .font(.caption.bold()).padding(7).background(.white.opacity(0.1), in: Capsule())
                }
            }
            if files.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "arrow.down.doc.fill").font(.title).foregroundStyle(
                        IslandPage.shelf.tint)
                    Text(tr("Dosya veya klasör bırak", "Drop files or folders", "Suelta archivos o carpetas"))
                        .font(.headline)
                    Text(
                        tr(
                            "Dosyalar konumlarında kalır.", "Files stay in their original location.",
                            "Los archivos permanecen en su ubicación.")
                    ).font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16).strokeBorder(
                            .white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [6, 4])))
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(files, id: \.self) { file in
                            ShelfRow(
                                file: file,
                                open: {
                                    close()
                                    store.open(.file(file))
                                }, remove: { store.config.active.removeFromShelf(file) })
                        }
                    }
                }
            }
        }.padding(.vertical, 5)
    }
}
