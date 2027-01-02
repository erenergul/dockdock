import EventKit
import SwiftUI

@MainActor final class ReminderBook: ObservableObject {
    private let events = EKEventStore()
    private var generation = 0
    @Published private(set) var items: [EKReminder] = []
    @Published private(set) var ready = false
    @Published private(set) var loading = false
    @Published var message = ""
    var preview: Bool { CommandLine.arguments.contains("--preview") }
    func request() async {
        guard !preview else { return }
        do {
            if try await events.requestFullAccessToReminders() {
                refresh()
            } else {
                message = tr(
                    "Anımsatıcılar izni verilmedi.", "Reminders access denied.", "Sin acceso a Recordatorios."
                )
            }
        } catch { message = error.localizedDescription }
    }
    func refresh() {
        guard !preview else { return }
        ready = EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
        guard ready else {
            clear()
            return
        }
        guard !loading else { return }
        generation += 1
        let ticket = generation
        loading = true
        let query = events.predicateForIncompleteReminders(
            withDueDateStarting: nil, ending: nil, calendars: nil)
        events.fetchReminders(matching: query) { [weak self] reminders in
            Task { @MainActor in
                guard let self, self.generation == ticket else { return }
                self.loading = false
                self.items = (reminders ?? []).sorted {
                    let a = $0.dueDateComponents?.date ?? .distantFuture
                    let b = $1.dueDateComponents?.date ?? .distantFuture
                    if a != b { return a < b }
                    return ($0.creationDate ?? .distantPast) > ($1.creationDate ?? .distantPast)
                }
                self.message =
                    reminders == nil
                    ? tr(
                        "Liste yüklenemedi.", "Could not load reminders.",
                        "No se pudieron cargar los recordatorios.") : ""
            }
        }
    }
    func clear() {
        generation += 1
        loading = false
        items = []
        ready = false
    }
    func add(_ title: String, minuteOfDay: Int? = nil) -> Bool {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, ready, let calendar = events.defaultCalendarForNewReminders() else {
            message = tr(
                "Yazılabilir bir varsayılan liste gerekli.", "Choose a writable default list.",
                "Elige una lista predeterminada editable.")
            return false
        }
        let item = EKReminder(eventStore: events)
        item.calendar = calendar
        item.title = name
        if let minuteOfDay {
            let match = DateComponents(hour: minuteOfDay / 60, minute: minuteOfDay % 60)
            guard (0..<1440).contains(minuteOfDay),
                let date = Calendar.current.nextDate(after: .now, matching: match, matchingPolicy: .nextTime)
            else { return false }
            item.dueDateComponents = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: date)
            item.addAlarm(EKAlarm(absoluteDate: date))
        }
        return save(item)
    }
    func complete(_ item: EKReminder) {
        guard ready, !item.isCompleted else { return }
        item.isCompleted = true
        if !save(item) { item.rollback() }
    }
    private func save(_ item: EKReminder) -> Bool {
        do {
            try events.save(item, commit: true)
            loading = false
            refresh()
            return true
        } catch {
            message = error.localizedDescription
            return false
        }
    }
}
struct ReminderFace: View {
    @ObservedObject var book: ReminderBook
    let vertical: Bool
    let size: CGFloat
    var body: some View {
        Image(systemName: "checklist").font(.system(size: size * 0.45))
        if !vertical {
            VStack(alignment: .leading, spacing: 2) {
                Text(Widget.reminders.title)
                Text(
                    book.ready
                        ? tr(
                            "\(book.items.count) açık", "\(book.items.count) open",
                            "\(book.items.count) pendientes") : tr("Bağlan", "Connect", "Conectar")
                ).opacity(0.7)
            }
        }
    }
}
struct ReminderPanel: View {
    @ObservedObject var book: ReminderBook
    @State private var draft = ""
    private func add() { if book.add(draft) { draft = "" } }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if book.ready {
                HStack {
                    TextField(tr("Yeni anımsatıcı", "New reminder", "Nuevo recordatorio"), text: $draft)
                        .onSubmit(add)
                    Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2) }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityLabel(tr("Ekle", "Add", "Añadir"))
                    Button {
                        book.refresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }.accessibilityLabel(tr("Yenile", "Refresh", "Actualizar"))
                }
                if book.loading { ProgressView().controlSize(.small) }
                if book.items.isEmpty && !book.loading && book.message.isEmpty {
                    Label(
                        tr("Bekleyen iş yok", "All caught up", "Todo al día"), systemImage: "checkmark.circle"
                    ).padding()
                }
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(book.items, id: \.calendarItemIdentifier) { reminder in
                            HStack(spacing: 10) {
                                Button {
                                    book.complete(reminder)
                                } label: {
                                    Image(systemName: "circle").font(.title2).foregroundStyle(
                                        Color(cgColor: reminder.calendar.cgColor))
                                }.disabled(!reminder.calendar.allowsContentModifications)
                                    .accessibilityLabel(
                                        tr("Tamamla", "Complete", "Completar") + " " + (reminder.title ?? ""))
                                VStack(alignment: .leading) {
                                    Text(reminder.title ?? "—").lineLimit(2)
                                    Text(reminder.calendar.title).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if let due = reminder.dueDateComponents?.date {
                                    Text(due, format: .dateTime.day().month(.abbreviated)).font(.caption)
                                        .foregroundStyle(
                                            due < Calendar.current.startOfDay(for: .now)
                                                ? Color.orange : Color.secondary)
                                }
                            }.padding(9).background(
                                .primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }.frame(height: min(260, CGFloat(book.items.count) * 60))
            } else {
                Text(
                    tr(
                        "Bekleyen işlerini görüntüle, ekle ve tamamla. Erişim için macOS onayı gerekir.",
                        "View, add and complete reminders. Requires macOS permission.",
                        "Consulta, añade y completa recordatorios. Requiere permiso de macOS.")
                ).fixedSize(horizontal: false, vertical: true)
                Button(tr("Anımsatıcıları bağla", "Connect Reminders", "Conectar Recordatorios")) {
                    Task { await book.request() }
                }.buttonStyle(.borderedProminent)
            }
            if !book.message.isEmpty { Text(book.message).font(.callout).foregroundStyle(.orange) }
        }.onAppear { book.refresh() }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in book.refresh()
            }
    }
}
