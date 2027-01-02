import AVFoundation
import AppKit
import Combine
import Speech

enum DokiPanel: Equatable {
    case prompt, review, result
    var height: CGFloat {
        switch self {
        case .prompt: 86
        case .review: 162
        case .result: 148
        }
    }
}

enum DokiPhase: Equatable {
    case off, standby, starting, listening, transcribing, working, review, success, failure
    var panel: DokiPanel? {
        switch self {
        case .off, .standby: nil
        case .starting, .listening, .transcribing, .working: .prompt
        case .review: .review
        case .success, .failure: .result
        }
    }
    var title: String {
        switch self {
        case .off: "Doki"
        case .standby: "Hey Doki"
        case .starting: tr("Hazırlanıyor", "Starting", "Iniciando")
        case .listening: tr("Dinliyorum", "Listening", "Escuchando")
        case .transcribing: tr("Çözümlüyorum", "Transcribing", "Transcribiendo")
        case .working: tr("İşleniyor", "Working", "Procesando")
        case .review: tr("Onay bekliyor", "Review", "Revisar")
        case .success: tr("Tamamlandı", "Done", "Listo")
        case .failure: tr("Dikkat", "Attention", "Atención")
        }
    }
}

@MainActor final class Doki: ObservableObject {
    static var permissionPage: URL? {
        let privacy = "x-apple.systempreferences:com.apple.preference.security?Privacy_"
        if AVCaptureDevice.authorizationStatus(for: .audio) == .denied {
            return URL(string: privacy + "Microphone")
        }
        if SFSpeechRecognizer.authorizationStatus() == .denied {
            return URL(string: privacy + "SpeechRecognition")
        }
        return nil
    }
    static var accessSummary: String {
        let audio = AVCaptureDevice.authorizationStatus(for: .audio)
        let speech = SFSpeechRecognizer.authorizationStatus()
        func label(_ granted: Bool, _ pending: Bool) -> String {
            granted ? "allowed" : pending ? "not requested" : "not allowed"
        }
        return "Microphone " + label(audio == .authorized, audio == .notDetermined) + " · Speech "
            + label(speech == .authorized, speech == .notDetermined)
    }
    private weak var store: Store?
    private let preferences: UserDefaults
    private let voice = DictationSession()
    private let watcher = OptionWatcher()
    private var enabled = false
    private var suspended = false
    private var manual = Set<ObjectIdentifier>()
    private var work: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var epoch = UUID()
    private var boundary = SpeechBoundary()
    @Published private(set) var routines = [DokiRoutine]()
    @Published private(set) var turnCount = 0
    @Published private(set) var voiceApproval = false
    private var conversation = DokiConversation()
    private var expiry: Task<Void, Never>?
    private var choosing = false
    private var decisionText = ""
    private var originalText = ""
    private var heardWake = false
    private var prefixInStream = false
    private var retryCount = 0
    private var started = Date.distantPast
    private var pending: (() async throws -> String)?

    private var language: String { preferences.string(forKey: "assistant.language") ?? "tr-TR" }
    private var canListen: Bool { enabled && !suspended && manual.isEmpty }
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    @Published private(set) var phase = DokiPhase.off {
        didSet {
            guard phase != oldValue else { return }
            if oldValue.panel != phase.panel { present?(phase.panel) }
            updateIndicator()
        }
    }
    @Published private(set) var transcript = ""
    @Published private(set) var result = ""
    @Published private(set) var steps = [String]()
    @Published private(set) var levels = Array(repeating: 0.0, count: 36)
    @Published private(set) var waiting = false
    @Published private(set) var wakeEnabled: Bool
    @Published var doubleOption: Bool {
        didSet {
            preferences.set(doubleOption, forKey: "doki.doubleOption")
            updateWatcher()
        }
    }
    @Published var readResults: Bool {
        didSet {
            preferences.set(readResults, forKey: "doki.speak")
            if !readResults { voice.silence() }
        }
    }
    var present: ((DokiPanel?) -> Void)?
    var indicator: ((Bool, Bool) -> Void)?
    var allowed: (() -> Bool)?
    var panelVisible: Bool { phase.panel != nil }
    private func updateIndicator() {
        let active = phase == .standby && voice.listening
        if waiting != active { waiting = active }
        indicator?(waiting, phase == .listening || (choosing && voice.listening))
    }

    init(store: Store, preferences: UserDefaults = .standard) {
        self.store = store
        self.preferences = preferences
        doubleOption = preferences.object(forKey: "doki.doubleOption") as? Bool ?? true
        readResults = preferences.bool(forKey: "doki.speak")
        wakeEnabled = preferences.bool(forKey: "doki.wake")
        if let data = preferences.data(forKey: "doki.routines"), data.count < 500000,
            let items = try? JSONDecoder().decode([DokiRoutine].self, from: data)
        {
            routines = Array(items.prefix(24))
        }
        voice.requireFinal = { [weak self] in self?.choosing == true }
        voice.keepWaiting = { [weak self] in self?.phase == .standby && self?.wakeEnabled == true }
        voice.partial = { [weak self] in self?.receive($0) }
        voice.ended = { [weak self] in self?.endSpeech($0) }
        voice.stoppedCapturing = { [weak self] in
            guard let self else { return }
            if self.phase == .listening { self.phase = .transcribing } else { self.updateIndicator() }
        }
        voice.meter = { [weak self] in self?.sound($0) }
        watcher.tapped = { [weak self] in self?.activate() }
    }
    func enable() {
        enabled = true
        updateWatcher()
        rearm()
    }
    private func updateWatcher() {
        watcher.enable(enabled && !suspended && doubleOption)
    }
    func setSuspended(_ value: Bool) {
        guard value != suspended else { return }
        suspended = value
        updateWatcher()
        if value {
            clearMemory()
            cancel()
        } else {
            rearm()
        }
    }
    func manualPanel(_ store: Store, visible: Bool) {
        let id = ObjectIdentifier(store)
        if visible {
            manual.insert(id)
            cancel()
        } else {
            manual.remove(id)
            rearm()
        }
    }
    func setWake(_ value: Bool) {
        guard value != wakeEnabled else { return }
        wakeEnabled = value
        preferences.set(value, forKey: "doki.wake")
        retryCount = 0
        if !value && (phase == .standby || heardWake) { cancel() }
        if value { rearm(delay: 0) }
    }

    private func reset() {
        epoch = UUID()
        timer?.cancel()
        timer = nil
        work?.cancel()
        work = nil
        voice.stop()
        voice.text = ""
        transcript = ""
        result = ""
        pending = nil
        choosing = false
        voiceApproval = false
        decisionText = ""
        originalText = ""
        steps = []
        boundary = SpeechBoundary()
        levels = Array(repeating: 0, count: 36)
        heardWake = false
        prefixInStream = false
    }

    func cancel() {
        reset()
        phase = .off
        rearm()
    }
    func activate() {
        guard enabled, !suspended, allowed?() != false else { return }
        switch phase {
        case .listening:
            finishListening()
            return
        case .starting, .transcribing, .working, .review:
            cancel()
            return
        default: break
        }
        store?.popover = nil
        guard canListen else { return }
        reset()
        startRecording(standby: false)
    }
    private func startRecording(standby: Bool) {
        guard canListen else { return }
        phase = standby ? .standby : .starting
        guard phase == (standby ? .standby : .starting) else { return }
        let token = epoch
        started = .now
        work = Task { [weak self] in
            guard let self, token == self.epoch, !Task.isCancelled else { return }
            await self.voice.start(self.language)
            guard token == self.epoch, !Task.isCancelled else { return }
            guard self.voice.listening else {
                if standby {
                    self.wakeEnabled = false
                    self.preferences.set(false, forKey: "doki.wake")
                }
                self.fail(self.voice.error)
                return
            }
            if self.phase == .starting { self.beginCommand() }
            self.updateIndicator()
        }
    }
    private func beginCommand() {
        boundary = SpeechBoundary()
        phase = .listening
        guard phase == .listening else { return }
        voice.renewDeadline()
        timer?.cancel()
        timer = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(130)) } catch { return }
                guard let self, self.phase == .listening else { return }
                if self.boundary.finished(at: self.now) {
                    self.finishListening()
                    return
                }
            }
        }
    }
    private func sound(_ amplitude: Double) {
        guard phase == .listening else { return }
        boundary.sound(amplitude, at: now)
        levels = Array(levels.dropFirst()) + [amplitude]
    }
    private func receive(_ words: String) {
        if choosing {
            decisionText = words
            return
        }
        if phase == .standby {
            guard wakeEnabled, canListen, allowed?() != false, DokiPhrase.command(words) != nil else {
                return
            }
            heardWake = true
            prefixInStream = true
            retryCount = 0
            beginCommand()
            if voice.finishing { phase = .transcribing }
        }
        guard phase == .listening || phase == .transcribing else { return }
        // Recognition can revise earlier partial results. Never execute a
        // command from a stale wake phrase when the final result drops it.
        let command = prefixInStream ? DokiPhrase.command(words) ?? "" : DokiPhrase.cleaned(words)
        guard command != transcript else { return }
        transcript = command
        boundary.lastWord = command.isEmpty ? nil : now
    }
    func finishListening() {
        guard phase == .listening else { return }
        timer?.cancel()
        phase = .transcribing
        voice.finish()
    }
    private func endSpeech(_ error: String?) {
        if choosing {
            choosing = false
            transcript = originalText
            phase = .review
            updateIndicator()
            guard error == nil else {
                cancel()
                return
            }
            switch DokiDecision.read(decisionText) {
            case .accept: confirm()
            case .reject, .unknown: cancel()
            }
            return
        }
        timer?.cancel()
        if phase == .standby {
            if Date().timeIntervalSince(started) < 3 { retryCount += 1 } else { retryCount = 0 }
            if retryCount >= 4 {
                wakeEnabled = false
                preferences.set(false, forKey: "doki.wake")
                fail(error ?? UtilityError.unavailable.localizedDescription)
                return
            }
            phase = .off
            rearm(delay: retryCount > 0 ? 2 : 0.2)
            return
        }
        guard phase == .listening || phase == .transcribing else { return }
        if let error {
            fail(error)
            return
        }
        // A pause after just "Hey Doki" can end a recognition segment.
        if prefixInStream && transcript.isEmpty && phase == .listening {
            prefixInStream = false
            startRecording(standby: false)
            return
        }
        guard !transcript.isEmpty else {
            fail(
                tr(
                    "Seni duyamadım. Tekrar dene.", "No speech detected. Try again.",
                    "No se detectó voz. Inténtalo de nuevo."))
            return
        }
        process()
    }
    private func rearm(delay: Double = 0.55) {
        guard phase == .off, canListen, wakeEnabled else { return }
        timer?.cancel()
        timer = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            guard let self, self.canListen, self.wakeEnabled, self.phase == .off else { return }
            self.startRecording(standby: true)
        }
    }

    private func process() {
        guard let store else { return }
        let input = transcript

        phase = .working
        let token = epoch
        work = Task { [weak self] in
            guard let self, self.epoch == token, !Task.isCancelled else { return }
            do {
                if let item = self.routines.first(where: { $0.matches(input) }) {
                    try self.propose(CommandPlan.parse(item.commands, config: store.config), store: store)
                    return
                }
                let normalized = VoiceCommand.normalize(input)
                if ["ekranima bak", "ekrana bak", "look at my screen", "mira mi pantalla"].contains(where: {
                    normalized == $0 || normalized.hasPrefix($0 + " ") || normalized.hasPrefix($0 + ",")
                }) {
                    try await self.question(input, screen: true)
                    return
                }
                if let plan = try CommandPlan.chained(input, config: store.config) {
                    try self.propose(plan, store: store)
                    return
                }
                if let command = VoiceCommand.parse(input, config: store.config) {
                    if case .openAndVolume = command {
                        try self.propose(CommandPlan.parse([input], config: store.config), store: store)
                        return
                    }
                    if case .typeText = command {
                        self.manualReview(input)
                        return
                    }
                    if self.heardWake || Self.needsReview(command, focusRunning: store.focus.inProgress) {
                        let titles = (try? CommandPlan([command]).labels(store: store)) ?? [input]
                        self.review(titles, spoken: Self.permitsVoice(command)) {
                            try await VoiceExecutor.run(command, store: store)
                        }
                        return
                    }
                    let answer = try await VoiceExecutor.run(command, store: store)
                    try Task.checkCancellation()
                    guard token == self.epoch else { return }
                    let detail = try? CommandPlan([command]).labels(store: store).first
                    self.succeed(answer == tr("Tamamlandı", "Done", "Hecho") ? detail ?? answer : answer)
                    return
                }
                if OnDeviceGuide.available && self.provider == .apple {
                    if let plan = try? await CommandPlan.suggest(input, config: store.config) {
                        try Task.checkCancellation()
                        guard token == self.epoch else { return }
                        try self.propose(plan, store: store)
                        return
                    }
                    try Task.checkCancellation()
                }
                try await self.question(input, screen: false)
            } catch { if token == self.epoch && !Task.isCancelled { self.fail(error.localizedDescription) } }
        }
    }
    static func permitsVoice(_ command: VoiceCommand) -> Bool {
        switch command {
        case .open, .pause, .resume, .music, .focus, .workspace, .query, .meetings: return true
        case .volume(let n): return n <= 65
        default: return false
        }
    }
    func listenForDecision() {
        guard enabled, canListen, phase == .review, voiceApproval, !choosing else { return }
        choosing = true
        decisionText = ""
        originalText = transcript
        transcript = tr(
            "“Evet, devam et” veya “İptal” de", "Say “Yes, proceed” or “Cancel”",
            "Di «Sí, continúa» o «Cancelar»")
        let token = epoch
        phase = .listening
        work = Task { [weak self] in
            guard let self, token == self.epoch else { return }
            await self.voice.start(self.language)
            guard token == self.epoch, self.choosing, !Task.isCancelled else { return }
            if !self.voice.listening {
                self.choosing = false
                self.fail(self.voice.error)
                return
            }
            self.updateIndicator()
            self.timer?.cancel()
            self.timer = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                if self?.choosing == true { self?.finishListening() }
            }
        }
    }
    func languageChanged() { if phase == .standby { cancel() } }
    func clearMemory() {
        expiry?.cancel()
        expiry = nil
        conversation = DokiConversation()
        turnCount = 0
    }
    func remove(_ item: DokiRoutine) {
        routines.removeAll { $0.id == item.id }
        preferences.set(try? JSONEncoder().encode(routines), forKey: "doki.routines")
    }
    func saveRoutine(_ name: String, _ commands: String) throws {
        guard let store else { throw UtilityError.unavailable }
        let item = try DokiRoutine.create(name, commands, config: store.config)
        var next = routines.filter { !$0.matches(item.name) }
        guard next.count < 24 else { throw UtilityError.invalid }
        next.append(item)
        preferences.set(try JSONEncoder().encode(next), forKey: "doki.routines")
        routines = next
    }
    private var provider: ModelProvider {
        ModelProvider(rawValue: preferences.string(forKey: "doki.provider") ?? "") ?? .apple
    }
    private func question(_ text: String, screen: Bool) async throws {
        let source = provider
        let model = preferences.string(forKey: "assistant.model." + source.rawValue) ?? source.sample
        let scope = source.rawValue + " / " + model
        let remember = preferences.bool(forKey: "doki.memory") && !screen
        let prompt = remember ? conversation.prompt(text, scope: scope) : text
        var target: GuideWindow?
        if screen {
            guard let app = NSWorkspace.shared.frontmostApplication,
                let front = try await GuideWindow.available().first(where: {
                    $0.window.owningApplication?.processID == app.processIdentifier
                })
            else { throw UtilityError.unavailable }
            try Task.checkCancellation()
            target = front
        }
        let ask: () async throws -> String = { [weak self, target] in
            guard let self else { throw CancellationError() }
            var image: Data?
            if let target {
                guard
                    target.window.owningApplication?.processID
                        == NSWorkspace.shared.frontmostApplication?.processIdentifier,
                    let current = try await GuideWindow.available().first(where: { $0.id == target.id }),
                    current.title == target.title
                else { throw UtilityError.unavailable }
                try Task.checkCancellation()
                image = try await current.still()
            }
            try Task.checkCancellation()
            let response = try await source.ask(model: model, text: prompt, image: image)
            try Task.checkCancellation()
            if remember, self.preferences.bool(forKey: "doki.memory") {
                self.conversation.add(text, answer: response, scope: scope)
                self.turnCount = self.conversation.count
                self.expiry?.cancel()
                self.expiry = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(600)) } catch { return }
                    self?.clearMemory()
                }
            }
            return screen ? ScreenAdvice.read(response).answer : response
        }
        if target != nil || !source.local || heardWake {
            var labels = [
                scope
                    + (source.local
                        ? " · " + tr("Yerel", "Local", "Local")
                        : " · " + tr("Buluta gönder", "Send to cloud", "Enviar a la nube"))
            ]
            if let target {
                labels.append(tr("Pencere görüntüsü", "Window snapshot", "Captura") + " · " + target.title)
            }
            labels.append(prompt)
            review(labels, action: ask)
        } else {
            let answer = try await ask()
            try Task.checkCancellation()
            succeed(answer)
        }
    }
    static func needsReview(_ command: VoiceCommand, focusRunning: Bool) -> Bool {
        switch command {
        case .query, .pause, .resume, .music, .scroll, .open, .tile, .workspace, .meetings: return false
        case .focus: return focusRunning
        case .volume(let level): return level > 65
        default: return true
        }
    }
    private func manualReview(_ text: String) {
        guard let store else { return }
        store.dokiDraft = text
        cancel()
        store.popover = Widget.tool(.assistant).rawValue
    }
    private func propose(_ plan: CommandPlan, store: Store) throws {
        let labels = try plan.labels(store: store)
        review(labels, spoken: plan.steps.allSatisfy(Self.permitsVoice)) {
            try await plan.execute(store: store, confirmed: labels) { _ in }
        }
    }
    private func review(_ labels: [String], spoken: Bool = false, action: @escaping () async throws -> String)
    {
        voiceApproval = spoken
        steps = labels
        pending = action
        phase = .review
        dismissAfter(45)
    }
    func confirm() {
        guard phase == .review, let action = pending else { return }
        pending = nil
        if choosing {
            choosing = false
            voice.stop()
        }
        timer?.cancel()
        phase = .working
        let token = epoch
        work = Task { [weak self] in
            guard let self, token == self.epoch, !Task.isCancelled else { return }
            do {
                let answer = try await action()
                if token == self.epoch && !Task.isCancelled { self.succeed(answer) }
            } catch { if token == self.epoch && !Task.isCancelled { self.fail(error.localizedDescription) } }
        }
    }
    private func succeed(_ answer: String) {
        guard !answer.isEmpty else {
            cancel()
            return
        }
        result = answer
        phase = .success
        if readResults { voice.speak(answer) }
        dismissAfter(answer.count > 55 ? 12 : 5)
    }
    private func fail(_ message: String) {
        result = message.isEmpty ? UtilityError.unavailable.localizedDescription : message
        phase = .failure
        dismissAfter(9)
    }
    private func dismissAfter(_ seconds: Double) {
        timer?.cancel()
        timer = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(seconds))
                while self?.voice.isSpeaking == true { try await Task.sleep(for: .milliseconds(250)) }
            } catch { return }
            self?.cancel()
        }
    }
    func replay() {
        guard phase == .success else { return }
        if voice.isSpeaking { voice.silence() } else { voice.speak(result) }
        dismissAfter(6)
    }
    #if DEBUG
        func simulate(_ input: String, standby: Bool = false, finish: Bool = true) {
            reset()
            if standby {
                wakeEnabled = true
                enabled = true
                phase = .standby
            } else {
                phase = .listening
            }
            receive(input)
            if standby { enabled = false }
            for n in 0..<36 { sound(0.5 + 0.36 * sin(Double(n) * 0.58)) }
            if finish && phase == .listening { endSpeech(nil) }
        }
    #endif
}
