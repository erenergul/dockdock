import SwiftUI

struct MonthGrid {
    let calendar: Calendar
    let month: Date
    let days: [Date]
    let labels: [String]

    init(_ date: Date, calendar: Calendar = .current) {
        self.calendar = calendar
        let first = calendar.dateInterval(of: .month, for: date)!.start
        month = first
        let offset = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        days = (0..<42).compactMap { calendar.date(byAdding: .day, value: $0 - offset, to: first) }
        let names = calendar.shortStandaloneWeekdaySymbols
        labels = (0..<7).map { names[($0 + calendar.firstWeekday - 1) % 7] }
    }

    func events(_ meetings: [Agenda.Meeting], on date: Date) -> [Agenda.Meeting] {
        guard let day = calendar.dateInterval(of: .day, for: date) else { return [] }
        return meetings.filter {
            $0.start < day.end && ($0.end > day.start || $0.start >= day.start)
        }
    }
}

struct CalendarPanel: View {
    @ObservedObject var agenda: Agenda
    @State private var selected = Date()
    @State private var owner = UUID()
    @State private var week = true
    @Environment(\.colorScheme) private var scheme
    private var accent: Color { Color(hex: scheme == .dark ? 0xff8286 : 0xb42741) }
    private let calendar = Calendar.current

    var body: some View {
        let grid = MonthGrid(selected, calendar: calendar)
        let list = week ? agenda.upcoming : grid.events(agenda.monthEvents, on: selected)
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text(grid.month, format: .dateTime.month(.wide).year())
                        .font(.system(size: 17, weight: .bold, design: .rounded)).lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer()
                    nav(-1)
                    Button(tr("Bugün", "Today", "Hoy")) { select(Date()) }
                        .buttonStyle(.plain).font(.callout.weight(.semibold)).foregroundStyle(accent)
                    nav(1)
                }.frame(height: 28)
                Grid(horizontalSpacing: 4, verticalSpacing: 3) {
                    GridRow {
                        ForEach(0..<7, id: \.self) { i in
                            Text(grid.labels[i]).font(.system(size: 11, weight: .semibold))
                                .lineLimit(1).minimumScaleFactor(0.7).opacity(0.6).frame(
                                    width: 32, height: 20)
                        }
                    }
                    ForEach(0..<6, id: \.self) { row in
                        GridRow {
                            ForEach(0..<7, id: \.self) { col in
                                let date = grid.days[row * 7 + col]
                                day(date, marked: !grid.events(agenda.monthEvents, on: date).isEmpty)
                            }
                        }
                    }
                }
            }.frame(width: 248)
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text(
                        week
                            ? tr("Gelecek 7 gün", "Next 7 days", "Próximos 7 días")
                            : selected.formatted(.dateTime.day().month(.wide))
                    )
                    .font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer()
                    Button {
                        if !week { select(Date()) }
                        week.toggle()
                    } label: {
                        Image(systemName: week ? "calendar.day.timeline.left" : "calendar.badge.clock")
                            .frame(width: 24, height: 24).contentShape(Rectangle())
                    }.buttonStyle(.plain).help(
                        week
                            ? tr("Seçili gün", "Selected day", "Día elegido")
                            : tr("Gelecek 7 gün", "Next 7 days", "Próximos 7 días"))
                }
                if !agenda.connected || list.isEmpty {
                    VStack(spacing: 10) {
                        Image(
                            systemName: agenda.connected
                                ? "calendar.badge.checkmark" : "calendar.badge.plus"
                        )
                        .font(.system(size: 26)).foregroundStyle(accent)
                        Text(
                            !agenda.connected
                                ? (agenda.message.isEmpty
                                    ? tr(
                                        "Etkinliklerini burada görmek için takvimini bağla.",
                                        "Connect Calendar to see your events here.",
                                        "Conecta Calendario para ver tus eventos.") : agenda.message)
                                : tr("Planlanmış etkinlik yok.", "No scheduled events.", "No hay eventos.")
                        )
                        .font(.callout).opacity(0.8).multilineTextAlignment(.center).fixedSize(
                            horizontal: false, vertical: true)
                        if !agenda.connected {
                            Button(tr("Takvimi bağla", "Connect Calendar", "Conectar Calendario")) {
                                agenda.connect()
                            }
                            .buttonStyle(.bordered)
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(list) { event in
                                HStack(spacing: 8) {
                                    Capsule().fill(event.color).frame(width: 3, height: 32)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(event.title).fontWeight(.semibold).lineLimit(1).help(
                                            event.title)
                                        Text(event.caption(showDay: week)).font(.caption).opacity(0.72)
                                        if let place = event.place, !place.isEmpty, event.link == nil {
                                            Text(place).font(.caption).lineLimit(1).foregroundStyle(
                                                .secondary)
                                        }
                                        if let url = event.link {
                                            Link(destination: url) {
                                                Label(
                                                    tr("Katıl", "Join", "Unirse"), systemImage: "video.fill"
                                                ).font(.callout.bold()).foregroundStyle(.mint)
                                            }.help(url.host ?? "")
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }.id(week ? nil : selected)
                }
                Button {
                    openCalendar()
                } label: {
                    Label(
                        tr("Takvim’de aç", "Open Calendar", "Abrir Calendario"),
                        systemImage: "arrow.up.right.square"
                    )
                    .font(.callout.weight(.medium)).frame(maxWidth: .infinity)
                }.buttonStyle(.plain).foregroundStyle(accent)
            }.padding(12).frame(width: 200, height: 249)
                .background(.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 14))
        }
        .onAppear { agenda.showMonth(grid, owner: owner) }
        .onChange(of: grid.month) { _, _ in agenda.showMonth(grid, owner: owner) }
        .onDisappear { agenda.clearMonth(owner: owner) }
    }

    private func select(_ day: Date) {
        selected = day
        week = false
    }

    private func nav(_ step: Int) -> some View {
        let label =
            step < 0
            ? tr("Önceki ay", "Previous month", "Mes anterior")
            : tr("Sonraki ay", "Next month", "Mes siguiente")
        return Button {
            if let date = calendar.date(byAdding: .month, value: step, to: selected) { select(date) }
        } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 11, weight: .semibold)).frame(width: 24, height: 24)
                .background(.primary.opacity(0.09), in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(label).help(label)
    }

    private func day(_ date: Date, marked: Bool) -> some View {
        let active = calendar.isDate(date, inSameDayAs: selected)
        let today = calendar.isDateInToday(date)
        let current = calendar.isDate(date, equalTo: selected, toGranularity: .month)
        return Button {
            select(date)
        } label: {
            ZStack {
                Circle().fill(active ? accent : .clear).frame(width: 29)
                if today && !active { Circle().stroke(accent, lineWidth: 1).frame(width: 28) }
                Text(date, format: .dateTime.day()).font(
                    .system(size: 13, weight: active ? .bold : .medium, design: .rounded)
                )
                .opacity(
                    active || today ? 1 : current ? (calendar.isDateInWeekend(date) ? 0.65 : 1) : 0.31)
                if marked { Circle().frame(width: 3, height: 3).offset(y: 10) }
            }.frame(width: 32, height: 29).contentShape(Rectangle())
                .foregroundStyle(active ? (scheme == .dark ? Color.black : .white) : .primary)
        }.buttonStyle(.plain).accessibilityLabel(date.formatted(date: .complete, time: .omitted))
            .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func openCalendar() {
        if let url = URL(string: "calshow:\(Int(selected.timeIntervalSinceReferenceDate))"),
            NSWorkspace.shared.open(url)
        {
            return
        }
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
            NSWorkspace.shared.open(app)
        }
    }
}
