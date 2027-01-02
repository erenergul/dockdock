import AppKit

#if canImport(FoundationModels)
    import FoundationModels

    @available(macOS 26.0, *)
    @Generable
    private struct SuggestedCommands {
        @Guide(
            description:
                "One to five short Mac commands using only the listed patterns, in the requested order. Empty if any part is unsupported."
        )
        var commands: [String]
    }
#endif

struct CommandPlan: Equatable {
    let steps: [VoiceCommand]
    static let limit = 5
    static var unsupported: UtilityError {
        .message(
            tr(
                "Tüm adımları tanıyamadım. En fazla beş komutu “sonra” ile ayır.",
                "Use up to five supported commands separated by “then”.",
                "Separa hasta cinco comandos compatibles con «luego»."))
    }

    // Only accept actions with a preview. In particular, never turn generated
    // text into typing, clicks, a shell command, a URL or an external request.
    init(_ commands: [VoiceCommand]) throws {
        guard (1...Self.limit).contains(commands.count) else { throw Self.unsupported }
        for command in commands {
            switch command {
            case .focus(let n) where (1...60).contains(n): break
            case .volume(let n) where (0...100).contains(n): break
            case .query(let item) where [.codex, .claude, .antigravity].contains(item): break
            case .workspace, .pause, .resume, .meetings, .open, .window, .split, .note, .reminder, .music:
                break
            default: throw Self.unsupported
            }
        }
        steps = commands
    }

    static func parse(_ pieces: [String], config: Configuration) throws -> Self {
        var commands = [VoiceCommand]()
        for part in pieces {
            guard let command = VoiceCommand.parse(part, config: config) else { throw unsupported }
            if case .openAndVolume(let app, let volume) = command {
                commands += [.open(app), .volume(volume)]
            } else {
                commands.append(command)
            }
        }
        return try Self(commands)
    }

    static func chained(_ text: String, config: Configuration) throws -> Self? {
        guard text.count <= 2000 else { throw unsupported }
        let lead = VoiceCommand.normalize(text)
        // Note, reminder and dictated content may contain literal conjunctions.
        let literal = [
            "not al ", "not ekle ", "note ", "hatirlat ", "hatirlatici ekle ", "remind ", "yaz ",
            "buraya yaz ", "type ",
        ].contains { lead.hasPrefix($0) }
        if literal { return nil }
        let segments = text.replacingOccurrences(
            of:
                #"(?i)(?:\s*[,;]\s*(?:(?:ve\s+)?(?:sonra|ardından|ardindan|then|luego)\s+)?|\s+(?:ve\s+)?(?:sonra|ardından|ardindan|then|luego)\s+)"#,
            with: "\n", options: .regularExpression
        ).components(separatedBy: "\n")
        guard segments.count <= limit else { throw unsupported }
        var parts = [String]()
        for segment in segments {
            if let range = segment.range(of: #"(?i)\s+(?:ve|and)\s+"#, options: .regularExpression),
                let first = VoiceCommand.parse(String(segment[..<range.lowerBound]), config: config)
            {
                switch first {
                case .note, .reminder, .typeText: break
                default:
                    parts.append(String(segment[..<range.lowerBound]))
                    parts.append(String(segment[range.upperBound...]))
                    continue
                }
            }
            parts.append(segment)
        }
        guard parts.count > 1 else { return nil }
        return try parse(parts, config: config)
    }

    static func suggest(_ text: String, config: Configuration) async throws -> Self {
        guard !text.isEmpty, text.count <= 1000 else { throw unsupported }
        #if canImport(FoundationModels)
            if #available(macOS 26.0, *), OnDeviceGuide.available {
                let session = LanguageModelSession(
                    instructions: """
                        Translate explicit requests into canonical Mac commands, preserving numbers and app names. Never add actions. If any part is unsupported, return an empty list.
                        Allowed forms: "start focus 25" (minutes 1-60), "pause focus", "resume focus", "volume 30" (percent 0-100), "open Safari", "Safari sola al", "Safari saga al", "Safari ve Codex yan yana ac", "workspace Kod", "Codex usage", "Antigravity usage", "Claude usage", "today meetings", "tomorrow meetings", "play music", "pause music".
                        Example: "Sesi yüzde kırka düşürüp yirmi dakika odaklanalım" gives ["volume 40","start focus 20"].
                        """)
                let result = try await session.respond(
                    to: text, generating: SuggestedCommands.self,
                    options: GenerationOptions(temperature: 0, maximumResponseTokens: 240))
                try Task.checkCancellation()
                return try validateSuggestions(result.content.commands, config: config)
            }
        #endif
        throw unsupported
    }
    static func validateSuggestions(_ strings: [String], config: Configuration) throws -> Self {
        let plan = try parse(strings, config: config)
        for step in plan.steps {
            switch step {
            case .note, .reminder: throw unsupported
            default: break
            }
        }
        return plan
    }
    @MainActor func labels(store: Store) throws -> [String] {
        func app(_ name: String) throws -> String {
            guard let url = VoiceExecutor.resolve(name, store: store) else {
                throw UtilityError.message(
                    tr("Uygulama bulunamadı", "App not found", "No se encontró la app") + " · " + name)
            }
            return url.deletingPathExtension().lastPathComponent
        }
        return try steps.map { cmd in
            switch cmd {
            case .open(let name): return try app(name) + " · " + tr("Aç", "Open", "Abrir")
            case .window(let name, let action): return try app(name) + " · " + action.label
            case .split(let left, let right):
                let a = try app(left)
                let b = try app(right)
                guard a != b else { throw Self.unsupported }
                return "◧ " + a + "  ·  ◨ " + b
            case .workspace(let id):
                guard let name = store.config.spaces.first(where: { $0.id == id })?.name else {
                    throw Self.unsupported
                }
                return tr("Çalışma alanı", "Workspace", "Espacio") + " · " + name
            case .volume(let n): return tr("Ses", "Volume", "Volumen") + " · \(n)%"
            case .focus(let n): return Widget.focus.title + " · \(n) " + tr("dakika", "min", "min")
            case .pause: return tr("Odağı duraklat", "Pause focus", "Pausar enfoque")
            case .resume: return tr("Odağa devam et", "Resume focus", "Reanudar enfoque")
            case .query(let item):
                return item.title + " · " + tr("Görev ve kota", "Tasks and quota", "Tareas y cuota")
            case .meetings(let tomorrow):
                return Widget.date.title + " · "
                    + (tomorrow ? tr("Yarın", "Tomorrow", "Mañana") : tr("Bugün", "Today", "Hoy"))
            case .music(let action):
                return Widget.music.title + " · "
                    + ([
                        "play": tr("Çal", "Play", "Reproducir"), "pause": tr("Duraklat", "Pause", "Pausar"),
                        "next": tr("Sonraki", "Next", "Siguiente"),
                        "previous": tr("Önceki", "Previous", "Anterior"),
                    ][action] ?? action)
            case .note(let value): return Widget.note.title + " · " + value
            case .reminder(let title, let time):
                return Widget.reminders.title + " · "
                    + (time.map { String(format: "%02d:%02d ", $0 / 60, $0 % 60) } ?? "") + title
            default: throw Self.unsupported
            }
        }
    }
    @MainActor func execute(store: Store, confirmed: [String], progress: (Int) -> Void) async throws -> String
    {
        try Task.checkCancellation()
        guard try labels(store: store) == confirmed else { throw Self.unsupported }
        for command in steps {
            switch command {
            case .window, .split:
                guard AXIsProcessTrusted() else {
                    throw UtilityError.message(
                        tr(
                            "Erişilebilirlik izni gerekiyor.", "Allow Accessibility.",
                            "Permite Accesibilidad."))
                }
            case .music:
                guard store.media.player != nil else {
                    throw UtilityError.message(
                        tr(
                            "Önce müzik oynatıcını bağla.", "Connect a player first.",
                            "Conecta un reproductor."))
                }
            case .meetings:
                store.agenda.refresh()
                guard store.agenda.connected else {
                    throw UtilityError.message(
                        tr("Önce takvimi bağla.", "Connect Calendar first.", "Conecta Calendario."))
                }
            default: break
            }
        }
        var output = [String]()
        for (i, step) in steps.enumerated() {
            try Task.checkCancellation()
            progress(i)
            do {
                let result = try await VoiceExecutor.run(step, store: store)
                try Task.checkCancellation()
                output.append(
                    "✓ " + confirmed[i]
                        + (result.isEmpty || result == tr("Tamamlandı", "Done", "Hecho") ? "" : "\n" + result)
                )
                progress(i + 1)
                await Task.yield()
            } catch {
                try Task.checkCancellation()
                throw UtilityError.message(
                    "\(i+1)/\(steps.count) · " + confirmed[i] + " — " + error.localizedDescription)
            }
        }
        return output.joined(separator: "\n")
    }
}
