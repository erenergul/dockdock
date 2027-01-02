import SwiftUI

extension Widget {
    var ratio: Double {
        switch self {
        case .claude: 3.65
        case .audio, .folders, .reminders: 2.85
        case .codex: 3.35
        case .antigravity: 3.55
        case .tool, .custom, .music, .date, .developers: 2.95
        case .clock, .focus, .downloads, .note, .color, .disk: 2.05
        case .water, .quick, .shelf: 2.55
        case .weather, .network, .clipboard, .windows: 2.05
        case .cpu: 2.55
        case .rings: 1.12
        case .memory, .battery: 1.85
        }
    }
    var accent: Color {
        switch self {
        case .tool(let tool): tool.tint
        case .claude: Color(hex: 0xff996e)
        case .reminders: Color(hex: 0x72dfa0)
        case .audio: Color(hex: 0xe6abff)
        case .folders: Color(hex: 0x7dcfff)
        case .codex: Color(hex: 0x74c6ff)
        case .antigravity: Color(hex: 0xb29aff)
        case .date, .music: Color(hex: 0xff777d)
        case .clock, .quick, .downloads, .shelf: Color(hex: 0x83b5ff)
        case .focus, .note: Color(hex: 0xffc361)
        case .water, .weather: Color(hex: 0x66cefc)
        case .developers, .cpu, .network, .rings, .battery, .memory: Color(hex: 0x5bdeb1)
        default: Color(hex: 0xcba9ff)
        }
    }
}

struct Record: View {
    let size: CGFloat
    let playing: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.18).fill(
                LinearGradient(
                    colors: [Color(hex: 0xffac69), Color(hex: 0xfe4a79), Color(hex: 0x602d98)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing))
            Circle().fill(
                AngularGradient(
                    colors: [.black, Color(hex: 0x4a3857), .black, Color(hex: 0x534a65), .black],
                    center: .center)
            )
            .padding(size * 0.1).rotationEffect(.degrees(playing ? 360 : 0))
            .animation(
                playing ? .linear(duration: 3).repeatForever(autoreverses: false) : nil, value: playing)
            Circle().stroke(.white.opacity(0.35), lineWidth: 0.6).padding(size * 0.2)
            Circle().fill(.orange).frame(width: size * 0.3)
            Circle().fill(.white).frame(width: size * 0.1)
        }.frame(width: size, height: size)
    }
}

// Keep model-driven cards off the clock. Dates and clocks showing minutes
// need a wall-clock boundary rather than a timer started when the Dock opened.
enum TileRefresh: Equatable {
    case onChange, minute
    case periodic(Int)

    static func schedule(for widget: Widget, config: Configuration, focusRunning: Bool, vertical: Bool)
        -> Self
    {
        switch widget {
        case .clock: return config.clockSeconds == true && !vertical ? .periodic(1) : .minute
        case .date: return .minute
        case .focus: return focusRunning ? .periodic(1) : .onChange
        case .custom:
            switch config.active.creation(widget)?.kind {
            case .clock: return .minute
            case .countdown: return .periodic(1)
            default: return .onChange
            }
        case .battery, .memory, .disk: return .periodic(config.sampleSeconds ?? 2)
        case .codex, .antigravity, .claude: return .periodic(30)
        default: return .onChange
        }
    }
}

// Scope each subscription to the content that actually reads the model.
struct ObservedTileContent<Source: ObservableObject, Content: View>: View {
    @ObservedObject var source: Source
    let render: () -> Content
    var body: some View { render() }
}

struct Tile: View {
    let widget: Widget
    let size: Double
    let vertical: Bool
    let theme: Theme
    @ObservedObject var store: Store
    var interactive = false
    var hoverEnabled = false
    private var weather: Weather { store.weather }
    private var music: MusicSession { store.media }
    private var agenda: Agenda { store.agenda }

    var body: some View {
        Group {
            switch widget {
            case .music: ObservedTileContent(source: music) { tile(.now) }
            case .weather: ObservedTileContent(source: weather) { tile(.now) }
            case .date: ObservedTileContent(source: agenda) { scheduled }
            default: scheduled
            }
        }.contentShape(Rectangle()).accessibilityLabel(
            store.config.active.creation(widget)?.title ?? widget.title)
    }

    @ViewBuilder private var scheduled: some View {
        switch TileRefresh.schedule(
            for: widget, config: store.config, focusRunning: store.focus.end != nil, vertical: vertical)
        {
        case .onChange: tile(.now)
        case .minute: TimelineView(.everyMinute) { tick in tile(tick.date) }
        case .periodic(let seconds):
            TimelineView(.periodic(from: .now, by: Double(seconds))) { tick in tile(tick.date) }
        }
    }

    private func tile(_ now: Date) -> some View {
        let card = RoundedRectangle(cornerRadius: theme == .pixel ? 5 : size * 0.21, style: .continuous)
        return HStack(spacing: size * 0.12) {
            if let custom = store.config.active.creation(widget) {
                PersonalFace(
                    item: custom, size: size, vertical: vertical, now: now, metrics: store.metrics
                )
            } else if case .tool(let tool) = widget {
                ToolFace(tool: tool, state: store.tools, size: size, vertical: vertical)
            } else if widget == .audio {
                OutputFace(audio: store.audio, vertical: vertical, size: size)
            } else if widget == .reminders {
                ReminderFace(book: store.reminders, vertical: vertical, size: size)
            } else if widget.isAssistant {
                AssistantFace(
                    widget: widget, store: store, size: size, vertical: vertical,
                    hoverEnabled: hoverEnabled)
            } else if [.cpu, .rings, .network].contains(widget) {
                MeterTile(kind: widget, metrics: store.metrics, vertical: vertical)
            } else if vertical {
                VStack(spacing: 2) {
                    Image(systemName: widget.symbol).font(.system(size: size * 0.37))
                    Text(shortValue(now)).font(.system(size: size * 0.23, weight: .bold))
                }
            } else {
                face(now)
            }
        }
        .font(.system(size: size * 0.245, weight: .semibold, design: theme.design))
        .lineLimit(1).minimumScaleFactor(0.72)
        .padding(.horizontal, vertical ? 2 : size * 0.13)
        .frame(width: vertical ? size : size * widget.ratio, height: size)
        .foregroundStyle(theme.cardInk)
        .background(theme.card, in: card)
        .overlay(
            card.strokeBorder(theme == .pixel ? Color(hex: 0x534785) : theme.cardInk.opacity(0.08)))
    }

    private func shortValue(_ now: Date) -> String {
        switch widget {
        case .tool, .custom, .codex, .antigravity, .claude, .audio, .reminders: ""
        case .folders: tr("Aç", "Open", "Abrir")
        case .developers: String(store.developers.count)
        case .clipboard: tr("Pano", "Clips", "Recortes")
        case .windows: tr("Geçiş", "Switch", "Cambiar")
        case .cpu, .rings, .network: widget.title
        case .clock: now.formatted(date: .omitted, time: .shortened)
        case .date: now.formatted(.dateTime.day())
        case .weather: weather.reading.map { "\(Int($0.temperature_2m.rounded()))°" } ?? "—"
        case .water: "\(store.waterCount)/8"
        case .music: music.playing ? "♫" : tr("Müzik", "Music", "Música")
        case .shelf: String(store.config.active.shelf?.count ?? 0)
        case .downloads: tr("Dosya", "Files", "Archivos")
        case .quick: tr("Araç", "Tools", "Herramientas")
        case .color: "HEX"
        case .note: tr("Not", "Note", "Nota")
        case .focus: store.focus.text(at: now)
        case .memory: Status.memory()
        case .battery: Status.battery()
        case .disk: Status.disk()
        }
    }
    private func sub(_ text: String) -> some View {
        Text(text).font(.system(size: size * 0.21, weight: .medium, design: theme.design)).opacity(0.72)
    }
    private func accessory(_ symbol: String, action: @escaping () -> Void) -> some View {
        let glyph = Image(systemName: symbol).font(.system(size: size * 0.23, weight: .bold))
            .frame(width: size * 0.45, height: size * 0.45).background(
                theme.cardInk.opacity(0.13), in: Circle())
        return Group {
            if interactive { Button(action: action) { glyph }.buttonStyle(.plain) } else { glyph }
        }
    }
    @ViewBuilder private func face(_ now: Date) -> some View {
        switch widget {
        case .tool, .custom, .cpu, .rings, .network, .codex, .antigravity, .claude, .reminders, .audio:
            EmptyView()
        case .folders:
            Image(systemName: widget.symbol).font(.system(size: size * 0.48)).foregroundStyle(widget.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(widget.title)
                sub(tr("Göz at", "Browse", "Explorar"))
            }
        case .developers:
            if let first = store.developers.first(where: { app in
                guard let widget = app.assistantWidget else { return true }
                return !store.config.active.widgets.contains(widget)
            }) {
                Image(nsImage: store.image(.file(first.url))).resizable().frame(
                    width: size * 0.68, height: size * 0.68)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        first.title
                            + (store.developers.count > 1 ? " +\(store.developers.count - 1)" : ""))
                    sub(first.label)
                }.frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Image(systemName: widget.symbol).font(.system(size: size * 0.35, weight: .medium))
                VStack(alignment: .leading, spacing: 2) {
                    Text(widget.title)
                    sub(
                        store.developers.isEmpty
                            ? tr("Açık araç yok", "None running", "Ninguna activa")
                            : "\(store.developers.count) " + tr("uygulama", "apps", "apps"))
                }
            }
        case .shelf:
            let count = store.config.active.shelf?.count ?? 0
            Image(systemName: count == 0 ? "tray.and.arrow.down.fill" : widget.symbol)
                .font(.system(size: size * 0.41)).foregroundStyle(theme == .frost ? theme.ink : widget.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(widget.title)
                sub(
                    count == 0
                        ? tr("Buraya bırak", "Drop files", "Suelta archivos")
                        : tr("\(count) öğe", "\(count) items", "\(count) elementos"))
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .music:
            Record(size: size * 0.76, playing: music.playing)
            VStack(alignment: .leading, spacing: 2) {
                Text(music.title.isEmpty ? tr("Müzik", "Music", "Música") : music.title)
                sub(
                    music.artist.isEmpty
                        ? (music.player?.rawValue ?? tr("Bağlan", "Connect", "Conectar")) : music.artist)
            }.frame(maxWidth: .infinity, alignment: .leading)
            accessory(music.playing ? "pause.fill" : "play.fill") {
                if music.player == nil { store.showCard?(widget) } else { music.update(.toggle) }
            }
        case .date:
            VStack(spacing: 0) {
                Text(now.formatted(.dateTime.month(.abbreviated)).uppercased(with: .current))
                    .font(.system(size: size * 0.19, weight: .bold)).foregroundStyle(
                        theme == .studio || theme == .frost ? Color(hex: 0xb42741) : widget.accent)
                Text(now, format: .dateTime.day()).font(
                    .system(size: size * 0.38, weight: .bold, design: theme.design))
            }.frame(width: size * 0.73, height: size * 0.78).background(
                theme.cardInk.opacity(0.1), in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 2) {
                Text(agenda.upcoming.first?.title ?? now.formatted(.dateTime.weekday(.wide)))
                sub(
                    agenda.upcoming.first?.caption(showDay: true)
                        ?? now.formatted(.dateTime.month(.wide).year()))
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .clock:
            VStack(spacing: 0) {
                Text(
                    now,
                    format: store.config.clockSeconds == true
                        ? .dateTime.hour().minute().second() : .dateTime.hour().minute()
                ).font(
                    .system(size: size * 0.43, weight: .medium, design: theme.design)
                ).monospacedDigit()
                sub(now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            }
        case .weather:
            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    Image(systemName: weather.reading?.icon ?? "cloud.sun.fill").symbolRenderingMode(
                        .multicolor)
                    Text(shortValue(now))
                }.font(.system(size: size * 0.34, weight: .semibold))
                sub(weather.city?.name ?? tr("Şehir seç", "Set city", "Elegir ciudad"))
            }
        case .water:
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4).fill(Color.cyan.opacity(0.18))
                RoundedRectangle(cornerRadius: 3).fill(Color.cyan.gradient)
                    .frame(height: size * 0.67 * min(1, Double(store.waterCount) / 8))
            }.frame(width: size * 0.45, height: size * 0.68)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.cyan.opacity(0.75)))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(store.waterCount) / 8")
                sub(tr("bardak", "glasses", "vasos"))
            }.frame(maxWidth: .infinity, alignment: .leading)
            accessory("plus") { store.water(1) }
        case .quick:
            ForEach(0..<3, id: \.self) { i in
                let option = QuickAction.allCases[i]
                let icon = Image(
                    systemName: option == .timer && store.focus.end != nil ? "pause.fill" : option.symbol
                ).frame(
                    width: size * 0.63, height: size * 0.63
                )
                .background([Color.blue, .indigo, .teal][i], in: Circle()).foregroundStyle(.white)
                if interactive {
                    Button {
                        option.perform(store)
                    } label: {
                        icon
                    }.buttonStyle(.plain).help(option == .timer ? store.focus.action : option.title)
                } else {
                    icon
                }
            }
        case .focus:
            let timer = store.focus
            let tint = theme == .studio || theme == .frost ? Color(hex: 0x9b4400) : widget.accent
            accessory(timer.end == nil ? "play.fill" : "pause.fill") { store.toggleFocus() }
                .overlay {
                    Circle().trim(from: 0, to: timer.fraction(at: now))
                        .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90)).allowsHitTesting(false)
                }.help(timer.action).accessibilityLabel(timer.action)
            VStack(alignment: .leading, spacing: 1) {
                Text(timer.text(at: now)).monospacedDigit().font(
                    .system(size: size * 0.34, weight: .semibold, design: .rounded))
                sub(timer.finished || timer.inProgress ? timer.status : widget.title)
            }
        case .battery, .memory, .disk, .downloads, .note, .color, .clipboard, .windows:
            Image(systemName: widget.symbol).font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(theme == .studio || theme == .frost ? theme.cardInk : widget.accent)
            VStack(alignment: .leading, spacing: 2) {
                switch widget {
                case .windows:
                    Text(tr("Pencere", "Window", "Ventana"))
                    sub(
                        store.config.switcherShortcut == true
                            ? (store.config.shortcutOverrides?[21]?.label
                                ?? (store.config.optionTab == true ? "⌥Tab" : "⌃⌥Tab"))
                            : tr("Değiştir", "Switch", "Cambiar"))
                case .clipboard:
                    Text(tr("Pano", "Clipboard", "Portapapeles"))
                    sub(
                        store.config.historyEnabled == true
                            ? (store.config.shortcutOverrides?[20]?.label ?? "⌃⌥V")
                            : tr("Kapalı", "Off", "Desactivado"))
                case .note:
                    Text(widget.title)
                    sub(store.scratch.isEmpty ? tr("Yaz…", "Write…", "Escribir…") : store.scratch)
                case .downloads:
                    Text(tr("Dosyalar", "Files", "Archivos"))
                    sub(tr("İndirilenler", "Downloads", "Descargas"))
                case .color:
                    Text(store.colorHex)
                    sub("HEX")
                default:
                    Text(shortValue(now))
                    sub(widget == .disk ? tr("Boş alan", "Available", "Disponible") : widget.title)
                }
            }
        }
    }
}

enum QuickAction: CaseIterable {
    case settings, timer, calculator, activity
    var symbol: String {
        switch self {
        case .settings: "gearshape.fill"
        case .timer: "timer"
        case .calculator: "plus.forwardslash.minus"
        case .activity: "waveform.path.ecg"
        }
    }
    var title: String {
        switch self {
        case .settings: tr("Sistem Ayarları", "System Settings", "Ajustes del Sistema")
        case .timer:
            tr("Odak sayacını başlat veya duraklat", "Start or pause focus", "Iniciar o pausar concentración")
        case .calculator: tr("Hesap Makinesi", "Calculator", "Calculadora")
        case .activity: tr("Etkinlik Monitörü", "Activity Monitor", "Monitor de Actividad")
        }
    }
    @MainActor func perform(_ store: Store) {
        switch self {
        case .settings: store.systemApp("com.apple.systempreferences")
        case .timer: store.toggleFocus()
        case .calculator: store.systemApp("com.apple.calculator")
        case .activity: store.systemApp("com.apple.ActivityMonitor")
        }
    }
}
