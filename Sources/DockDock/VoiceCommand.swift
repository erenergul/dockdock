import AppKit

enum VoiceCommand: Equatable {
    case openAndVolume(String, Int)
    case typeText(String)
    case scroll(Int)
    case github, project
    case focus(Int)
    case pause, resume
    case workspace(UUID)
    case volume(Int)
    case music(String)
    case open(String)
    case tile(Widget)
    case query(Widget)
    case meetings(Bool)
    case note(String)
    case reminder(String, Int?)
    case window(String, WindowAction)
    case split(String, String)
    case minimizeAll, latestPDF, copyTranslation

    static func normalize(_ text: String) -> String {
        text.lowercased(with: Locale(identifier: "tr_TR"))
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "ı", with: "i")
            .replacingOccurrences(of: "’", with: "").replacingOccurrences(of: "'", with: "")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
    static func parse(_ input: String, config: Configuration) -> Self? {
        let raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let s = normalize(raw)
        guard !s.isEmpty, raw.count <= 2000 else { return nil }
        if ["asagi kaydir", "scroll down"].contains(s) { return .scroll(-6) }
        if ["yukari kaydir", "scroll up"].contains(s) { return .scroll(6) }
        for prefix in ["buraya yaz ", "yaz ", "type "] {
            if let range = raw.range(
                of: prefix, options: [.anchored, .caseInsensitive], locale: Locale(identifier: "tr_TR"))
            {
                let value = String(raw[range.upperBound...])
                guard !value.isEmpty,
                    !value.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
                else { return nil }
                return .typeText(value)
            }
        }
        if [
            "github actions", "github actions durumu", "github actions neden hata verdi",
            "github derleme durumu", "github derlemesi neden basarisiz oldu",
        ].contains(s) {
            return .github
        }
        if ["dockdock projesini xcodeda ac", "projeyi xcodeda ac", "open project in xcode"].contains(s) {
            return .project
        }
        if let split = s.range(of: " ac ve sesi ") {
            let rest = "sesi " + s[split.upperBound...]
            if !rest.contains(" ac ve "), case .volume(let amount) = parse(rest, config: config) {
                return .openAndVolume(String(s[..<split.lowerBound]), amount)
            }
            return nil
        }
        if let end = [" dakika odak baslat", " dakikalik odak baslat", " dakika odaklan"].first(where: {
            s.hasSuffix($0)
        }) {
            let quantity = String(s.dropLast(end.count))
            let ones = ["", "bir", "iki", "uc", "dort", "bes", "alti", "yedi", "sekiz", "dokuz"]
            let tens = ["", "on", "yirmi", "otuz", "kirk", "elli", "altmis"]
            for minutes in 1...60 {
                let text = [tens[minutes / 10], ones[minutes % 10]].filter { !$0.isEmpty }.joined(
                    separator: " ")
                if quantity == text { return .focus(minutes) }
            }
        }
        let words = s.split(separator: " ").map(String.init)
        let numbers = words.compactMap { Int($0.replacingOccurrences(of: "%", with: "")) }
        if s == "odagi duraklat" || s == "odagi durdur" || s == "pause focus" { return .pause }
        if s == "odaga devam et" || s == "resume focus" { return .resume }
        if s == "odak baslat" || s == "start focus" { return .focus(25) }
        if let n = numbers.first, numbers.count == 1, (1...60).contains(n),
            [
                "\(n) dakika odak baslat", "\(n) dakikalik odak baslat", "\(n) dakika odaklan",
                "start focus \(n)", "iniciar enfoque \(n)",
            ].contains(s)
        {
            return .focus(n)
        }
        if let n = numbers.first, numbers.count == 1, (0...100).contains(n),
            ["sesi yuzde \(n) yap", "sesi %\(n) yap", "sesi \(n) yap", "ses \(n)", "volume \(n)"].contains(s)
        {
            return .volume(n)
        }
        for space in config.spaces {
            let name = normalize(space.name)
            if ["\(name) calisma alanina gec", "\(name) alanina gec", "workspace \(name)"].contains(s) {
                return .workspace(space.id)
            }
        }
        for item in [Widget.codex, .claude, .antigravity] {
            let key = item == .claude ? "claude" : item.rawValue
            if s.hasPrefix(key + " ") || s.hasPrefix(key + "in ") || s.hasPrefix(key + "un ")
                || s.hasPrefix(key + "nin "),
                ["gorev", "kota", "limit", "kalmis", "calisiyor", "tasks", "usage", "cuota"].contains(
                    where: s.contains)
            {
                return .query(item)
            }
        }
        if ["muzigi duraklat", "muzigi durdur", "pause music"].contains(s) { return .music("pause") }
        if ["muzigi baslat", "muzigi cal", "play music"].contains(s) { return .music("play") }
        if ["sonraki sarki", "next song"].contains(s) { return .music("next") }
        if ["onceki sarki", "previous song"].contains(s) { return .music("previous") }
        if ["yarinki toplantilarimi goster", "yarinki toplantilar", "tomorrow meetings"].contains(s) {
            return .meetings(true)
        }
        if ["bugunku toplantilarimi goster", "bugunku toplantilar", "today meetings"].contains(s) {
            return .meetings(false)
        }
        if ["tum pencereleri kucult", "butun pencereleri asagi indir", "minimize all windows"].contains(s) {
            return .minimizeAll
        }
        if s == "son pdfi ac" || s == "indirilenler klasorundeki son pdfi ac" { return .latestPDF }
        if s == "panodaki metni turkceye cevir" || s == "panoyu cevir" { return .copyTranslation }
        for prefix in ["not al ", "not ekle ", "note ", "hatırlat ", "hatırlatıcı ekle ", "remind "] {
            if let range = raw.range(
                of: prefix, options: [.anchored, .caseInsensitive], locale: Locale(identifier: "tr_TR"))
            {
                var body = String(raw[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if prefix.hasPrefix("not") { return body.isEmpty ? nil : .note(body) }
                var due: Int?
                if let word = body.split(separator: " ").first {
                    if word.contains(":") && word.first?.isNumber == true {
                        let pair = word.split(separator: ":", omittingEmptySubsequences: false)
                        guard pair.count == 2, (1...2).contains(pair[0].count), pair[1].count == 2,
                            let hour = Int(pair[0]), let minute = Int(pair[1]), (0..<24).contains(hour),
                            (0..<60).contains(minute)
                        else { return nil }
                        due = hour * 60 + minute
                        body = String(body.dropFirst(word.count)).trimmingCharacters(in: .whitespaces)
                    }
                }
                return body.isEmpty ? nil : .reminder(body, due)
            }
        }
        if s.hasSuffix(" yan yana ac") {
            let names = s.dropLast(" yan yana ac".count).components(separatedBy: " ve ")
            if names.count == 2 { return .split(names[0], names[1]) }
        }
        for (suffix, action) in [
            (" sola al", WindowAction.left), (" saga al", .right), (" ortala", .center),
            (" kucult", .minimize), (" ekrana sigdir", .maximize),
        ] where s.hasSuffix(suffix) {
            return .window(String(s.dropLast(suffix.count)), action)
        }
        if s.hasPrefix("abrir ") { return .open(String(s.dropFirst(6))) }
        if s.hasSuffix(" ac") || s.hasPrefix("open ") {
            let key = s.hasPrefix("open ") ? String(s.dropFirst(5)) : String(s.dropLast(3))
            if let item = Widget.allCases.first(where: {
                normalize($0.title) == key && !$0.isAssistant && $0 != .tool(.assistant)
                    && $0 != .tool(.terminal) && $0 != .tool(.github)
            }) {
                return .tile(item)
            }
            return .open(key)
        }
        return nil
    }
}

@MainActor enum VoiceExecutor {
    static func resolve(_ name: String, store: Store) -> URL? {
        let apps = NSWorkspace.shared.runningApplications.compactMap {
            $0.activationPolicy == .regular ? $0.bundleURL : nil
        }
        let pinned = store.config.spaces.flatMap(\.pins).filter(\.isApp).map(\.url)
        let aliases = [
            "safari": "com.apple.Safari", "codex": "com.openai.codex", "spotify": "com.spotify.client",
            "xcode": "com.apple.dt.Xcode", "finder": "com.apple.finder", "chrome": "com.google.Chrome",
            "terminal": "com.apple.Terminal", "antigravity": "com.google.antigravity",
            "mail": "com.apple.mail",
        ]
        let candidates =
            ([name]
                + ["yi", "yu", "i", "u"].filter { name.hasSuffix($0) }.map { String(name.dropLast($0.count)) })
        for key in candidates {
            if let id = aliases[key], let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            {
                return app
            }
            if let url = (pinned + apps).first(where: {
                VoiceCommand.normalize($0.deletingPathExtension().lastPathComponent) == key
            }) {
                return url
            }
        }
        return nil
    }
    static func applyWindow(_ app: NSRunningApplication, action: WindowAction, all: Bool = false) -> Int {
        guard AXIsProcessTrusted(), !app.isTerminated else { return 0 }
        let owner = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(owner, 0.2)
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(owner, kAXWindowsAttribute as CFString, &result) == .success,
            let windows = result as? [AXUIElement]
        else { return 0 }
        var changed = 0
        for window in windows {
            var origin = CGPoint.zero
            var size = CGSize.zero
            guard
                AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &result) == .success,
                let point = result, CFGetTypeID(point) == AXValueGetTypeID(),
                AXValueGetValue(point as! AXValue, .cgPoint, &origin),
                AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &result) == .success,
                let extent = result, CFGetTypeID(extent) == AXValueGetTypeID(),
                AXValueGetValue(extent as! AXValue, .cgSize, &size)
            else { continue }
            if action.apply(window, frame: CGRect(origin: origin, size: size)) {
                changed += 1
                if !all { break }
            }
        }
        return changed
    }
    static func run(_ command: VoiceCommand, store: Store) async throws -> String {
        try Task.checkCancellation()
        let done = tr("Tamamlandı", "Done", "Hecho")
        let noAccess = UtilityError.message(
            tr(
                "Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik’te DockDock’u etkinleştir.",
                "Enable DockDock in Privacy & Security → Accessibility.", "Activa DockDock en Accesibilidad.")
        )
        func arrange(_ name: String, _ action: WindowAction) async throws {
            guard AXIsProcessTrusted() else { throw noAccess }
            guard let url = resolve(name, store: store) else { throw UtilityError.invalid }
            let app = try await NSWorkspace.shared.openApplication(
                at: url, configuration: NSWorkspace.OpenConfiguration())
            for _ in 0..<12 {
                try Task.checkCancellation()
                if applyWindow(app, action: action) > 0 { return }
                try await Task.sleep(for: .milliseconds(125))
            }
            throw UtilityError.unavailable
        }
        switch command {
        case .scroll(let amount):
            guard AXIsProcessTrusted() else { throw noAccess }
            guard let app = NSWorkspace.shared.frontmostApplication, app.activationPolicy == .regular,
                let event = CGEvent(
                    scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: Int32(amount),
                    wheel2: 0, wheel3: 0)
            else { throw UtilityError.unavailable }
            event.postToPid(app.processIdentifier)
        case .typeText(let value):
            guard AXIsProcessTrusted() else { throw noAccess }
            guard let app = NSWorkspace.shared.frontmostApplication, app.activationPolicy == .regular,
                !["com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty"].contains(
                    app.bundleIdentifier ?? "")
            else { throw UtilityError.invalid }
            let owner = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(owner, 0.3)
            var ref: CFTypeRef?
            guard
                AXUIElementCopyAttributeValue(owner, kAXFocusedUIElementAttribute as CFString, &ref)
                    == .success,
                let element = ref, CFGetTypeID(element) == AXUIElementGetTypeID()
            else { throw UtilityError.unavailable }
            let field = element as! AXUIElement
            guard AXUIElementCopyAttributeValue(field, kAXRoleAttribute as CFString, &ref) == .success,
                let role = ref as? String, [kAXTextFieldRole, kAXTextAreaRole].contains(role)
            else { throw UtilityError.invalid }
            if AXUIElementCopyAttributeValue(field, kAXSubroleAttribute as CFString, &ref) == .success,
                ref as? String == kAXSecureTextFieldSubrole
            {
                throw UtilityError.invalid
            }
            guard
                AXUIElementSetAttributeValue(field, kAXSelectedTextAttribute as CFString, value as CFString)
                    == .success
            else { throw UtilityError.unavailable }
        case .project:
            let picker = NSOpenPanel()
            picker.canChooseDirectories = true
            picker.canChooseFiles = false
            picker.prompt = tr("Xcode’da aç", "Open in Xcode", "Abrir en Xcode")
            guard picker.runModal() == .OK, let folder = picker.url else { throw CancellationError() }
            let package = folder.appendingPathComponent("Package.swift")
            guard FileManager.default.fileExists(atPath: package.path),
                let xcode = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.dt.Xcode")
            else { throw UtilityError.invalid }
            _ = try await NSWorkspace.shared.open(
                [package], withApplicationAt: xcode, configuration: NSWorkspace.OpenConfiguration())
        case .github:
            let repo = UserDefaults.standard.string(forKey: "docktool.github") ?? "erenergul/dockdock"
            return try await LocalUtility.failureReason(repo)
        case .openAndVolume(let name, let percent):
            _ = try await run(.open(name), store: store)
            return try await run(.volume(percent), store: store)
        case .focus(let n):
            var timer = FocusTimer(seconds: n * 60)
            timer.toggle(at: .now)
            store.focus = timer
        case .pause: if store.focus.end != nil { store.toggleFocus() }
        case .resume: if store.focus.end == nil { store.toggleFocus() }
        case .workspace(let id):
            guard store.config.spaces.contains(where: { $0.id == id }) else { throw UtilityError.invalid }
            store.config.selected = id
        case .volume(let n):
            store.audio.refresh()
            guard store.audio.level != nil else { throw UtilityError.unavailable }
            store.audio.volume(Double(n) / 100)
            if !store.audio.message.isEmpty { throw UtilityError.message(store.audio.message) }
        case .open(let name):
            guard let url = resolve(name, store: store), NSWorkspace.shared.open(url) else {
                throw UtilityError.invalid
            }
        case .tile(let widget): store.popover = widget.rawValue
        case .music(let action):
            guard store.media.player != nil else {
                store.popover = Widget.music.rawValue
                return ""
            }
            if action == "next" {
                store.media.update(.next)
            } else if action == "previous" {
                store.media.update(.previous)
            } else if store.media.playing != (action == "play") {
                store.media.update(.toggle)
            }
        case .query(let widget):
            guard let report = store.assistantMonitor.reports[widget], !report.stale(at: .now) else {
                throw UtilityError.unavailable
            }
            let lines =
                report.limits.filter { ($0.reset ?? Date.distantFuture) > Date.now }.map {
                    $0.period + " · " + $0.percent
                } + (report.tasks ?? [])
            return lines.isEmpty
                ? tr("Etkin görev veya kota bilgisi yok.", "No active tasks or quota.", "Sin datos.")
                : lines.joined(separator: "\n")
        case .meetings(let tomorrow):
            store.agenda.refresh()
            guard store.agenda.connected else {
                store.popover = Widget.date.rawValue
                return ""
            }
            let list = store.agenda.upcoming.filter {
                tomorrow
                    ? Calendar.current.isDateInTomorrow($0.start) : Calendar.current.isDateInToday($0.start)
            }
            return list.isEmpty
                ? tr("Yaklaşan toplantı yok.", "No upcoming meetings.", "Sin reuniones.")
                : list.map { $0.caption(showDay: false) + " · " + $0.title }.joined(separator: "\n")
        case .note(let note):
            store.scratch += (store.scratch.isEmpty ? "" : "\n") + note
        case .reminder(let title, let time):
            if !store.reminders.ready { await store.reminders.request() }
            try Task.checkCancellation()
            guard store.reminders.add(title, minuteOfDay: time) else {
                throw UtilityError.message(store.reminders.message)
            }
        case .window(let app, let action): try await arrange(app, action)
        case .split(let first, let second):
            guard let a = resolve(first, store: store), let b = resolve(second, store: store), a != b else {
                throw UtilityError.invalid
            }
            try await arrange(first, .left)
            try Task.checkCancellation()
            try await arrange(second, .right)
        case .minimizeAll:
            guard AXIsProcessTrusted() else { throw noAccess }
            var count = 0
            for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
                try Task.checkCancellation()
                count += applyWindow(app, action: .minimize, all: true)
                await Task.yield()
            }
            return "\(count) " + tr("pencere küçültüldü", "windows minimized", "ventanas minimizadas")
        case .latestPDF:
            let files = try FileManager.default.contentsOfDirectory(
                at: URL.downloadsDirectory,
                includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
                options: .skipsHiddenFiles)
            let file = files.filter {
                $0.pathExtension.lowercased() == "pdf"
                    && (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            }.max { a, b in
                ((try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
                    ?? .distantPast)
                    < ((try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
                        ?? .distantPast)
            }
            guard let file, NSWorkspace.shared.open(file) else { throw UtilityError.unavailable }
        case .copyTranslation:
            guard let value = NSPasteboard.general.string(forType: .string), !value.isEmpty else {
                throw UtilityError.invalid
            }
            store.tools.translation = String(value.prefix(10000))
            store.popover = Widget.tool(.translate).rawValue
        }
        return done
    }
}
