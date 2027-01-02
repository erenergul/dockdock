import Combine
import CoreAudio
import SwiftUI

enum DockTool: String, CaseIterable {
    case assistant, github, capture, bluetooth, microphone, shortcuts, mail, calculator, translate, internet,
        server, terminal, markets, web, usage, camera
    case docker, git, localhost, airpods, airdrop, ocr, ssh, api
    var title: String {
        switch self {
        case .docker: "Docker"
        case .git: "Git"
        case .localhost: "Localhost"
        case .airpods: "AirPods"
        case .airdrop: "AirDrop"
        case .ocr: "OCR"
        case .ssh: "SSH"
        case .api: "API Monitor"
        case .assistant: tr("Asistan", "Assistant", "Asistente")
        case .github: "GitHub"
        case .capture: tr("Ekran yakala", "Screenshot", "Captura")
        case .bluetooth: "Bluetooth"
        case .microphone: tr("Mikrofon", "Microphone", "Micrófono")
        case .shortcuts: tr("Apple Kestirmeler", "Apple Shortcuts", "Atajos de Apple")
        case .mail: "Mail"
        case .calculator: tr("Hesap makinesi", "Calculator", "Calculadora")
        case .translate: tr("Çeviri", "Translate", "Traducir")
        case .internet: tr("Bağlantı", "Connection", "Conexión")
        case .server: tr("Site durumu", "Website status", "Estado web")
        case .terminal: "Terminal"
        case .markets: tr("Piyasa", "Markets", "Mercados")
        case .web: tr("Web kartı", "Web card", "Tarjeta web")
        case .usage: tr("Uygulama süresi", "App usage", "Uso de apps")
        case .camera: tr("Ayna", "Mirror", "Espejo")
        }
    }
    var symbol: String {
        switch self {
        case .docker: "shippingbox.fill"
        case .git: "arrow.triangle.branch"
        case .localhost: "network"
        case .airpods: "airpodspro"
        case .airdrop: "airplayaudio"
        case .ocr: "text.viewfinder"
        case .ssh: "terminal.fill"
        case .api: "waveform.path.ecg"
        case .assistant: "waveform.badge.mic"
        case .github: "arrow.triangle.branch"
        case .capture: "camera.viewfinder"
        case .bluetooth: "headphones"
        case .microphone: "mic.fill"
        case .shortcuts: "square.stack.3d.up.fill"
        case .mail: "envelope.fill"
        case .calculator: "plus.forwardslash.minus"
        case .translate: "globe"
        case .internet: "wifi"
        case .server: "server.rack"
        case .terminal: "terminal.fill"
        case .markets: "chart.xyaxis.line"
        case .web: "chevron.left.forwardslash.chevron.right"
        case .usage: "hourglass"
        case .camera: "video.fill"
        }
    }
    var tint: Color {
        switch self {
        case .assistant, .shortcuts, .web, .translate: Color(hex: 0xc5a6ff)
        case .capture, .camera, .microphone, .usage: Color(hex: 0xffae89)
        case .github, .terminal, .server, .markets: Color(hex: 0x64e4c1)
        default: Color(hex: 0x79ceff)
        }
    }
    var hint: String {
        switch self {
        case .docker: tr("Konteynerler", "Containers", "Contenedores")
        case .git: "Branch · Commit"
        case .airpods: tr("Pil", "Battery", "Batería")
        case .airdrop: tr("Dosya bırak", "Drop files", "Soltar archivos")
        case .localhost: tr("Sunucular", "Servers", "Servidores")
        case .ocr: tr("Metni kopyala", "Copy text", "Copiar texto")
        case .ssh: tr("Bağlan", "Connect", "Conectar")
        case .api: "HTTPS · ms"
        case .assistant: tr("Konuş veya yaz", "Speak or type", "Habla o escribe")
        case .github: "Actions · PR"
        case .capture: tr("Alan · Video", "Area · Video", "Área · Vídeo")
        case .mail: tr("Gelen kutusu", "Inbox", "Entrada")
        case .calculator: "＋ − × ÷"
        case .web: "HTML · CSS · JS"
        case .markets: "FX · BTC"
        case .internet: "HTTPS · ms"
        case .server: "HTTPS"
        case .usage: tr("Bugün", "Today", "Hoy")
        default: tr("Aç", "Open", "Abrir")
        }
    }
}

@MainActor final class ToolState: ObservableObject {
    @Published var summaries: [DockTool: String] = [:]
    @Published var usage: [String: Int] = [:]
    var translation: String?
    var subscriptions = Set<AnyCancellable>()
    private var lastTick: Date?
    private var paused = false
    private var day = Date.now
    private let defaults = UserDefaults.standard
    var tracking: Bool { defaults.bool(forKey: "trackFrontApp") }
    func observeUsage() {
        guard !CommandLine.arguments.contains("--preview"), subscriptions.isEmpty else { return }
        day = defaults.object(forKey: "frontAppDay") as? Date ?? .now
        if tracking && Calendar.current.isDateInToday(day) {
            usage = (defaults.dictionary(forKey: "frontAppSeconds") as? [String: Int] ?? [:]).filter {
                (0...86400).contains($0.value)
            }
            if !usage.isEmpty { summaries[.usage] = Self.duration(usage.values.reduce(0, +)) }
        }
        let center = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.screensDidWakeNotification,
            NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification,
        ] {
            center.publisher(for: name).sink { [weak self] _ in
                self?.lastTick = nil
                self?.paused = ![
                    NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification,
                    NSWorkspace.sessionDidBecomeActiveNotification,
                ].contains(name)
            }.store(in: &subscriptions)
        }
    }
    func setTracking(_ enabled: Bool) {
        defaults.set(enabled, forKey: "trackFrontApp")
        lastTick = nil
        usage = [:]
        summaries[.usage] = nil
        defaults.removeObject(forKey: "frontAppSeconds")
    }
    func tick(now: Date = .now) {
        guard tracking, !paused, !subscriptions.isEmpty else { return }
        if !Calendar.current.isDate(day, inSameDayAs: now) {
            usage = [:]
            day = now
            lastTick = nil
            defaults.removeObject(forKey: "frontAppSeconds")
            summaries[.usage] = nil
        }
        defer { lastTick = now }
        guard let lastTick, (1...15).contains(now.timeIntervalSince(lastTick)),
            [CGEventType.keyDown, .mouseMoved, .leftMouseDown, .scrollWheel].contains(where: {
                CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) < 120
            }),
            let app = NSWorkspace.shared.frontmostApplication, app.activationPolicy == .regular,
            let name = app.localizedName
        else { return }
        usage[name, default: 0] += Int(now.timeIntervalSince(lastTick).rounded())
        defaults.set(day, forKey: "frontAppDay")
        defaults.set(usage, forKey: "frontAppSeconds")
        summaries[.usage] = Self.duration(usage.values.reduce(0, +))
    }
    static func duration(_ s: Int) -> String { String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) }
}

struct ToolFace: View {
    let tool: DockTool
    @ObservedObject var state: ToolState
    let size: CGFloat
    let vertical: Bool
    var body: some View {
        let icon = Image(systemName: tool.symbol).font(.system(size: size * 0.36, weight: .semibold))
            .foregroundStyle(tool.tint).frame(width: size * 0.72, height: size * 0.72)
            .background(Color.black.opacity(0.48), in: RoundedRectangle(cornerRadius: size * 0.2))
        if vertical {
            icon
        } else {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.title)
                Text(state.summaries[tool] ?? tool.hint).font(.system(size: size * 0.205, weight: .medium))
                    .monospacedDigit().opacity(0.78)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ToolPanel: View {
    let tool: DockTool
    @ObservedObject var store: Store
    var body: some View {
        Group {
            switch tool {
            case .airdrop: AirDropCard(store: store)
            case .ocr: OCRCard(store: store)
            case .api, .ssh: EndpointCard(store: store, ssh: tool == .ssh)
            case .docker, .git, .airpods, .localhost: DevelopmentCard(tool: tool, store: store)
            case .assistant: VoicePanel(store: store)
            case .calculator: CalculatorCard(state: store.tools)
            case .markets:
                IslandMarkets(feeds: store.islandFeeds).onReceive(store.islandFeeds.$quote) { quote in
                    if let quote {
                        store.tools.summaries[.markets] =
                            quote.symbol + " " + quote.price.formatted(.number.precision(.fractionLength(2)))
                    } else {
                        store.tools.summaries[.markets] = nil
                    }
                }.onAppear {
                    if !store.islandFeeds.current.isEmpty && !CommandLine.arguments.contains("--preview") {
                        store.islandFeeds.refresh()
                    }
                }
            case .camera: MirrorCard()
            case .web: HTMLCard()
            case .translate: TranslationCard(state: store.tools)
            case .usage: UsageCard(state: store.tools)
            case .microphone: InputCard(state: store.tools)
            case .capture: CaptureCard(store: store)
            default: QueryCard(tool: tool, state: store.tools)
            }
        }.frame(maxWidth: .infinity, minHeight: 65, alignment: .leading)
    }
}

struct UsageCard: View {
    @ObservedObject var state: ToolState
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(
                tr("Bugünkü kullanımı ölç", "Track daily usage", "Medir uso diario"),
                isOn: Binding(get: { state.tracking }, set: { state.setTracking($0) })
            ).toggleStyle(.switch)
            Text(
                tr(
                    "Öndeki uygulama adları ve süreler bu Mac’te tutulur. Kapatmak geçmişi siler.",
                    "Foreground app names and times stay on this Mac. Turning off clears them.",
                    "Los nombres y tiempos se guardan localmente. Desactivar borra el historial.")
            ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if state.tracking {
                if state.usage.isEmpty { ProgressView().controlSize(.small) }
                ForEach(state.usage.keys.sorted { state.usage[$0]! > state.usage[$1]! }.prefix(8), id: \.self)
                { name in
                    HStack {
                        Text(name)
                        Spacer()
                        Text(ToolState.duration(state.usage[name] ?? 0)).monospacedDigit()
                    }
                }
            }
        }
    }
}

struct InputCard: View {
    let state: ToolState
    @State private var inputs: [Output] = []
    @State private var selected: UInt32 = 0
    @State private var muted: Bool?
    @State private var error = false
    private var muteProperty: AudioObjectPropertyAddress {
        var key = SoundHardware.property(kAudioDevicePropertyMute)
        key.mScope = kAudioDevicePropertyScopeInput
        return key
    }
    private func read() {
        let devices = SoundHardware.outputs(input: true)
        if inputs != devices { inputs = devices }
        selected = SoundHardware.read(SoundHardware.system, kAudioHardwarePropertyDefaultInputDevice) ?? 0
        var key = muteProperty
        var size: UInt32 = 4
        var value: UInt32 = 0
        var canSet: DarwinBoolean = false
        muted =
            selected != 0 && AudioObjectIsPropertySettable(selected, &key, &canSet) == noErr
                && canSet.boolValue
                && AudioObjectGetPropertyData(selected, &key, 0, nil, &size, &value) == noErr
            ? value != 0 : nil
        let label =
            muted == true ? tr("Sessiz", "Muted", "Silencio") : inputs.first { $0.id == selected }?.name
        if state.summaries[.microphone] != label { state.summaries[.microphone] = label }
    }
    var body: some View {
        VStack(spacing: 10) {
            ForEach(inputs) { device in
                Button {
                    var key = SoundHardware.property(kAudioHardwarePropertyDefaultInputDevice)
                    var id = device.id
                    error = AudioObjectSetPropertyData(SoundHardware.system, &key, 0, nil, 4, &id) != noErr
                    read()
                } label: {
                    HStack {
                        Text(device.name)
                        Spacer()
                        if device.id == selected {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.mint)
                        }
                    }
                }.buttonStyle(.plain)
            }
            Divider()
            if let muted {
                Button(muted ? tr("Sesi aç", "Unmute", "Activar") : tr("Sessize al", "Mute", "Silenciar")) {
                    var key = muteProperty
                    var value: UInt32 = muted ? 0 : 1
                    error = AudioObjectSetPropertyData(selected, &key, 0, nil, 4, &value) != noErr
                    read()
                }
            } else {
                Text(
                    tr(
                        "Bu girişte sistem sessize alma desteği yok.",
                        "System mute unavailable for this input.", "Silencio no disponible para esta entrada."
                    )
                ).font(.caption)
            }
            if error { Text(tr("Değiştirilemedi", "Change failed", "Error")).foregroundStyle(.orange) }
        }.task {
            while !Task.isCancelled {
                read()
                do { try await Task.sleep(for: .seconds(3)) } catch { return }
            }
        }
    }
}
