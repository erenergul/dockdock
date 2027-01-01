import SwiftUI

enum IslandRows: Equatable {
    case tasks, music, both, split, splitMusic
    var paired: Bool { self == .split || self == .splitMusic }
    var hasMusic: Bool { self == .music || self == .both || self == .splitMusic }

    static let taskHeight: CGFloat = 42
    var height: CGFloat {
        switch self {
        case .tasks, .split: Self.taskHeight
        case .both, .splitMusic: Self.taskHeight + 60
        case .music: 63
        }
    }
    static func mode(camera: Bool, enabled: Bool, tasks: Int, playing: Bool, paired: Bool = false)
        -> IslandMode
    {
        guard camera, enabled else { return .compact }
        if paired { return .live(playing ? .splitMusic : .split) }
        if tasks > 0 { return .live(playing ? .both : .tasks) }
        return playing ? .live(.music) : .compact
    }
}

struct IslandTaskRotation {
    private var index = 0
    private var since: Date?
    mutating func select(count: Int, rotate: Bool, now: Date) -> Int {
        guard count > 1, rotate else {
            index = 0
            since = nil
            return 0
        }
        if index >= count || since == nil {
            since = now
            index = 0
        } else if let start = since, now.timeIntervalSince(start) >= 15 {
            index = (index + 1) % count
            since = now
        }
        return index
    }
}

struct IslandTaskLine: Equatable {
    let agent: Widget
    let title: String?
    var outcome: AgentOutcome?
    static func columns(
        _ reports: [Widget: AssistantReport], completions: [Widget: IslandCompletion],
        index: Int, hidden: Bool
    ) -> [Self] {
        let lines = IslandPage.agents.compactMap { agent -> Self? in
            if let event = completions[agent] { return event.line(hidden: hidden) }
            guard let tasks = reports[agent]?.tasks, !tasks.isEmpty else { return nil }
            return Self(agent: agent, title: hidden ? nil : tasks[max(0, index) % tasks.count])
        }
        guard lines.count > 2 else { return lines }
        let start = max(0, index) % lines.count
        return [lines[start], lines[(start + 1) % lines.count]]
    }

    static func selected(_ reports: [Widget: AssistantReport], index: Int, hideTitles: Bool) -> Self? {
        var offset = max(0, index)
        for agent in IslandPage.agents {
            guard let tasks = reports[agent]?.tasks else { continue }
            if offset < tasks.count {
                return Self(agent: agent, title: hideTitles ? nil : tasks[offset])
            }
            offset -= tasks.count
        }
        return nil
    }
}

private struct GlanceGlass: ViewModifier {
    let tint: Color
    @Environment(\.accessibilityReduceTransparency) private var solid
    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 21, style: .continuous)
        if solid {
            content.background(Color(hex: 0x202127), in: shape)
        } else {
            #if compiler(>=6.2)
                if #available(macOS 26.0, *) {
                    content.glassEffect(.regular.tint(tint.opacity(0.14)).interactive(), in: shape)
                } else {
                    content.background(.ultraThinMaterial, in: shape)
                }
            #else
                content.background(.ultraThinMaterial, in: shape)
            #endif
        }
    }
}

struct IslandMusicGlance: View {
    @ObservedObject var media: MusicSession
    let open: (IslandPage) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var hovered: IslandPage?

    var body: some View {
        row(.music, tint: IslandPage.music.tint) {
            ZStack {
                icon("music.note", color: IslandPage.music.tint)
                if media.duration > 0 {
                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                        let elapsed =
                            media.position + max(0, tick.date.timeIntervalSince(media.sampleTime))
                        Circle().trim(from: 0, to: min(1, max(0, elapsed / media.duration)))
                            .stroke(
                                IslandPage.music.tint,
                                style: StrokeStyle(lineWidth: 2, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: 34, height: 34)
                    }
                }
            }
            text(
                media.title,
                detail: media.artist.isEmpty
                    ? media.player?.rawValue ?? IslandPage.music.title : media.artist,
                color: IslandPage.music.tint)
            Image(systemName: "waveform").font(.title3)
                .symbolEffect(.variableColor.iterative, options: .repeating, isActive: !reduced)
                .foregroundStyle(IslandPage.music.tint)
        }
        .padding(.horizontal, 21)
    }
    private func icon(_ symbol: String, color: Color) -> some View {
        Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
            .foregroundStyle(color).frame(width: 31, height: 31)
            .background(color.opacity(0.19), in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.14)))
    }
    private func text(_ title: String, detail: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                .truncationMode(.tail).contentTransition(.opacity)
            Text(detail).lineLimit(1).font(.system(size: 11, weight: .medium)).foregroundStyle(color)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func row<Label: View>(_ page: IslandPage, tint: Color, @ViewBuilder label: () -> Label)
        -> some View
    {
        Button {
            open(page)
        } label: {
            HStack(spacing: 10) {
                label()
                Image(systemName: "chevron.right").font(.caption.bold())
                    .foregroundStyle(.white.opacity(hovered == page ? 1 : 0.55))
            }
            .padding(.leading, 11).padding(.trailing, 16)
            .frame(maxWidth: .infinity).frame(height: 49)
            .background(
                LinearGradient(
                    colors: [
                        tint.opacity(hovered == page ? 0.29 : 0.17),
                        tint.opacity(0.02), .white.opacity(0.04),
                    ], startPoint: .leading, endPoint: .trailing),
                in: RoundedRectangle(cornerRadius: 21, style: .continuous)
            )
            .modifier(GlanceGlass(tint: tint))
            .overlay {
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.32), tint.opacity(0.13),
                                .white.opacity(0.04), tint.opacity(0.25),
                            ], startPoint: .topLeading,
                            endPoint: .bottomTrailing), lineWidth: 0.8
                    )
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .onHover { inside in
                if inside { hovered = page } else if hovered == page { hovered = nil }
            }
            .accessibilityHint(page.title)
    }
}

extension AgentOutcome {
    var tint: Color {
        switch self {
        case .finished: .mint
        case .failed: Color(hex: 0xff8177)
        case .cancelled: .orange
        case .ended: .secondary
        }
    }
}

struct IslandCompletion: Equatable {
    let agent: Widget
    let finish: AgentFinish
    let shown: Date

    func visible(at now: Date) -> Bool { now.timeIntervalSince(shown) < 6 }
    func line(hidden: Bool) -> IslandTaskLine {
        IslandTaskLine(agent: agent, title: hidden ? nil : finish.title, outcome: finish.outcome)
    }
}

extension AssistantReport {
    func islandQuota(at now: Date) -> UsageLimit? {
        guard !stale(at: now), let primary, primary.reset.map({ $0 > now }) ?? true else { return nil }
        return primary
    }
}

struct IslandTaskStrip: View {
    let task: IslandTaskLine
    let layout: IslandGeometry
    let quota: UsageLimit?
    let index: Int
    let count: Int
    let open: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var accent: Color { task.outcome?.tint ?? task.agent.accent }
    private var status: String { task.outcome?.label ?? tr("Çalışıyor", "Working", "En curso") }
    private var quotaHelp: String {
        guard let quota else { return IslandPage.tasks.title }
        let label = tr("Kalan kota", "Quota left", "Cuota restante")
        let info = "\(quota.group) · \(quota.period) · \(label) \(quota.percent)"
        guard let reset = quota.reset else { return info }
        let time = reset.formatted(date: .omitted, time: .shortened)
        return info + " · " + tr("Yenilenme", "Resets", "Renovación") + " " + time
    }

    var body: some View {
        Button(action: open) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    HStack(spacing: 4) {
                        if quota == nil || task.agent == .codex { Image(systemName: task.agent.symbol) }
                        Text(task.agent.title)
                        if let quota {
                            let tint: Color = quota.remaining < 15 ? .orange : .mint
                            Text(quota.percent)
                                .font(.system(size: 11, weight: .bold).monospacedDigit())
                                .foregroundStyle(tint)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(tint.opacity(0.15), in: Capsule())
                                .accessibilityLabel(quotaHelp)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    Color.clear.frame(width: layout.cutout)
                    HStack(spacing: 4) {
                        if let result = task.outcome {
                            Image(systemName: result.symbol)
                        } else {
                            TaskSpinner(color: accent)
                        }
                        Text(status)
                        if count > 1 && task.outcome == nil {
                            Text("\(index + 1)/\(count)").font(.caption2.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    }.frame(maxWidth: .infinity)
                }
                .font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.78)
                .foregroundStyle(accent).padding(.horizontal, 13).frame(height: layout.band)
                VStack(spacing: 7) {
                    Text(task.title ?? tr("Görev adı gizli", "Task hidden", "Tarea oculta"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.82)
                        .truncationMode(.tail).contentTransition(.opacity)
                        .frame(maxWidth: .infinity).frame(height: 18)
                    TaskLoadingBar(color: accent, outcome: task.outcome)
                        .frame(height: 3).padding(.horizontal, 12)
                }.padding(.horizontal, 28).padding(.top, 1)
                    .frame(height: IslandRows.taskHeight, alignment: .top)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(quotaHelp)
        .animation(reduced ? nil : .easeInOut(duration: 0.28), value: task)
        .accessibilityElement(children: .combine)
        .accessibilityHint(IslandPage.tasks.title)
    }
}

private struct TaskSpinner: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduced)) { tick in
            let phase = tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
            ZStack {
                Circle().stroke(color.opacity(0.24), lineWidth: 2)
                Circle().trim(from: 0, to: 0.74)
                    .stroke(
                        AngularGradient(
                            colors: [color.opacity(0.3), color, .white], center: .center,
                            startAngle: .zero, endAngle: .degrees(266)),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round)
                    )
                    .rotationEffect(.degrees(reduced ? 0 : phase * 360))
            }
        }
        .frame(width: 12, height: 12).padding(2)
        .accessibilityHidden(true)
    }
}

private struct TaskLoadingBar: View {
    let color: Color
    let outcome: AgentOutcome?
    var phaseOffset: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        GeometryReader { bounds in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.24))
                if outcome != nil {
                    Capsule().fill(color)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduced)) { tick in
                        let phase =
                            (tick.date.timeIntervalSinceReferenceDate + phaseOffset)
                            .truncatingRemainder(dividingBy: 1.65)
                            / 1.65
                        let width = bounds.size.width
                        LinearGradient(
                            colors: [.clear, color, .white, color, .clear],
                            startPoint: .leading, endPoint: .trailing
                        )
                        .frame(width: width * 0.62)
                        .offset(x: width * (reduced ? 0.19 : phase * 1.38 - 0.5))
                    }
                }
            }
            .clipShape(Capsule())
            .shadow(color: color.opacity(0.79), radius: 4)
        }
        .accessibilityHidden(true)
    }
}

struct IslandTaskGlass: View {
    let shape: IslandContour
    let tint: Color
    var trailingTint: Color?
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        ZStack {
            if solid {
                Color.black
            } else {
                #if compiler(>=6.2)
                    if #available(macOS 26.0, *) {
                        Color.clear.glassEffect(.regular.tint(tint.opacity(0.12)), in: shape)
                    } else {
                        Rectangle().fill(.ultraThinMaterial)
                    }
                #else
                    Rectangle().fill(.ultraThinMaterial)
                #endif
                LinearGradient(
                    colors: [.black, .black.opacity(0.95), .black.opacity(0.55)],
                    startPoint: .top, endPoint: .bottom)
                if let trailingTint {
                    LinearGradient(colors: [tint, trailingTint], startPoint: .leading, endPoint: .trailing)
                        .opacity(0.26).mask(
                            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom))
                } else {
                    EllipticalGradient(
                        colors: [tint.opacity(0.23), .clear], center: .bottom,
                        startRadiusFraction: 0, endRadiusFraction: 0.65)
                }
                shape.stroke(
                    LinearGradient(
                        colors: [.clear, tint.opacity(0.18), .white.opacity(0.48)],
                        startPoint: .top, endPoint: .bottom), lineWidth: 1)
            }
        }
    }
}

struct SplitTaskStrip: View {
    let lines: [IslandTaskLine]
    let reports: [Widget: AssistantReport]
    let layout: IslandGeometry
    let open: (Widget) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(lines, id: \.agent) { line in
                let left = line.agent == lines.first?.agent
                let color = line.outcome?.tint ?? line.agent.accent
                let quota = reports[line.agent]?.islandQuota(at: .now)
                let status = line.outcome?.label ?? tr("Çalışıyor", "Working", "En curso")
                Button {
                    open(line.agent)
                } label: {
                    VStack(spacing: 0) {
                        HStack(spacing: 5) {
                            Image(systemName: line.agent.symbol)
                            Text(line.agent.title)
                            if let result = line.outcome {
                                Label(result.label, systemImage: result.symbol)
                            } else {
                                if let quota {
                                    Text(quota.percent).monospacedDigit()
                                        .foregroundStyle(quota.remaining < 15 ? Color.orange : color)
                                        .padding(.horizontal, 5).padding(.vertical, 2)
                                        .background(color.opacity(0.16), in: Capsule())
                                }
                                TaskSpinner(color: color)
                            }
                        }
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
                        .lineLimit(1).minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity).frame(height: layout.band)
                        .padding(left ? .trailing : .leading, layout.cutout / 2)
                        .padding(left ? .leading : .trailing, 12)
                        VStack(spacing: 7) {
                            Text(line.title ?? tr("Görev adı gizli", "Task hidden", "Tarea oculta"))
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                                .lineLimit(1).minimumScaleFactor(0.88)
                                .frame(maxWidth: .infinity).frame(height: 18)
                            TaskLoadingBar(color: color, outcome: line.outcome, phaseOffset: left ? 0 : 0.68)
                                .frame(height: 3).padding(.horizontal, 5)
                        }
                        .padding(.horizontal, 17).padding(left ? .leading : .trailing, 12)
                        .padding(.top, 1).frame(height: IslandRows.taskHeight, alignment: .top)
                    }.frame(maxWidth: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(IslandPage.tasks.title)
                .help(
                    [line.agent.title, status, line.title, quota.map { $0.period + " · " + $0.percent }]
                        .compactMap { $0 }.joined(separator: " · "))
            }
        }
        .overlay(alignment: .bottom) {
            Capsule().fill(.white.opacity(0.18)).frame(width: 1, height: 24)
                .padding(.bottom, 13).allowsHitTesting(false)
        }
    }
}
