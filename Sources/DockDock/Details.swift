import SwiftUI

struct Details: View {
    @ObservedObject var store: Store
    let widget: Widget
    @State private var files: [URL] = []
    @State private var failure = ""
    @State private var page = 0
    @State private var copied = false

    var body: some View {
        let custom = store.config.active.creation(widget)
        let theme = widget == .tool(.assistant) ? Theme.liquidGlass : store.config.active.theme
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: custom?.kind.symbol ?? widget.symbol).font(
                    .system(size: 15, weight: .semibold)
                )
                .foregroundStyle(theme == .frost ? theme.ink : custom?.color ?? widget.accent)
                .frame(width: 29, height: 29).background(
                    (custom?.color ?? widget.accent).opacity(0.17), in: RoundedRectangle(cornerRadius: 9)
                )
                Text(custom?.title ?? widget.title).lineLimit(1).font(
                    .system(size: 16, weight: .semibold, design: .rounded))
                Spacer()
                Button {
                    store.popover = nil
                } label: {
                    Image(systemName: "xmark.circle.fill").font(.title3).opacity(0.65)
                        .accessibilityLabel(
                            tr("Kapat", "Close", "Cerrar"))
                }.buttonStyle(.plain)
            }
            switch widget {
            case .tool(let tool): ToolPanel(tool: tool, store: store)
            case .custom:
                if let custom { PersonalPanel(item: custom, store: store, metrics: store.metrics) }
            case .audio: AudioPanel(audio: store.audio)
            case .reminders: ReminderPanel(book: store.reminders)
            case .folders: FolderPanel(store: store)
            case .claude, .codex, .antigravity: AssistantPanel(widget: widget, store: store)
            case .developers: DeveloperAppsPanel(store: store)
            case .clipboard: ClipboardCard(store: store, history: store.history)
            case .windows: WindowList(store: store)
            case .weather: WeatherPanel(weather: store.weather)
            case .date: CalendarPanel(agenda: store.agenda)
            case .clock: clocks
            case .focus: FocusPanel(store: store)
            case .music: PlayerPanel(music: store.media, store: store)
            case .water:
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { i in
                        Image(systemName: i < store.waterCount ? "drop.fill" : "drop").font(.title2)
                            .foregroundStyle(.cyan).frame(maxWidth: .infinity)
                    }
                }
                HStack {
                    Button {
                        store.water(-1)
                    } label: {
                        Image(systemName: "minus").frame(width: 30, height: 24)
                    }.disabled(store.waterCount == 0)
                    Spacer()
                    Text("\(store.waterCount) / 8 " + tr("bardak", "glasses", "vasos")).font(.title3.bold())
                    Spacer()
                    Button {
                        store.water(1)
                    } label: {
                        Image(systemName: "plus").frame(width: 30, height: 24)
                    }.disabled(store.waterCount >= 99)
                }
                Text(
                    tr(
                        "Her gün gece yarısında sıfırlanır.", "Resets at midnight.",
                        "Se reinicia a medianoche.")
                ).opacity(0.7)
            case .quick:
                VStack(spacing: 6) {
                    ForEach(QuickAction.allCases, id: \.self) { option in
                        Button {
                            option.perform(store)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: option.symbol).frame(width: 27, height: 27)
                                    .background(
                                        .primary.opacity(0.11), in: RoundedRectangle(cornerRadius: 8))
                                Text(
                                    option == .timer
                                        ? Widget.focus.title + " · " + store.focus.action : option.title)
                                Spacer()
                                if option == .timer {
                                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                                        Text(store.focus.text(at: tick.date)).monospacedDigit()
                                    }
                                } else {
                                    Image(systemName: "arrow.up.right").opacity(0.55)
                                }
                            }.padding(8).background(
                                .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain)
                    }
                }
            case .shelf: FileShelfPanel(store: store)
            case .downloads:
                if files.isEmpty {
                    Text(failure.isEmpty ? tr("Klasör boş", "Empty folder", "Carpeta vacía") : failure)
                        .opacity(0.8)
                }
                ForEach(files, id: \.self) { url in
                    Button {
                        store.open(.file(url))
                    } label: {
                        HStack {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(
                                width: 25, height: 25)
                            Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        }
                    }.buttonStyle(.plain)
                }
                Button(tr("Finder’da aç", "Open in Finder", "Abrir en Finder")) {
                    store.open(.file(.downloadsDirectory))
                }
                .onAppear {
                    #if DEBUG
                        if CommandLine.arguments.contains("--preview") { return }
                    #endif
                    do {
                        let urls = try FileManager.default.contentsOfDirectory(
                            at: .downloadsDirectory,
                            includingPropertiesForKeys: [.contentModificationDateKey],
                            options: [.skipsHiddenFiles])
                        func modified(_ url: URL) -> Date {
                            (try? url.resourceValues(forKeys: [.contentModificationDateKey])
                                .contentModificationDate)
                                ?? .distantPast
                        }
                        files = urls.map { ($0, modified($0)) }.sorted { $0.1 > $1.1 }.prefix(7).map { $0.0 }
                    } catch { failure = error.localizedDescription }
                }
            case .note:
                TextEditor(text: $store.scratch).font(.body).scrollContentBackground(.hidden).padding(8)
                    .frame(height: 155).background(
                        theme.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                HStack {
                    Text(tr("Otomatik kaydedilir", "Saved automatically", "Guardado automático"))
                    Spacer()
                    Text("\(store.scratch.count) " + tr("karakter", "characters", "caracteres"))
                        .monospacedDigit()
                }.font(.caption)
                    .opacity(
                        0.7)
            case .color:
                HStack(spacing: 15) {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(hex: Int(store.colorHex.dropFirst(), radix: 16) ?? 0)).frame(
                            width: 52, height: 52
                        )
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.primary.opacity(0.27)))
                    Text(store.colorHex).font(.system(size: 34, weight: .semibold, design: .monospaced))
                }
                HStack {
                    Button("RGB") {
                        let value = Int(store.colorHex.dropFirst(), radix: 16) ?? 0
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(
                            "rgb(\(value >> 16), \((value >> 8) & 255), \(value & 255))", forType: .string)
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = false }
                    }.help(tr("RGB kopyala", "Copy RGB", "Copiar RGB"))
                    Button(tr("Ekrandan seç ve kopyala", "Pick and copy", "Seleccionar y copiar")) {
                        store.sampleColor()
                    }
                    Button(copied ? tr("Kopyalandı", "Copied", "Copiado") : tr("Kopyala", "Copy", "Copiar")) {
                        store.copyColor()
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = false }
                    }
                }
            case .memory, .battery, .disk, .cpu, .rings, .network:
                MetricDetail(
                    widget: widget, metrics: store.metrics, interval: store.config.sampleSeconds ?? 2)
                Button {
                    QuickAction.activity.perform(store)
                } label: {
                    Label(QuickAction.activity.title, systemImage: "waveform.path.ecg")
                        .frame(maxWidth: .infinity).padding(.vertical, 7)
                        .background(.primary.opacity(0.09), in: Capsule())
                }.buttonStyle(.plain)
            }
        }.frame(
            width: widget == .date || widget == .tool(.assistant) || widget == .tool(.markets)
                ? 464
                : [.clipboard, .windows, .shelf, .folders, .audio, .reminders].contains(widget) ? 364 : 300
        )
        .padding(18)
        .foregroundStyle(theme.ink)
        .environment(\.colorScheme, theme == .frost ? .light : .dark)

    }

    private var clocks: some View {
        VStack(spacing: 14) {
            Picker("", selection: $page) {
                Text(tr("Dünya", "World", "Mundo")).tag(0)
                Text(tr("Odak", "Focus", "Concentración")).tag(1)
                Text(tr("Kronometre", "Stopwatch", "Cronómetro")).tag(2)
            }.labelsHidden().pickerStyle(.segmented)
            if page == 1 {
                FocusPanel(store: store)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let now = tick.date
                    if page == 0 {
                        Text(now, format: .dateTime.hour().minute().second()).font(
                            .system(size: 34, weight: .medium, design: .rounded)
                        ).monospacedDigit()
                        ForEach(
                            ["Europe/Istanbul", "Europe/London", "America/New_York", "Asia/Tokyo"],
                            id: \.self
                        ) { id in
                            let clock = WorldTime(now, zone: id)
                            HStack {
                                Image(systemName: clock.isDay ? "sun.max.fill" : "moon.stars.fill")
                                    .foregroundStyle(clock.isDay ? Color.orange : Color.indigo)
                                    .frame(width: 21)
                                Text(
                                    id == "Europe/Istanbul"
                                        ? tr("İstanbul", "Istanbul", "Estambul")
                                        : id == "Europe/London"
                                            ? tr("Londra", "London", "Londres")
                                            : id == "Asia/Tokyo" ? "Tokyo" : "New York")
                                Spacer()
                                Text(clock.text).monospacedDigit().fontWeight(.semibold)
                            }.padding(.vertical, 5)
                        }
                    } else {
                        let seconds = max(
                            0,
                            Int(
                                store.elapsed
                                    + (store.stopwatchStart.map { now.timeIntervalSince($0) } ?? 0)))
                        Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                            .monospacedDigit().font(.largeTitle.bold())
                    }
                }
                if page == 2 {
                    HStack {
                        Button(tr("Sıfırla", "Reset", "Reiniciar")) {
                            store.stopwatchStart = nil
                            store.elapsed = 0
                        }
                        Button(
                            store.stopwatchStart == nil
                                ? tr("Başlat", "Start", "Iniciar") : tr("Duraklat", "Pause", "Pausa")
                        ) {
                            if let start = store.stopwatchStart {
                                store.elapsed += Date().timeIntervalSince(start)
                                store.stopwatchStart = nil
                            } else {
                                store.stopwatchStart = Date()
                            }
                        }.buttonStyle(.borderedProminent)
                    }
                }
            }
        }
    }
}

struct PlayerPanel: View {
    @ObservedObject var music: MusicSession
    @ObservedObject var store: Store

    var body: some View {
        VStack(spacing: 14) {
            Record(size: 86, playing: music.playing)
            Text(
                music.title.isEmpty ? tr("Oynatıcı seç", "Choose player", "Elegir reproductor") : music.title
            ).font(.headline)
                .lineLimit(2).multilineTextAlignment(.center)
            if !music.artist.isEmpty { Text(music.artist).lineLimit(2).foregroundStyle(.secondary) }
            if !music.message.isEmpty { Text(music.message).font(.callout) }
            if let player = music.player {
                TimedLines(session: music, store: store)
                if !music.lyricError.isEmpty {
                    Text(music.lyricError).font(.caption).foregroundStyle(.orange)
                }
                HStack(spacing: 24) {
                    Button {
                        music.update(.previous)
                    } label: {
                        Image(systemName: "backward.fill")
                    }
                    Button {
                        music.update(.toggle)
                    } label: {
                        Image(systemName: music.playing ? "pause.circle.fill" : "play.circle.fill").font(
                            .largeTitle)
                    }
                    Button {
                        music.update(.next)
                    } label: {
                        Image(systemName: "forward.fill")
                    }
                }.buttonStyle(.plain).font(.title2)
                HStack {
                    Button(player.rawValue + tr(" aç", " open", " abierta")) { store.systemApp(player.id) }
                    Button(tr("Bağlantıyı kes", "Disconnect", "Desconectar")) { music.connect(nil) }
                }
            } else {
                Text(
                    tr(
                        "Açık bir oynatıcıya bağlan. macOS otomasyon izni isteyebilir.",
                        "Connect to an open player. macOS may ask for Automation access.",
                        "Conéctate a un reproductor abierto. macOS puede solicitar permiso de Automatización."
                    )
                ).font(.callout)
                HStack {
                    ForEach(MusicSession.Player.allCases, id: \.self) { player in
                        Button(player.rawValue) { music.connect(player) }
                            .disabled(
                                NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.id)
                                    == nil)
                    }
                }
            }
        }.frame(maxWidth: .infinity)
    }
}
