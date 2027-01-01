import EventKit
import SwiftUI

extension IslandPage {
    static func ordered(_ saved: [String]?) -> [IslandPage] {
        var seen = Set<Self>()
        return ((saved ?? []).compactMap(Self.init(rawValue:)) + allCases).filter { seen.insert($0).inserted }
    }
}
struct IslandOrder: View {
    @ObservedObject var store: Store
    var body: some View {
        DisclosureGroup(tr("Sekme sırası", "Tab order", "Orden de pestañas")) {
            let order = IslandPage.ordered(store.config.islandOrder)
            ForEach(order.indices, id: \.self) { i in
                HStack {
                    Label(order[i].title, systemImage: order[i].symbol)
                    Spacer()
                    ForEach([-1, 1], id: \.self) { step in
                        Button {
                            var changed = order
                            changed.swapAt(i, i + step)
                            store.config.islandOrder = changed.map(\.rawValue)
                        } label: {
                            Image(systemName: step < 0 ? "arrow.up" : "arrow.down")
                        }
                        .disabled(!order.indices.contains(i + step))
                        .accessibilityLabel(
                            step < 0 ? tr("Yukarı", "Up", "Arriba") : tr("Aşağı", "Down", "Abajo"))
                    }
                }
            }
        }
    }
}

struct IslandRecord: Identifiable, Codable, Equatable {
    enum Kind: String, Codable { case snippet, note, todo }
    var id = UUID()
    var kind: Kind
    var name: String
    var body = ""
    var done = false
    var group = ""
}
@MainActor final class IslandLibrary: ObservableObject {
    @Published private(set) var entries: [IslandRecord] = []
    @Published var error = ""
    private let url: URL?
    private var writable = true
    init(url: URL? = URL.applicationSupportDirectory.appending(path: "DockDock/island-items.json")) {
        self.url = CommandLine.arguments.contains("--preview") ? nil : url
        guard let file = self.url, FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            let rows = try JSONDecoder().decode([IslandRecord].self, from: Data(contentsOf: file))
            guard Set(rows.map(\.id)).count == rows.count else { throw CocoaError(.fileReadCorruptFile) }
            entries = rows
        } catch {
            writable = false
            self.error = error.localizedDescription
        }
    }
    func save(_ row: IslandRecord) {
        var rows = entries
        if let index = rows.firstIndex(where: { $0.id == row.id }) {
            rows[index] = row
        } else {
            rows.insert(row, at: 0)
        }
        commit(rows)
    }
    func remove(_ id: UUID) { commit(entries.filter { $0.id != id }) }
    func move(_ id: UUID, before other: UUID) {
        var rows = entries
        guard let i = rows.firstIndex(where: { $0.id == id }),
            let j = rows.firstIndex(where: { $0.id == other }), rows[i].kind == rows[j].kind
        else { return }
        rows.swapAt(i, j)
        commit(rows)
    }
    private func commit(_ rows: [IslandRecord]) {
        guard writable, rows != entries else { return }
        do {
            if let url {
                let dir = url.deletingLastPathComponent()
                try FileManager.default.createDirectory(
                    at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                let staging = dir.appendingPathComponent(".island-" + UUID().uuidString)
                defer { try? FileManager.default.removeItem(at: staging) }
                let data = try JSONEncoder().encode(rows)
                guard
                    FileManager.default.createFile(
                        atPath: staging.path, contents: data, attributes: [.posixPermissions: 0o600])
                else { throw CocoaError(.fileWriteUnknown) }
                if FileManager.default.fileExists(atPath: url.path) {
                    _ = try FileManager.default.replaceItemAt(url, withItemAt: staging)
                } else {
                    try FileManager.default.moveItem(at: staging, to: url)
                }
            }
            entries = rows
            error = ""
        } catch { self.error = error.localizedDescription }
    }
}

struct IslandWriting: View {
    @ObservedObject var library: IslandLibrary
    @ObservedObject var store: Store
    let kind: IslandRecord.Kind
    @State private var selected: UUID?
    @State private var quick = false
    @State private var search = ""
    @State private var copied: UUID?
    @State private var deleting: UUID?
    private var items: [IslandRecord] {
        library.entries.filter {
            $0.kind == kind
                && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)
                    || $0.body.localizedCaseInsensitiveContains(search))
        }
    }
    private func copy(_ text: String, id: UUID) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        copied = id
        Task {
            try? await Task.sleep(for: .seconds(1))
            if copied == id { copied = nil }
        }
    }
    private func edit(_ row: IslandRecord, _ key: WritableKeyPath<IslandRecord, String>) -> Binding<String> {
        Binding(
            get: { library.entries.first { $0.id == row.id }?[keyPath: key] ?? "" },
            set: { value in
                guard var current = library.entries.first(where: { $0.id == row.id }) else { return }
                current[keyPath: key] = value
                library.save(current)
            })
    }
    var body: some View {
        let current = quick && search.isEmpty ? nil : items.first { $0.id == selected } ?? items.first
        VStack(spacing: 6) {
            HStack(spacing: 12) {
                VStack(spacing: 8) {
                    HStack {
                        TextField(tr("Ara", "Search", "Buscar"), text: $search)
                        Button {
                            let item = IslandRecord(kind: kind, name: "")
                            library.save(item)
                            quick = false
                            search = ""
                            selected = item.id
                        } label: {
                            Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(.mint)
                        }
                        .accessibilityLabel(tr("Ekle", "Add", "Añadir"))
                    }
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            if kind == .note && search.isEmpty {
                                Button {
                                    quick = true
                                } label: {
                                    Label(Widget.note.title, systemImage: "bolt.fill")
                                        .foregroundStyle(IslandPage.notes.tint)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                                        .background(
                                            .white.opacity(current == nil ? 0.15 : 0.045),
                                            in: RoundedRectangle(cornerRadius: 10))
                                }
                            }
                            ForEach(items) { item in
                                HStack {
                                    Button {
                                        quick = false
                                        selected = item.id
                                    } label: {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(
                                                item.name.isEmpty
                                                    ? tr("Başlıksız", "Untitled", "Sin título") : item.name
                                            ).fontWeight(.medium)
                                            Text(item.body.isEmpty ? "…" : String(item.body.prefix(60)))
                                                .foregroundStyle(.secondary).font(.caption)
                                        }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                                            .contentShape(Rectangle())
                                    }
                                    if kind == .snippet {
                                        Button {
                                            copy(item.body, id: item.id)
                                        } label: {
                                            Image(systemName: copied == item.id ? "checkmark" : "doc.on.doc")
                                                .frame(width: 23, height: 27)
                                        }
                                        .disabled(item.body.isEmpty).accessibilityLabel(
                                            tr("Kopyala", "Copy", "Copiar"))
                                    }
                                }.padding(8).background(
                                    .white.opacity(item.id == current?.id ? 0.15 : 0.045),
                                    in: RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                }.frame(width: 192)
                Divider()
                if let current {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            TextField(tr("Başlık", "Title", "Título"), text: edit(current, \.name)).font(
                                .headline
                            ).textFieldStyle(.plain)
                            if deleting == current.id {
                                Button(tr("Sil", "Delete", "Eliminar")) {
                                    library.remove(current.id)
                                    deleting = nil
                                }.foregroundStyle(.red)
                                Button(tr("Vazgeç", "Cancel", "Cancelar")) { deleting = nil }
                            } else {
                                Button {
                                    deleting = current.id
                                } label: {
                                    Image(systemName: "trash").foregroundStyle(.secondary)
                                }.accessibilityLabel(tr("Sil", "Delete", "Eliminar"))
                            }
                        }.frame(height: 26)
                        TextEditor(text: edit(current, \.body)).font(.body).scrollContentBackground(.hidden)
                            .padding(6).background(
                                .white.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
                        HStack {
                            Text(tr("Bu Mac’te", "On this Mac", "En este Mac")).font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                copy(current.body, id: current.id)
                            } label: {
                                Label(
                                    copied == current.id
                                        ? tr("Kopyalandı", "Copied", "Copiado")
                                        : tr("Kopyala", "Copy", "Copiar"), systemImage: "doc.on.doc")
                            }.disabled(current.body.isEmpty)
                        }
                    }.id(current.id)
                } else if kind == .note && search.isEmpty {
                    VStack(alignment: .leading) {
                        Text(Widget.note.title).font(.headline)
                        TextEditor(text: $store.scratch).scrollContentBackground(.hidden).padding(6)
                            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "doc.on.doc").font(.largeTitle).foregroundStyle(.mint)
                        Text(
                            search.isEmpty
                                ? tr(
                                    "Sık kullandığın bir metni + ile kaydet.",
                                    "Save a reusable snippet with +.", "Guarda un texto con +.")
                                : tr("Sonuç yok", "No results", "Sin resultados"))
                    }.frame(maxWidth: .infinity)
                }
            }
            if !library.error.isEmpty { Text(library.error).font(.caption).foregroundStyle(.orange) }
        }.padding(.vertical, 6)
    }
}

struct IslandTodo: View {
    @ObservedObject var library: IslandLibrary
    @ObservedObject var book: ReminderBook
    @State private var draft = ""
    @State private var category = ""
    @State private var filter: String?
    @State private var systemList = false
    @State private var deleting: UUID?
    var todos: [IslandRecord] { library.entries.filter { $0.kind == .todo } }
    private func add() {
        let title = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let group = category.trimmingCharacters(in: .whitespacesAndNewlines)
        library.save(IslandRecord(kind: .todo, name: title, group: group))
        filter = group.isEmpty ? nil : group
        draft = ""
    }
    var body: some View {
        let shown = todos.filter { filter == nil || $0.group == filter }
        VStack(spacing: 9) {
            HStack {
                ForEach([false, true], id: \.self) { system in
                    Button {
                        systemList = system
                    } label: {
                        Text(system ? Widget.reminders.title : tr("Yerel liste", "Local list", "Lista local"))
                            .font(.callout.bold())
                            .padding(.horizontal, 10).frame(height: 26).background(
                                .white.opacity(system == systemList ? 0.17 : 0.055), in: Capsule())
                    }
                }
                Spacer()
                if !systemList {
                    Text("\(shown.filter{$0.done}.count) / \(shown.count)").foregroundStyle(.secondary)
                        .monospacedDigit()
                    Menu(filter ?? tr("Tümü", "All", "Todo")) {
                        Button(tr("Tümü", "All", "Todo")) {
                            filter = nil
                            category = ""
                        }
                        ForEach(Set(todos.map(\.group)).filter { !$0.isEmpty }.sorted(), id: \.self) { name in
                            Button(name) {
                                filter = name
                                category = name
                            }
                        }
                    }.frame(width: 115)
                }
            }
            if systemList {
                ScrollView { ReminderPanel(book: book) }
            } else {
                HStack {
                    TextField(tr("Yeni iş", "New task", "Nueva tarea"), text: $draft).onSubmit(add)
                    TextField(tr("Grup", "Group", "Grupo"), text: $category).frame(width: 113).onSubmit(add)
                    Button(action: add) {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(.mint)
                    }.accessibilityLabel(tr("Ekle", "Add", "Añadir"))
                }
                if !library.error.isEmpty { Text(library.error).foregroundStyle(.orange).font(.caption) }
                ScrollView {
                    LazyVStack(spacing: 5) {
                        if shown.isEmpty {
                            Label(
                                tr("Bekleyen iş yok", "All caught up", "Todo al día"),
                                systemImage: "checkmark.circle"
                            ).padding(.top, 44).foregroundStyle(.secondary)
                        }
                        ForEach(shown) { item in
                            HStack {
                                Button {
                                    var row = item
                                    row.done.toggle()
                                    library.save(row)
                                } label: {
                                    Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(.mint).font(.title3)
                                    Text(item.name).strikethrough(item.done).opacity(item.done ? 0.55 : 1)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(item.group).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                if let i = shown.firstIndex(of: item), i > 0 {
                                    Button {
                                        library.move(item.id, before: shown[i - 1].id)
                                    } label: {
                                        Image(systemName: "arrow.up")
                                    }.accessibilityLabel(tr("Yukarı", "Move up", "Subir"))
                                }
                                if deleting == item.id {
                                    Button(tr("Sil", "Delete", "Eliminar")) {
                                        library.remove(item.id)
                                        if shown.count == 1 { filter = nil }
                                        deleting = nil
                                    }.foregroundStyle(.red)
                                    Button(tr("Vazgeç", "Cancel", "Cancelar")) { deleting = nil }
                                } else {
                                    Button {
                                        deleting = item.id
                                    } label: {
                                        Image(systemName: "trash").foregroundStyle(.secondary)
                                    }.accessibilityLabel(tr("Sil", "Delete", "Eliminar"))
                                }
                            }.padding(9).background(
                                .white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
        }.padding(.vertical, 6)
    }
}

enum MeetingLink {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    static func find(_ sources: [String?]) -> URL? {
        guard let detector else { return nil }
        let domains = [
            "meet.google.com", "zoom.us", "zoom.com", "teams.microsoft.com", "teams.live.com", "webex.com",
        ]
        for raw in sources.compactMap({ $0 }) {
            let source = String(raw.prefix(16384))
            for match in detector.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                guard let url = match.url, url.scheme == "https", let host = url.host?.lowercased(),
                    url.user == nil, url.password == nil,
                    url.port == nil || url.port == 443, url.path.count > 1
                else { continue }
                if domains.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return url }
            }
        }
        return nil
    }
}

struct IslandAgenda: View {
    @ObservedObject var agenda: Agenda
    @ObservedObject var book: ReminderBook
    var body: some View {
        HStack(spacing: 12) {
            CalendarPanel(agenda: agenda)
            Divider()
            VStack(alignment: .leading, spacing: 12) {
                Label(Widget.reminders.title, systemImage: "checklist").font(.callout.bold())
                if book.ready {
                    ScrollView {
                        ForEach(book.items.prefix(20), id: \.calendarItemIdentifier) { item in
                            Button {
                                book.complete(item)
                            } label: {
                                HStack(alignment: .top) {
                                    Image(systemName: "circle").foregroundStyle(.mint)
                                    Text(item.title ?? "").lineLimit(2)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.disabled(!item.calendar.allowsContentModifications).padding(.vertical, 3)
                        }
                        if book.items.isEmpty {
                            Text(tr("Liste boş", "Empty list", "Lista vacía")).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Button(tr("Bağlan", "Connect", "Conectar")) { Task { await book.request() } }.buttonStyle(
                        .bordered)
                    if !book.message.isEmpty { Text(book.message).font(.caption) }
                    Spacer()
                }
            }.frame(height: 240)
        }.onAppear { book.refresh() }
    }
}

struct SprintPlan: Codable, Equatable {
    let focus: Int
    let rest: Int
    let rounds: Int
    var round = 1
    var resting = false
    var valid: Bool {
        (1...90).contains(focus) && (1...30).contains(rest) && (1...12).contains(rounds)
            && (1...rounds).contains(round)
    }
}
struct SprintOptions: View {
    @ObservedObject var store: Store
    @State private var work = 25
    @State private var rest = 5
    @State private var rounds = 4
    var body: some View {
        let timer = store.focus
        VStack(spacing: 10) {
            Divider()
            if let plan = timer.plan {
                HStack {
                    Image(systemName: plan.resting ? "cup.and.saucer.fill" : "timer").foregroundStyle(.orange)
                    Text(plan.resting ? tr("Mola", "Break", "Descanso") : IslandPage.focus.title)
                    Text("\(plan.round) / \(plan.rounds)").monospacedDigit()
                    Spacer()
                    Button {
                        store.focus.advance(at: Date())
                    } label: {
                        Label(tr("Atla", "Skip", "Saltar"), systemImage: "forward.end.fill").padding(8)
                            .background(.white.opacity(0.12), in: Capsule())
                    }
                }
            } else {
                if !timer.inProgress {
                    HStack(spacing: 12) {
                        Image(systemName: "timer")
                        Slider(
                            value: Binding(
                                get: { timer.duration }, set: { store.focus = FocusTimer(seconds: Int($0)) }),
                            in: 1...3600
                        )
                        .tint(IslandPage.focus.tint).accessibilityLabel(tr("Süre", "Duration", "Duración"))
                        Stepper(
                            value: Binding(
                                get: { Int(timer.duration) / 60 },
                                set: {
                                    store.focus = FocusTimer(
                                        seconds: max(1, $0 * 60 + Int(timer.duration) % 60))
                                }), in: 0...60
                        ) {
                            Text("\(Int(timer.duration)/60) " + tr("dk", "min", "min")).monospacedDigit()
                        }.fixedSize()
                        Stepper(
                            value: Binding(
                                get: { Int(timer.duration) % 60 },
                                set: {
                                    store.focus = FocusTimer(
                                        seconds: max(1, Int(timer.duration) / 60 * 60 + $0))
                                }), in: 0...59
                        ) {
                            Text("\(Int(timer.duration)%60) " + tr("sn", "s", "s")).monospacedDigit()
                        }.fixedSize().disabled(timer.duration >= 3600)
                    }
                }
                HStack(spacing: 14) {
                    Stepper("\(work) " + tr("dk odak", "min focus", "min foco"), value: $work, in: 1...90)
                    Stepper("\(rest) " + tr("dk mola", "min break", "min pausa"), value: $rest, in: 1...30)
                    Stepper("\(rounds) " + tr("tur", "rounds", "rondas"), value: $rounds, in: 1...12)
                    Button {
                        store.focus = .pomodoro(.init(focus: work, rest: rest, rounds: rounds), now: .now)
                    } label: {
                        Label("Pomodoro", systemImage: "play.fill").font(.callout.bold()).padding(9)
                            .background(.orange.opacity(0.20), in: Capsule())
                    }
                }.disabled(timer.inProgress)
            }
        }.font(.callout).padding(.horizontal, 10)
    }
}

struct IslandSeek: View {
    @ObservedObject var media: MusicSession
    @State private var dragging = false
    @State private var progress = 0.0
    static func text(_ time: Double) -> String {
        let seconds = Int(max(0, min(86400, time)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
    var body: some View {
        if media.duration > 0 {
            TimelineView(.periodic(from: .now, by: 1)) { tick in
                let value = min(
                    media.duration,
                    media.position
                        + (media.playing ? max(0, tick.date.timeIntervalSince(media.sampleTime)) : 0))
                HStack {
                    Text(Self.text(dragging ? progress : value))
                    Slider(
                        value: Binding(get: { dragging ? progress : value }, set: { progress = $0 }),
                        in: 0...media.duration
                    ) { editing in
                        if editing { progress = value }
                        dragging = editing
                        if !editing { media.update(seek: progress) }
                    }.tint(IslandPage.music.tint)
                    Text(Self.text(media.duration))
                }.monospacedDigit().font(.caption)
            }
        }
    }
}

struct IslandActivity: Equatable {
    var page: IslandPage
    var left: String
    var right: String
    @MainActor static func active(store: Store, now: Date) -> [Self] {
        var result: [Self] = []
        let count = IslandPage.taskCount(store.assistantMonitor.reports)
        if store.focus.inProgress {
            result.append(
                .init(
                    page: .focus,
                    left: count > 0
                        ? "◈ \(count)"
                        : store.focus.plan?.resting == true
                            ? tr("Mola", "Break", "Pausa") : IslandPage.focus.title,
                    right: store.focus.text(at: now)))
        }
        if let event = store.agenda.upcoming.first(where: {
            !$0.allDay && $0.end > now && $0.start.timeIntervalSince(now) <= 3600
        }) {
            let minutes = Int(ceil(event.start.timeIntervalSince(now) / 60))
            result.append(
                .init(
                    page: .calendar, left: Widget.date.title,
                    right: minutes > 0 ? "\(minutes)" + tr(" dk", "m", " min") : tr("Şimdi", "Now", "Ahora")))
        }
        if count > 0 && !store.focus.inProgress {
            result.append(.init(page: .tasks, left: "◈ \(count)", right: IslandPage.tasks.title))
        }
        let feeds = store.islandFeeds
        if let game = feeds.match, !feeds.errors.contains(.scores) {
            result.append(.init(page: .scores, left: game.home + "·" + game.away, right: game.score))
        }
        if let quote = feeds.quote, !feeds.errors.contains(.markets) {
            result.append(
                .init(page: .markets, left: quote.symbol, right: String(format: "%+.1f%%", quote.change)))
        }
        if store.media.playing {
            result.append(.init(page: .music, left: "♫", right: IslandPage.music.title))
        }
        return result
    }
}
struct IslandRotation {
    var page: IslandPage?
    var last = Date.distantPast
    mutating func select(_ list: [IslandActivity], rotate: Bool, at time: Date) -> IslandActivity? {
        guard !list.isEmpty else {
            page = nil
            return nil
        }
        guard rotate, let index = list.firstIndex(where: { $0.page == page }) else {
            page = list[0].page
            last = time
            return list[0]
        }
        if time.timeIntervalSince(last) >= 15 {
            last = time
            let next = list[(index + 1) % list.count]
            page = next.page
            return next
        }
        return list[index]
    }
}
