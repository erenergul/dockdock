import SwiftUI

extension Widget {
    static let assistants: [Widget] = [.codex, .antigravity]
    var isAssistant: Bool { self == .claude || Self.assistants.contains(self) }
}

extension DeveloperApp {
    var assistantWidget: Widget? {
        switch id {
        case "com.openai.codex": .codex
        case "com.google.antigravity": .antigravity
        default: nil
        }
    }

}

extension Space {
    mutating func includeAssistantWidgets() {
        guard assistantPresetApplied != true else { return }
        for widget in Widget.assistants where !widgets.contains(widget) {
            widgets.append(widget)
        }
        assistantPresetApplied = true
    }

    // Keep drag order and preferences independent of the currently running apps.
    func visibleKeys(for apps: [DeveloperApp]) -> [String] {
        let running = Set(apps.compactMap(\.assistantWidget))
        return keys.filter { key in
            guard let widget = Widget(rawValue: key), widget.isAssistant else { return true }
            return widget == .claude || running.contains(widget)
        }
    }
}

extension Configuration {
    mutating func includeAssistantWidgets() {
        for index in spaces.indices { spaces[index].includeAssistantWidgets() }
    }
}

extension Store {
    func assistant(_ widget: Widget) -> DeveloperApp? {
        developers.first { $0.assistantWidget == widget }
    }
}

struct AssistantFace: View {
    let widget: Widget
    @ObservedObject var store: Store
    let size: CGFloat
    let vertical: Bool
    let hoverEnabled: Bool
    @State private var hoverPin: Pin?

    var body: some View {
        let app = store.assistant(widget)
        HStack(spacing: size * 0.1) {
            Group {
                if let app {
                    Image(nsImage: store.image(.file(app.url))).resizable().scaledToFit()
                } else {
                    Image(systemName: widget.symbol).font(.system(size: size * 0.41))
                        .foregroundStyle(widget.accent)
                }
            }.frame(width: size * (vertical ? 0.48 : 0.66), height: size * (vertical ? 0.48 : 0.66))
            if !vertical {
                AssistantSummary(
                    widget: widget, monitor: store.assistantMonitor, size: size,
                    running: app != nil || widget == .claude)
            }
        }
        .offset(y: vertical ? -size * 0.14 : 0)
        .overlay(alignment: .bottom) {
            if vertical {
                AssistantBadge(monitor: store.assistantMonitor, widget: widget, size: size)
                    .offset(y: size * 0.15)
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            guard hoverEnabled else { return }
            if inside, let app {
                let pin = Pin(url: app.url, title: widget.title)
                hoverPin = pin
                store.peek.enter(pin, store: store, localTile: store.cards.sources[widget])
            } else if let pin = hoverPin {
                store.peek.leave(pin)
                hoverPin = nil
            }
        }
        .onDisappear { if let pin = hoverPin { store.peek.leave(pin) } }
    }
}

private struct AssistantBadge: View {
    @ObservedObject var monitor: AssistantMonitor
    let widget: Widget
    let size: CGFloat
    var body: some View {
        let value = monitor.reports[widget]
        let short = value?.primary
        HStack(spacing: 3) {
            if let count = value?.tasks?.count, count > 0 { Text("\(count)").bold() }
            Text(short?.percent ?? "—")
        }.font(.system(size: size * 0.22, weight: .medium)).monospacedDigit().fixedSize()
    }
}

private struct AssistantSummary: View {
    let widget: Widget
    @ObservedObject var monitor: AssistantMonitor
    let size: CGFloat
    let running: Bool

    var body: some View {
        let report = monitor.reports[widget]
        let remaining = report?.primary
        let tasks = report?.tasks
        let text =
            tasks?.first
            ?? (tasks != nil
                ? (report?.lastEnd == nil
                    ? tr("Aktif görev yok", "No active tasks", "Sin tareas activas")
                    : tr("✓ Görev sona erdi", "✓ Task ended", "✓ Tarea finalizada"))
                : !running
                    ? tr("Kapalı", "Not running", "Sin ejecutar")
                    : report == nil
                        ? tr("Yükleniyor", "Loading", "Cargando")
                        : tr("Görev verisi yok", "Tasks unavailable", "Tareas no disponibles"))
        VStack(alignment: .leading, spacing: size * 0.065) {
            HStack(spacing: 3) {
                Text(widget.title).fontWeight(.bold)
                Spacer(minLength: 1)
                HStack(spacing: 3) {
                    if report?.stale(at: .now) == true {
                        Image(systemName: "clock.badge.exclamationmark").foregroundStyle(.orange)
                    }
                    if let remaining {
                        Text(widget == .antigravity ? remaining.group : remaining.period)
                            .font(.system(size: size * 0.19)).opacity(0.76)
                    }
                    Text(remaining?.percent ?? "—").monospacedDigit().fontWeight(.bold)
                        .foregroundStyle(
                            (remaining?.remaining ?? 100) < 15 ? Color.orange : Color.primary)
                }.layoutPriority(1)
            }
            HStack(spacing: 4) {
                if let tasks, !tasks.isEmpty {
                    Text("\(tasks.count)").fontWeight(.bold).monospacedDigit()
                        .padding(.horizontal, 4).background(.primary.opacity(0.15), in: Capsule())
                }
                Text(text).truncationMode(.tail).opacity(0.8)
            }.font(.system(size: size * 0.22, weight: .medium))
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AssistantPanel: View {
    let widget: Widget
    @ObservedObject var store: Store

    var body: some View {
        if widget == .claude {
            AssistantReadout(
                widget: widget, monitor: store.assistantMonitor, tint: store.config.active.theme.tint)
            Button(
                tr(
                    "Claude Code bağlantısı · Ayarlar", "Claude Code connection · Settings",
                    "Conexión de Claude Code · Ajustes")
            ) {
                store.popover = nil
                store.page = 3
                store.openSettings?()
            }
        } else if let app = store.assistant(widget) {
            AssistantReadout(
                widget: widget, monitor: store.assistantMonitor, tint: store.config.active.theme.tint)
            Button {
                store.open(.file(app.url))
            } label: {
                Label(
                    tr("Öne getir", "Bring to front", "Traer al frente"), systemImage: "arrow.up.forward.app"
                )
                .frame(maxWidth: .infinity).padding(.vertical, 8)
                .background(.primary.opacity(0.09), in: Capsule())
            }.buttonStyle(.plain)
        } else {
            Text(
                tr(
                    "Uygulama açıldığında kart Dock’ta görünür.", "This tile appears when the app opens.",
                    "Se muestra al abrir la app.")
            )
            .font(.callout).foregroundStyle(.secondary)
        }
    }
}

private struct AssistantReadout: View {
    let widget: Widget
    @ObservedObject var monitor: AssistantMonitor
    let tint: Color

    var body: some View {
        let report = monitor.reports[widget]
        let tasks = report?.tasks
        let waiting = widget == .antigravity && monitor.querying
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("Aktif görevler", "Active tasks", "Tareas activas")).font(.headline)
                if let tasks { Text("\(tasks.count)").monospacedDigit().opacity(0.65) }
                Spacer()
                Button {
                    monitor.refresh(widget)
                } label: {
                    Image(systemName: "arrow.clockwise").frame(width: 22, height: 22)
                }.buttonStyle(.plain).disabled(waiting).help(tr("Yenile", "Refresh", "Actualizar"))
            }
            if let tasks, !tasks.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(tasks.indices, id: \.self) { i in
                            HStack(spacing: 8) {
                                Circle().fill(.mint).frame(width: 6, height: 6)
                                Text(tasks[i]).lineLimit(1).truncationMode(.tail).help(tasks[i])
                                Spacer(minLength: 0)
                            }.frame(height: 24)
                        }
                    }
                }.frame(height: min(114, CGFloat(tasks.count) * 30 - 6))
            } else {
                Text(
                    tasks == nil
                        ? tr("Görev verisi yok", "Tasks unavailable", "Tareas no disponibles")
                        : tr("Aktif görev yok", "No active tasks", "Sin tareas activas")
                )
                .font(.callout).opacity(0.72)
            }
            if let ended = report?.lastEnd {
                HStack {
                    Label(
                        tr("Görev sona erdi", "Task ended", "Tarea finalizada"),
                        systemImage: "checkmark.circle.fill")
                    Spacer()
                    Text(ended, style: .time)
                }.foregroundStyle(.mint).font(.caption)
            }
            Divider()
            if report?.stale(at: .now) == true {
                Label(
                    tr(
                        "Kota verisi 15 dakikadan eski", "Quota is over 15 minutes old",
                        "Cuota de hace más de 15 minutos"), systemImage: "clock.badge.exclamationmark"
                ).foregroundStyle(.orange).font(.callout)
            }
            HStack {
                Text(tr("Kalan kullanım", "Remaining usage", "Cuota restante")).font(.headline)
                Spacer()
                if report?.limits.contains(where: { $0.reset != nil }) == true {
                    Text(tr("Yenilenme", "Resets", "Se restablece")).font(.caption).opacity(0.75)
                }
            }
            if let report, !report.limits.isEmpty {
                let groups = report.limits.reduce(into: [String]()) { values, item in
                    if !values.contains(item.group) { values.append(item.group) }
                }
                ForEach(groups, id: \.self) { group in
                    VStack(alignment: .leading, spacing: 7) {
                        if widget == .antigravity {
                            Text(group).font(.callout.weight(.semibold))
                        }
                        let values = report.limits.filter { $0.group == group }
                        ForEach(values.indices, id: \.self) { i in
                            limitRow(values[i])
                        }
                    }.padding(10).background(
                        .primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 11))
                }
                if let date = report.sampled {
                    HStack(spacing: 5) {
                        Text(tr("Son veri", "Last update", "Última actualización"))
                        Text(date, format: .dateTime.day().month(.abbreviated).hour().minute())
                    }.font(.caption).opacity(0.7)
                }
            } else {
                Text(
                    waiting
                        ? tr("Kota sorgulanıyor…", "Checking quota…", "Consultando cuota…")
                        : report?.issue
                            ?? tr(
                                "Güncel kota verisi yok", "No recent quota data",
                                "Sin datos recientes de cuota")
                )
                .font(.callout).opacity(0.72).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func limitRow(_ limit: UsageLimit) -> some View {
        HStack(spacing: 7) {
            Text(limit.period).frame(width: 44, alignment: .leading)
            GeometryReader { proxy in
                Capsule().fill(.primary.opacity(0.14)).overlay(alignment: .leading) {
                    Capsule().fill(limit.remaining < 15 ? .orange : tint)
                        .frame(width: proxy.size.width * CGFloat(limit.remaining) / 100)
                }
            }.frame(height: 5)
            Text(limit.percent).fontWeight(.bold).frame(width: 42, alignment: .trailing)
            if let reset = limit.reset {
                Text(reset, format: .dateTime.day().month(.abbreviated).hour().minute())
                    .font(.caption).opacity(0.72).fixedSize()
                    .help(tr("Yenilenme zamanı", "Reset time", "Hora de reinicio"))
            }
        }.font(.callout).monospacedDigit()
    }
}
