import AVFoundation
import SwiftUI

struct DokiRoutine: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var commands: [String]
    static func create(_ title: String, _ source: String, config: Configuration) throws -> Self {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = source.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !VoiceCommand.normalize(clean).isEmpty, clean.count <= 80, source.count <= 2000 else {
            throw UtilityError.invalid
        }
        _ = try CommandPlan.parse(lines, config: config)
        return Self(name: clean, commands: lines)
    }
    func matches(_ text: String) -> Bool { VoiceCommand.normalize(name) == VoiceCommand.normalize(text) }
}

struct DokiConversation {
    private var sessions: [String: [String]] = [:]
    private var last: Date?
    var count: Int { sessions.values.reduce(0) { $0 + $1.count } }
    mutating func prompt(_ input: String, scope: String, now: Date = .now) -> String {
        if let last, now.timeIntervalSince(last) > 600 { self = Self() }
        guard let entries = sessions[scope], !entries.isEmpty else { return input }
        return String(entries.joined(separator: "\n").suffix(max(0, 3190 - input.count))) + "\nUser: " + input
    }
    mutating func add(_ input: String, answer: String, scope: String, now: Date = .now) {
        if sessions[scope] == nil { sessions = [:] }
        var items = sessions[scope] ?? []
        items.append("User: " + String(input.prefix(480)) + "\nAssistant: " + String(answer.prefix(920)))
        sessions[scope] = Array(items.suffix(3))
        last = now
    }
}

enum DokiDecision {
    case accept, reject, unknown
    static func read(_ text: String) -> Self {
        let key = VoiceCommand.normalize(text).replacingOccurrences(of: ",", with: "")
        switch key {
        case "evet devam et", "onayliyorum", "yes proceed", "si continua": return .accept
        case "iptal", "vazgec", "hayir", "no", "cancel", "cancelar": return .reject
        default: return .unknown
        }
    }
}

struct DokiOptions: View {
    @ObservedObject var doki: Doki
    @AppStorage("doki.voice") private var selection = ""
    @AppStorage("doki.rate") private var rate = Double(AVSpeechUtteranceDefaultSpeechRate)
    @AppStorage("assistant.language") private var language = "tr-TR"
    @AppStorage("doki.provider") private var provider = ModelProvider.apple
    @AppStorage("doki.memory") private var memory = false
    @State private var name = ""
    @State private var instructions = ""
    @State private var issue = ""
    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var model = ""
    @State private var expanded = false
    var body: some View {
        DisclosureGroup(
            tr("Dil, ses ve model", "Language, voice and model", "Idioma, voz y modelo"),
            isExpanded: $expanded
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Picker(tr("Dil", "Language", "Idioma"), selection: $language) {
                        ForEach(["tr-TR", "en-US", "es-ES"], id: \.self) { Text($0).tag($0) }
                    }.frame(width: 148)
                    Picker(tr("Ses", "Voice", "Voz"), selection: $selection) {
                        Text(tr("Sistem", "System", "Sistema")).tag("")
                        ForEach(
                            voices.filter { $0.language.hasPrefix(String(language.prefix(2))) },
                            id: \.identifier
                        ) { v in Text(v.name + " · " + v.language).tag(v.identifier) }
                    }
                }
                HStack {
                    Text(tr("Hız", "Speed", "Velocidad"))
                    Slider(value: $rate, in: 0.35...0.62, step: 0.01)
                    Text(rate, format: .number.precision(.fractionLength(2))).monospacedDigit()
                }
                HStack {
                    Picker(tr("Sorular", "Questions", "Preguntas"), selection: $provider) {
                        ForEach(ModelProvider.allCases, id: \.self) { item in Text(item.rawValue).tag(item) }
                    }
                    if provider != .apple {
                        TextField("Model ID", text: $model).textFieldStyle(.roundedBorder)
                        Button(tr("Kaydet", "Save", "Guardar")) {
                            UserDefaults.standard.set(model, forKey: "assistant.model." + provider.rawValue)
                            doki.clearMemory()
                        }.disabled(model.isEmpty)
                    }
                }.onChange(of: provider, initial: true) { old, p in
                    model = UserDefaults.standard.string(forKey: "assistant.model." + p.rawValue) ?? p.sample
                    if old != p { doki.clearMemory() }
                }
                if !provider.local {
                    Text(
                        tr(
                            "API anahtarını Asistan panelinden kaydet. Gönderilecek soruyu ve varsa sohbet geçmişini her seferinde onaylarsın.",
                            "Save the API key in Assistant. Each request including any conversation history requires approval.",
                            "Guarda la clave en Asistente. Confirma cada envío con su historial.")
                    ).font(.caption).foregroundStyle(.orange)
                }
                HStack {
                    Toggle(
                        tr(
                            "Son üç yanıtı anımsa · 10 dk", "Remember three turns · 10 min",
                            "Recordar tres turnos · 10 min"), isOn: $memory
                    ).onChange(of: memory) { _, _ in doki.clearMemory() }
                    Spacer()
                    Button(tr("Unut", "Forget", "Olvidar")) { doki.clearMemory() }.disabled(
                        doki.turnCount == 0)
                }
                Text(
                    tr(
                        "“Ekranıma bak” deyip sorunu sor. Ön plandaki pencereyi kullanmadan önce Doki onay ister.",
                        "Say “Look at my screen” followed by a question. Doki asks before using the front window.",
                        "Di «Mira mi pantalla» y tu pregunta. Confirma antes de usar la ventana.")
                ).font(.caption).foregroundStyle(.secondary)
            }.padding(.top, 8)
        }.onChange(of: expanded) { _, v in
            if v && voices.isEmpty { voices = AVSpeechSynthesisVoice.speechVoices() }
        }
        .onChange(of: language) { _, _ in
            selection = ""
            doki.languageChanged()
        }
        DisclosureGroup(tr("Kişisel komutlar", "Personal commands", "Comandos personales")) {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(doki.routines) { r in
                    HStack {
                        Button(r.name) {
                            name = r.name
                            instructions = r.commands.joined(separator: "\n")
                        }
                        Spacer()
                        Button(role: .destructive) {
                            doki.remove(r)
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
                TextField(tr("Çalışmaya başlayalım", "Start work", "Empezar a trabajar"), text: $name)
                    .textFieldStyle(.roundedBorder)
                Text(
                    tr(
                        "Her satıra bir komut yaz. En fazla beş adım ekle.",
                        "One command per line, up to five steps.", "Una orden por línea, hasta cinco pasos.")
                ).font(.caption)
                TextEditor(text: $instructions).font(.body).frame(height: 85).border(.secondary.opacity(0.3))
                HStack {
                    Button(tr("Örnek", "Example", "Ejemplo")) {
                        name = tr("Çalışmaya başlayalım", "Start work", "Empezar a trabajar")
                        instructions = tr(
                            "Safari aç\nCodex aç\n25 dakika odak başlat",
                            "Open Safari\nOpen Codex\nStart focus 25",
                            "Open Safari\nOpen Codex\nStart focus 25")
                    }
                    Spacer()
                    Button(tr("Kaydet", "Save", "Guardar")) {
                        do {
                            try doki.saveRoutine(name, instructions)
                            issue = ""
                            name = ""
                            instructions = ""
                        } catch { issue = error.localizedDescription }
                    }.disabled(name.isEmpty || instructions.isEmpty)
                }
                if !issue.isEmpty { Text(issue).foregroundStyle(.orange).font(.caption) }
            }.padding(.top, 9)
        }
    }
}
