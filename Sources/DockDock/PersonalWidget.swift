import SwiftUI

struct PersonalWidget: Identifiable, Equatable, Codable {
    enum Kind: String, Codable, CaseIterable {
        case group, countdown, clock, system, status
        var title: String {
            switch self {
            case .group: tr("Kısayol grubu", "Shortcut group", "Grupo de atajos")
            case .countdown: tr("Geri sayım", "Countdown", "Cuenta atrás")
            case .clock: tr("Dünya saati", "World clock", "Reloj mundial")
            case .status: tr("Durum", "Status", "Estado")
            case .system: tr("Sistem", "System", "Sistema")
            }
        }
        var symbol: String {
            switch self {
            case .group: "square.grid.2x2.fill"
            case .countdown: "hourglass"
            case .clock: "globe.europe.africa.fill"
            case .system: "waveform.path.ecg"
            case .status: "terminal"
            }
        }
    }

    enum Metric: String, Codable, CaseIterable {
        case cpu, ram, battery, disk, down, up
        var title: String {
            switch self {
            case .cpu: "CPU"
            case .ram: "RAM"
            case .battery: tr("Pil", "Battery", "Batería")
            case .disk: tr("Boş alan", "Free space", "Espacio libre")
            case .down: tr("İndirme", "Download", "Descarga")
            case .up: tr("Yükleme", "Upload", "Subida")
            }
        }
        @MainActor func value(_ data: SystemMetrics) -> String {
            switch self {
            case .cpu: data.label
            case .ram: Status.memory()
            case .battery: Status.battery()
            case .disk: Status.disk()
            case .down: data.down
            case .up: data.up
            }
        }
    }

    static let palette = [0xb6a3ff, 0x6ac4ff, 0x55e2c1, 0xffc168, 0xff8c9b, 0xf3a7fc]
    var id = UUID()
    var kind: Kind = .group
    var name = ""
    var tint = palette[0]
    var pinned = true
    var items: [Pin] = []
    var target = Date().addingTimeInterval(86400)
    var zone = TimeZone.current.identifier
    var metrics: [Metric] = [.cpu, .ram]

    var key: Widget { .custom(id) }
    var color: Color { Color(hex: tint) }
    var title: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var valid: Bool {
        guard (1...40).contains(title.count), Self.palette.contains(tint),
            items.allSatisfy(\.safeToOpen), Set(items.map(\.id)).count == items.count,
            Set(items.map { $0.url.standardized }).count == items.count,
            Set(metrics).count == metrics.count
        else { return false }
        switch kind {
        case .status: return true
        case .group: return !items.isEmpty
        case .clock: return TimeZone(identifier: zone) != nil
        case .system: return !metrics.isEmpty
        case .countdown: return target.timeIntervalSinceReferenceDate.isFinite
        }
    }

    mutating func add(_ pin: Pin) {
        guard pin.safeToOpen, !items.contains(where: { $0.url.standardized == pin.url.standardized })
        else { return }
        items.append(pin)
    }

    func countdown(_ now: Date, full: Bool = false) -> String {
        let seconds = ceil(target.timeIntervalSince(now))
        guard seconds > 0 else { return tr("Süre doldu", "Time’s up", "Tiempo agotado") }
        let days = floor(seconds / 86400)
        if days > 9999 { return tr("9999+ gün", "9999+ days", "Más de 9999 días") }
        let n = Int(seconds)
        if !full && days > 0 { return "\(Int(days)) " + tr("gün", "days", "días") }
        let prefix = days > 0 ? "\(Int(days)) " + tr("gün", "days", "días") + "  " : ""
        return prefix + String(format: "%02d:%02d:%02d", n / 3600 % 24, n / 60 % 60, n % 60)
    }
}

extension Space {
    var displayWidgets: [Widget] {
        widgets + (creations ?? []).filter(\.pinned).map(\.key)
    }
    var needsMetrics: Bool {
        widgets.contains { [.memory, .cpu, .rings, .network].contains($0) }
            || (creations ?? []).contains { $0.pinned && $0.kind == .system }
    }
    var needsNetworkRates: Bool {
        widgets.contains(.network) || widgets.contains(.rings)
            || (creations ?? []).contains {
                $0.pinned && $0.kind == .system && ($0.metrics.contains(.down) || $0.metrics.contains(.up))
            }
    }
    func creation(_ widget: Widget) -> PersonalWidget? {
        guard case .custom(let id) = widget else { return nil }
        return creations?.first { $0.id == id }
    }
    mutating func save(_ draft: PersonalWidget) {
        guard draft.valid else { return }
        var item = draft
        item.name = item.title
        if item.kind != .group { item.items = [] }
        var list = creations ?? []
        if let i = list.firstIndex(where: { $0.id == item.id }) {
            item.pinned = list[i].pinned
            list[i] = item
        } else {
            list.append(item)
        }
        creations = list
    }
    mutating func deleteCreation(_ id: UUID) {
        remove(Widget.custom(id).rawValue)
        creations?.removeAll { $0.id == id }
    }
}

struct PersonalFace: View {
    let item: PersonalWidget
    let size: CGFloat
    let vertical: Bool
    let now: Date
    let metrics: SystemMetrics

    @ViewBuilder private var summaryText: some View {
        if item.kind == .system {
            ObservedTileContent(source: metrics) { Text(summary) }
        } else {
            Text(vertical && item.kind == .group ? item.title : summary)
        }
    }

    private var summary: String {
        switch item.kind {
        case .status: return ""
        case .group: return "\(item.items.count) " + tr("öğe", "items", "elementos")
        case .countdown: return item.countdown(now)
        case .clock: return WorldTime(now, zone: item.zone).text
        case .system:
            return item.metrics.prefix(vertical ? 1 : 2).map { metric in
                let short = metric == .down ? "↓" : metric == .up ? "↑" : metric.title
                return (vertical ? "" : short + " ") + metric.value(metrics)
            }.joined(separator: " · ")
        }
    }

    var body: some View {
        let badge = Image(systemName: item.kind.symbol).font(
            .system(size: size * 0.32, weight: .semibold)
        )
        .foregroundStyle(Color(hex: 0x181523)).frame(width: size * 0.67, height: size * 0.67)
        .background(item.color.gradient, in: RoundedRectangle(cornerRadius: size * 0.19))
        if item.kind == .status {
            StatusFace(item: item, size: size, vertical: vertical)
        } else if vertical {
            VStack(spacing: 1) {
                Image(systemName: item.kind.symbol).font(.system(size: size * 0.35))
                summaryText.font(.system(size: size * 0.22))
                    .lineLimit(1)
            }
        } else {
            badge
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title.isEmpty ? item.kind.title : item.title).lineLimit(1)
                summaryText.font(.system(size: size * 0.23, weight: .medium, design: .rounded))
                    .monospacedDigit().opacity(0.82).lineLimit(1).minimumScaleFactor(0.65)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PersonalPanel: View {
    let item: PersonalWidget
    @ObservedObject var store: Store
    @ObservedObject var metrics: SystemMetrics

    var body: some View {
        switch item.kind {
        case .status: StatusPanel(item: item)
        case .group:
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(item.items) { pin in
                        Button {
                            store.open(pin)
                        } label: {
                            HStack(spacing: 10) {
                                Image(nsImage: store.image(pin)).resizable().scaledToFit().frame(
                                    width: 29, height: 29)
                                Text(pin.title).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                Image(systemName: "arrow.up.right").opacity(0.55)
                            }.padding(8).background(
                                .primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 11))
                        }.buttonStyle(.plain).help(
                            pin.url.isFileURL ? pin.url.path : pin.url.absoluteString)
                    }
                }
            }.frame(height: min(300, CGFloat(item.items.count) * 51 - 6))
        case .system:
            VStack(spacing: 10) {
                ForEach(item.metrics, id: \.self) { metric in
                    HStack {
                        Text(metric.title).opacity(0.8)
                        Spacer()
                        Text(metric.value(metrics)).monospacedDigit().fontWeight(.semibold)
                    }.padding(10).background(
                        .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                }
                if item.metrics.contains(.cpu) { LoadGraph(values: metrics.history).frame(height: 46) }
            }
        case .clock, .countdown:
            TimelineView(.periodic(from: .now, by: 1)) { tick in
                VStack(spacing: 9) {
                    if item.kind == .clock {
                        let clock = WorldTime(tick.date, zone: item.zone)
                        Label(
                            item.zone.replacingOccurrences(of: "_", with: " "),
                            systemImage: clock.isDay ? "sun.max.fill" : "moon.stars.fill")
                        Text(clock.text).font(.system(size: 45, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text(tick.date, format: .dateTime.weekday(.wide).day().month(.wide))
                            .environment(\.timeZone, TimeZone(identifier: item.zone) ?? .current)
                    } else {
                        Text(item.countdown(tick.date, full: true))
                            .font(.system(size: 32, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.65)
                        Text(item.target.formatted(date: .long, time: .shortened)).font(.callout)
                            .opacity(0.8)
                    }
                }.padding(.vertical, 16).frame(maxWidth: .infinity)
                    .background(item.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 15))
            }
        }
    }
}
