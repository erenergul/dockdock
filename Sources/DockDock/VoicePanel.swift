import AVFoundation
import Speech
import SwiftUI

/// Keep the audio engine and tap running across wake recognition segments.
private final class SpeechPipe: @unchecked Sendable {
    private let lock = NSLock()
    private var current: SFSpeechAudioBufferRecognitionRequest?
    func replace(_ next: SFSpeechAudioBufferRecognitionRequest?) {
        lock.withLock { current = next }
    }
    func append(_ buffer: AVAudioPCMBuffer) {
        let request = lock.withLock { current }
        request?.append(buffer)
    }
}

@MainActor final class DictationSession: ObservableObject {
    @Published var text = ""
    @Published var listening = false
    @Published var levels = Array(repeating: 0.0, count: 22)
    @Published var error = ""
    // The Island consumes partial text directly. In standby it is never
    // published to the manual assistant or persisted as a transcript.
    var partial: ((String) -> Void)?
    var ended: ((String?) -> Void)?
    var meter: ((Double) -> Void)?
    var requireFinal: (() -> Bool)?
    var keepWaiting: (() -> Bool)?
    private let pipe = SpeechPipe()
    private var segment = UUID()
    private var recognizer: SFSpeechRecognizer?
    var stoppedCapturing: (() -> Void)?
    var isSpeaking: Bool { speaker.isSpeaking }
    func silence() { speaker.stopSpeaking(at: .immediate) }
    private func complete(_ failure: String? = nil) {
        stop()
        ended?(failure)
    }
    private var engine: AVAudioEngine?
    private var speech: SFSpeechRecognitionTask?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @Published private(set) var finishing = false
    // End the audio stream first, preserving the recognizer’s last words.
    // Closing the panel discards the request immediately via stop().
    func finish() {
        guard listening else { return }
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        listening = false
        finishing = true
        stoppedCapturing?()
        pipe.replace(nil)
        recognitionRequest?.endAudio()
        timeout?.cancel()
        let token = generation
        timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            if let self, self.generation == token {
                self.complete(
                    self.requireFinal?() == true ? UtilityError.unavailable.localizedDescription : nil)
            }
        }
    }
    private var timeout: Task<Void, Never>?
    private var generation = UUID()
    private let speaker = AVSpeechSynthesizer()
    func speak(_ message: String) {
        speaker.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: String(message.prefix(1800)))
        let prefs = UserDefaults.standard
        let identifier = prefs.string(forKey: "doki.voice") ?? ""
        let rate = prefs.double(forKey: "doki.rate")
        utterance.rate = (0.35...0.62).contains(rate) ? Float(rate) : AVSpeechUtteranceDefaultSpeechRate
        utterance.voice =
            (identifier.isEmpty ? nil : AVSpeechSynthesisVoice(identifier: identifier))
            ?? AVSpeechSynthesisVoice(language: prefs.string(forKey: "assistant.language") ?? "tr-TR")
        speaker.speak(utterance)
    }
    func stop() {
        generation = UUID()
        timeout?.cancel()
        timeout = nil
        speaker.stopSpeaking(at: .immediate)
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        pipe.replace(nil)
        recognizer = nil
        speech?.cancel()
        speech = nil
        recognitionRequest = nil
        finishing = false
        listening = false
        levels = Array(repeating: 0, count: 22)
    }
    nonisolated private static func authorizeSpeech() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
    }
    func start(_ language: String) async {
        guard !Task.isCancelled else { return }
        stop()
        let token = generation
        error = ""
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)),
            recognizer.supportsOnDeviceRecognition
        else {
            error = tr(
                "Bu dil için çevrimdışı tanıma yok.", "Offline recognition unavailable for this language.",
                "Idioma sin reconocimiento local.")
            return
        }
        let hasAccess = await AVCaptureDevice.requestAccess(for: .audio)
        guard token == generation, !Task.isCancelled else { return }
        guard hasAccess else {
            error = tr("Mikrofon izni gerekiyor.", "Allow microphone access.", "Permite el micrófono.")
            return
        }
        let status = await Self.authorizeSpeech()
        guard token == generation, !Task.isCancelled else { return }
        guard status == .authorized, recognizer.isAvailable else {
            error = tr(
                "Konuşma tanıma kullanılamıyor.", "Speech recognition unavailable.",
                "Reconocimiento no disponible.")
            return
        }
        let audio = AVAudioEngine()
        let node = audio.inputNode
        let format = node.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            error = UtilityError.unavailable.localizedDescription
            return
        }
        engine = audio
        self.recognizer = recognizer
        text = ""
        Self.tap(node, format, pipe) { [weak self] level in
            Task { @MainActor in
                guard let self, self.generation == token else { return }
                if let meter = self.meter {
                    meter(level)
                } else {
                    self.levels = Array(self.levels.dropFirst()) + [level]
                }
            }
        }
        recognizer.queue = .main
        beginSegment(recognizer)
        do {
            audio.prepare()
            try audio.start()
            listening = true
        } catch {
            stop()
            self.error = error.localizedDescription
            return
        }
        renewDeadline()
    }
    static let vocabulary = [
        "Hey Doki", "Hey Doki,", "Doki", "Codex", "DockDock", "Antigravity", "Spotify", "GitHub",
        "odak başlat",
    ]
    /// A request can drop speech starting at sample zero. Prepend silence in
    /// the input format before handing the stream to the microphone tap.
    static func recognitionStream(format: AVAudioFormat, waitingForWake: Bool)
        -> SFSpeechAudioBufferRecognitionRequest
    {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = vocabulary
        // Wake matching discards text before the phrase. Dictation and
        // spoken approvals must preserve their original start exactly.
        guard waitingForWake else { return request }
        let frames = AVAudioFrameCount(0.75 * format.sampleRate)
        if frames > 0, let silence = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) {
            silence.frameLength = frames
            for channel in UnsafeMutableAudioBufferListPointer(silence.mutableAudioBufferList) {
                if let data = channel.mData { memset(data, 0, Int(channel.mDataByteSize)) }
            }
            request.append(silence)
        }
        return request
    }
    private func beginSegment(_ recognizer: SFSpeechRecognizer) {
        let token = generation
        segment = UUID()
        let segment = self.segment
        guard let engine else { return }
        let request = Self.recognitionStream(
            format: engine.inputNode.outputFormat(forBus: 0), waitingForWake: keepWaiting?() == true)
        let previous = speech
        recognitionRequest = request
        pipe.replace(request)
        previous?.cancel()
        speech = recognizer.recognitionTask(with: request) { [weak self] result, err in
            let words = result?.bestTranscription.formattedString
            let final = result?.isFinal == true
            Task { @MainActor in
                guard let self, self.generation == token, self.segment == segment else { return }
                if let words {
                    if let partial = self.partial { partial(words) } else { self.text = words }
                }
                guard self.generation == token, self.segment == segment else { return }
                if let err, self.text.isEmpty, self.ended == nil { self.error = err.localizedDescription }
                if final || err != nil {
                    if final && self.rotateIfWaiting() { return }
                    self.complete(final ? nil : err?.localizedDescription)
                }
            }
        }
    }
    private func rotateIfWaiting() -> Bool {
        guard listening, !finishing, keepWaiting?() == true, let recognizer, recognizer.isAvailable,
            engine?.isRunning == true
        else { return false }
        beginSegment(recognizer)
        renewDeadline()
        return true
    }
    func renewDeadline() {
        let token = generation
        timeout?.cancel()
        timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            if let self, self.generation == token, !self.rotateIfWaiting() { self.finish() }
        }
    }
    nonisolated private static func tap(
        _ node: AVAudioInputNode, _ format: AVAudioFormat, _ request: SpeechPipe,
        meter: @escaping @Sendable (Double) -> Void
    ) {
        node.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            request.append(buffer)
            guard let channel = buffer.floatChannelData?[0] else { return }
            var peak: Float = 0
            for i in stride(from: 0, to: Int(buffer.frameLength), by: 8) { peak = max(peak, abs(channel[i])) }
            meter(min(1, sqrt(Double(peak) * 2.5)))
        }
    }
}

private enum VoiceMode: Int, CaseIterable {
    case command, ask, guide
    var title: String {
        switch self {
        case .command: tr("Mac komutu", "Mac command", "Comando")
        case .ask: tr("Yapay zekâ", "Ask AI", "Consultar IA")
        case .guide: tr("Ekran rehberi", "Screen guide", "Guía en pantalla")
        }
    }
}

struct VoicePanel: View {
    let store: Store
    @StateObject private var voice = DictationSession()
    @State private var mode = VoiceMode.command
    @State private var answer = ""
    @State private var job: Task<Void, Never>?
    @State private var token = UUID()
    @AppStorage("assistant.language") private var language = "tr-TR"
    @AppStorage("assistant.provider") private var provider: ModelProvider =
        OnDeviceGuide.available ? .apple : .ollama
    @State private var model = ""
    @State private var key = ""
    @State private var guidance: CGPoint?
    @State private var windows: [GuideWindow] = []
    @State private var selected: GuideWindow?
    @State private var jpeg: Data?
    @State private var button: GuideTarget?
    @State private var insertion: (pid: pid_t, app: String, value: String)?
    @State private var proposal: (plan: CommandPlan, labels: [String])?
    @State private var completed = 0
    @State private var runningPlan = false
    @FocusState private var focused: Bool
    private var ready: Bool {
        job == nil && !voice.finishing && !voice.listening
            && !voice.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (mode == .command || (!model.isEmpty && (mode != .guide || jpeg != nil)))
    }
    private func reset() {
        token = UUID()
        proposal = nil
        completed = 0
        runningPlan = false
        job?.cancel()
        job = nil
        voice.stop()
        voice.error = ""
        answer = ""
        guidance = nil
        button = nil
        insertion = nil
        selected = nil
        jpeg = nil
        windows = []
    }
    private func run(_ action: @escaping () async throws -> String) {
        guard job == nil else { return }
        let id = UUID()
        token = id
        answer = ""
        voice.error = ""
        button = nil
        job = Task { @MainActor in
            defer { if token == id { job = nil } }
            do {
                try Task.checkCancellation()
                let value = try await action()
                try Task.checkCancellation()
                if token == id { answer = value }
            } catch { if token == id && !Task.isCancelled { voice.error = error.localizedDescription } }
        }
    }
    private func propose(_ plan: CommandPlan) throws {
        proposal = (plan, try plan.labels(store: store))
        completed = 0
        focused = false
    }
    private func naturalPlan() {
        guard ready, mode == .command else { return }
        insertion = nil
        let question = voice.text
        proposal = nil
        run {
            let plan = try await CommandPlan.suggest(question, config: store.config)
            try Task.checkCancellation()
            try propose(plan)
            return ""
        }
    }
    private func submit() {
        guard ready, proposal == nil else { return }
        insertion = nil
        let query = voice.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let kind = mode
        let source = provider
        let modelName = model
        let data = kind == .guide ? jpeg : nil
        guidance = nil
        run {
            if kind == .command {
                if let plan = try CommandPlan.chained(query, config: store.config) {
                    try propose(plan)
                    return ""
                }
                guard let cmd = VoiceCommand.parse(query, config: store.config) else {
                    throw UtilityError.message(
                        tr(
                            "Komut tanınmadı. Örneklerden birini dene.",
                            "Unknown command. Choose an example.", "Comando desconocido. Prueba un ejemplo."))
                }
                if case .openAndVolume = cmd {
                    try propose(CommandPlan.parse([query], config: store.config))
                    return ""
                }
                if case .typeText(let value) = cmd {
                    guard let app = NSWorkspace.shared.frontmostApplication, app.activationPolicy == .regular
                    else { throw UtilityError.invalid }
                    insertion = (app.processIdentifier, app.localizedName ?? "—", value)
                    return ""
                }
                try Task.checkCancellation()
                return try await VoiceExecutor.run(cmd, store: store)
            }
            UserDefaults.standard.set(modelName, forKey: "assistant.model." + source.rawValue)
            let result = try await source.ask(model: modelName, text: query, image: data)
            try Task.checkCancellation()
            guard kind == .guide else { return result }
            let advice = ScreenAdvice.read(result)
            guidance = advice.point
            return advice.answer
        }
    }
    private func choose(_ win: GuideWindow) {
        voice.stop()
        jpeg = nil
        guidance = nil
        button = nil
        selected = win
        run {
            let image = try await win.still()
            try Task.checkCancellation()
            jpeg = image
            return ""
        }
    }
    private var examples: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(
                tr(
                    "Komutlar Mac’te tanınır. Göndermeden önce metni kontrol et.",
                    "Recognized on this Mac. Check the text before running.",
                    "Reconocimiento local. Revisa el texto antes de ejecutar.")
            ).font(.caption).opacity(0.75)
            HStack {
                ForEach(
                    [
                        tr("25 dakika odak başlat", "Start focus 25", "Iniciar enfoque 25"),
                        tr("Codex limiti", "Codex usage", "Codex cuota"),
                        tr("Safari’yi sola al", "Open Safari", "Abrir Safari"),
                    ], id: \.self
                ) { sample in
                    Button {
                        voice.text = sample
                        focused = true
                    } label: {
                        Text(sample).lineLimit(1).font(.system(size: 11, weight: .medium)).padding(
                            .horizontal, 10
                        ).padding(.vertical, 6).background(.primary.opacity(0.10), in: Capsule()).overlay(
                            Capsule().strokeBorder(.primary.opacity(0.15)))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    private var providerOptions: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Picker("", selection: $provider) {
                    ForEach(ModelProvider.allCases, id: \.self) { p in Text(p.rawValue).tag(p) }
                }.labelsHidden().frame(width: 167)
                if provider != .apple { TextField("Model ID", text: $model).textFieldStyle(.roundedBorder) }
            }
            if !provider.local {
                HStack {
                    SecureField("API Key", text: $key).textFieldStyle(.roundedBorder)
                    Button(tr("Kaydet", "Save", "Guardar")) {
                        do {
                            try provider.storeKey(key)
                            key = ""
                            answer = "✓ Keychain"
                        } catch { voice.error = error.localizedDescription }
                    }.disabled(key.isEmpty)
                    Button(role: .destructive) {
                        do {
                            try provider.storeKey("")
                            key = ""
                            answer = ""
                        } catch { voice.error = error.localizedDescription }
                    } label: {
                        Image(systemName: "trash")
                    }.help(tr("Anahtarı sil", "Delete key", "Borrar clave"))
                }
            }
            Text(
                provider == .apple
                    ? tr(
                        "Bu Mac’te çalışır. Ekran rehberi pencere metnini okur.",
                        "On device. Screen guide uses text recognition.", "Local. La guía reconoce texto.")
                    : provider.local
                        ? tr(
                            "Yerel sunucuyu başlat ve yüklü modelin adını gir.",
                            "Start the local server and enter its loaded model name.",
                            "Inicia el servidor local e introduce el modelo.")
                        : tr(
                            "İstek ve varsa önizleme \(provider.rawValue) servisine gider. API ücreti doğabilir.",
                            "Request and preview go to \(provider.rawValue). API charges may apply.",
                            "Petición y vista previa se envían a \(provider.rawValue). Puede tener coste.")
            )
            .font(.caption).foregroundStyle(provider.local ? Color.secondary : .orange).fixedSize(
                horizontal: false, vertical: true)
        }.disabled(job != nil)
    }
    private var guide: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Button(tr("Pencereleri getir", "List windows", "Ver ventanas")) {
                    run {
                        let list = try await GuideWindow.available()
                        try Task.checkCancellation()
                        windows = list
                        return list.isEmpty ? UtilityError.unavailable.localizedDescription : ""
                    }
                }
                if !windows.isEmpty {
                    Menu(selected?.title ?? tr("Pencere seç", "Select window", "Elegir ventana")) {
                        ForEach(windows) { win in Button(win.title) { choose(win) } }
                    }.lineLimit(1)
                }
                if jpeg != nil {
                    Button {
                        jpeg = nil
                        selected = nil
                        guidance = nil
                        button = nil
                        answer = ""
                    } label: {
                        Image(systemName: "xmark.circle")
                    }
                }
            }.disabled(job != nil)
            if let jpeg, let ns = NSImage(data: jpeg), let selected {
                Image(nsImage: ns).resizable().scaledToFit().overlay {
                    if let point = guidance {
                        GeometryReader { g in
                            Circle().strokeBorder(.cyan, lineWidth: 3).frame(width: 19, height: 19).position(
                                x: g.size.width * point.x, y: g.size.height * point.y)
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: 115)
                if let point = guidance {
                    HStack {
                        Button(tr("Göster", "Show", "Mostrar")) {
                            let old = answer
                            run {
                                try await selected.indicate(point)
                                return old
                            }
                        }
                        if let button {
                            Button(tr("Tıkla · ", "Press · ", "Pulsar · ") + button.label) {
                                run {
                                    try await selected.press(button)
                                    jpegClear()
                                    return tr("Tamamlandı", "Done", "Hecho")
                                }
                            }.lineLimit(1)
                        } else {
                            Button(tr("Hedefi doğrula", "Verify target", "Verificar destino")) {
                                do {
                                    button = try selected.target(at: point)
                                    voice.error = ""
                                } catch { voice.error = error.localizedDescription }
                            }
                        }
                    }.disabled(job != nil)
                }
            }
        }
    }
    private func jpegClear() {
        jpeg = nil
        guidance = nil
        button = nil
        selected = nil
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("", selection: $mode) {
                ForEach(VoiceMode.allCases, id: \.self) { m in Text(m.title).tag(m) }
            }.labelsHidden().pickerStyle(.segmented)
            if mode == .command {
                if proposal == nil { examples.disabled(job != nil || voice.listening || voice.finishing) }
            } else {
                providerOptions
            }
            if mode == .guide { guide }
            HStack(spacing: 9) {
                Button {
                    if voice.listening {
                        voice.finish()
                    } else {
                        job?.cancel()
                        proposal = nil
                        answer = ""
                        job = Task {
                            await voice.start(language)
                            if !Task.isCancelled { job = nil }
                        }
                    }
                } label: {
                    Image(systemName: voice.listening ? "stop.fill" : "mic.fill").font(
                        .system(size: 17, weight: .bold)
                    ).foregroundStyle(.white).frame(width: 38, height: 38).background(
                        voice.listening ? Color.red : Color.indigo, in: Circle())
                }.buttonStyle(.plain).disabled(job != nil || voice.finishing).accessibilityLabel(
                    voice.listening ? tr("Durdur", "Stop", "Detener") : tr("Dinle", "Listen", "Escuchar"))
                TextField(tr("Konuş veya yaz…", "Speak or type…", "Habla o escribe…"), text: $voice.text)
                    .textFieldStyle(.plain).focused($focused).onSubmit {
                        if mode == .command || provider.local { submit() }
                    }.disabled(job != nil || voice.listening || voice.finishing)
                Picker("", selection: $language) {
                    ForEach(["tr-TR", "en-US", "es-ES"], id: \.self) { lang in
                        Text(String(lang.prefix(2)).uppercased()).tag(lang)
                    }
                }.labelsHidden().frame(width: 62).disabled(voice.listening)
                Button(action: submit) { Image(systemName: "arrow.up.circle.fill").font(.title) }.buttonStyle(
                    .plain
                ).disabled(!ready || proposal != nil || (mode != .command && !provider.local))
                    .accessibilityLabel(
                        tr("Gönder", "Send", "Enviar"))
            }.padding(8).background(.primary.opacity(0.09), in: Capsule())
            if mode != .command && !provider.local {
                Button(
                    tr(
                        "\(provider.rawValue) ile paylaş ve gönder", "Share and send to \(provider.rawValue)",
                        "Enviar a \(provider.rawValue)"), action: submit
                ).disabled(!ready)
            }
            if mode == .command, !voice.listening, !voice.finishing {
                if let request = proposal {
                    CommandReview(
                        labels: request.labels, completed: completed, busy: runningPlan,
                        dismiss: {
                            proposal = nil
                            focused = true
                        },
                        confirm: {
                            guard job == nil, !runningPlan, completed == 0 else { return }
                            runningPlan = true
                            run {
                                defer { runningPlan = false }
                                let result = try await request.plan.execute(
                                    store: store, confirmed: request.labels
                                ) { completed = $0 }
                                proposal = nil
                                return result
                            }
                        })
                } else if job == nil {
                    HStack {
                        Button {
                            voice.text = tr(
                                "25 dakika odak başlat sonra Codex limiti", "Start focus 25 then Codex usage",
                                "Iniciar enfoque 25 luego Codex cuota")
                            focused = true
                        } label: {
                            Label(
                                tr("Çok adımlı örnek", "Multi-step example", "Varios pasos"),
                                systemImage: "list.number")
                        }.buttonStyle(.plain)
                        Spacer()
                        if OnDeviceGuide.available {
                            Button(action: naturalPlan) {
                                Label(
                                    tr("Apple ile planla", "Plan with Apple", "Planear con Apple"),
                                    systemImage: "sparkles")
                            }.disabled(!ready)
                        }
                    }.font(.callout)
                }
            }
            if let edit = insertion {
                HStack {
                    Text(edit.app + " · " + edit.value).lineLimit(2)
                    Spacer()
                    Button(tr("İptal", "Cancel", "Cancelar")) { insertion = nil }
                    Button(tr("Seçimi değiştir", "Replace selection", "Reemplazar selección")) {
                        insertion = nil
                        run {
                            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == edit.pid
                            else { throw UtilityError.invalid }
                            return try await VoiceExecutor.run(.typeText(edit.value), store: store)
                        }
                    }
                }
            }
            if voice.listening {
                HStack {
                    Label(
                        tr(
                            "Dinliyorum · bitince durdur", "Listening · tap stop to finish",
                            "Escuchando · pulsa detener"), systemImage: "waveform")
                    Spacer()
                    HStack(spacing: 3) {
                        ForEach(voice.levels.indices, id: \.self) { i in
                            Capsule().frame(width: 3, height: 3 + voice.levels[i] * 19)
                        }
                    }.frame(height: 24).accessibilityHidden(true)
                }.foregroundStyle(.cyan)
            }
            if voice.finishing { ProgressView().progressViewStyle(.linear).tint(.cyan) }
            if job != nil {
                if !runningPlan { ProgressView().progressViewStyle(.linear).tint(.cyan) }
                HStack {
                    Text(tr("İşleniyor…", "Working…", "Procesando…"))
                    Spacer()
                    Button(tr("İptal", "Cancel", "Cancelar")) { reset() }
                }
            }
            if !voice.error.isEmpty {
                Text(voice.error).font(.callout).foregroundStyle(.orange).lineLimit(3).fixedSize(
                    horizontal: false, vertical: true)
            }
            if !answer.isEmpty {
                HStack(alignment: .top) {
                    ScrollView {
                        Text(answer).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    }.frame(height: mode == .guide ? 62 : 94)
                    Button {
                        voice.speak(answer)
                    } label: {
                        Image(systemName: "speaker.wave.2")
                    }.accessibilityLabel(tr("Seslendir", "Read aloud", "Leer"))
                }
            }
        }.onAppear {
            focused = true
            if let draft = store.dokiDraft {
                voice.text = draft
                store.dokiDraft = nil
            }
        }
        .onChange(of: provider, initial: true) { _, p in
            reset()
            key = ""
            model = UserDefaults.standard.string(forKey: "assistant.model." + p.rawValue) ?? p.sample
        }
        #if DEBUG
            .task {
                if CommandLine.arguments.contains("--preview")
                    && CommandLine.arguments.contains("--plan-demo")
                {
                    try? await Task.sleep(for: .milliseconds(95))
                    voice.text = "25 dakika odak başlat sonra Codex limiti"
                    try? await Task.sleep(for: .milliseconds(100))
                    submit()
                }
            }
        #endif
        .onChange(of: voice.text) {
            proposal = nil
            completed = 0
            insertion = nil
            button = nil
            guidance = nil
        }
        .onChange(of: mode) {
            reset()
            key = ""
            voice.text = ""
        }
        .onDisappear {
            reset()
            key = ""
            voice.text = ""
        }
    }
}

private struct CommandReview: View {
    let labels: [String]
    let completed: Int
    let busy: Bool
    let dismiss: () -> Void
    let confirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    tr("Adımları gözden geçir", "Review steps", "Revisar pasos"), systemImage: "list.number"
                ).font(.headline)
                Spacer()
                Text("\(completed) / \(labels.count)").monospacedDigit().foregroundStyle(.secondary)
            }
            if busy { ProgressView(value: Double(completed), total: Double(labels.count)).tint(.cyan) }
            ScrollView {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(labels.indices, id: \.self) { i in
                        HStack(alignment: .top, spacing: 9) {
                            Image(systemName: i < completed ? "checkmark.circle.fill" : "\(i+1).circle.fill")
                                .foregroundStyle(i < completed ? Color.mint : Color.cyan)
                            Text(labels[i]).fixedSize(horizontal: false, vertical: true)
                            Spacer()
                        }
                    }
                }
            }.frame(height: min(150, CGFloat(labels.count) * 26 + 10))
            if !busy {
                HStack {
                    Button(tr("Vazgeç", "Dismiss", "Cancelar"), action: dismiss)
                    Spacer()
                    if completed == 0 {
                        Button(
                            tr("Onayla ve çalıştır", "Approve and run", "Aprobar y ejecutar"), action: confirm
                        ).buttonStyle(.borderedProminent)
                    } else {
                        Text(
                            tr(
                                "Tamamlanan adımlar korundu.", "Completed steps kept.",
                                "Pasos completados guardados.")
                        ).font(.caption)
                    }
                }
            }
        }.padding(12).background(.primary.opacity(0.075), in: RoundedRectangle(cornerRadius: 15))
    }
}
