import SwiftUI

enum IslandRows: Equatable {
    case tasks, music, both
    static func mode(camera: Bool, enabled: Bool, tasks: Int, playing: Bool) -> IslandMode {
        guard camera, enabled else { return .compact }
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

struct IslandGlance: View {
    let rows: IslandRows
    let task: IslandTaskLine?
    let count: Int
    let index: Int
    @ObservedObject var media: MusicSession
    let open: (IslandPage) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var hovered: IslandPage?

    var body: some View {
        VStack(spacing: 5) {
            if rows != .music, let task {
                row(.tasks, tint: task.agent.accent) {
                    icon(task.agent.symbol, color: task.agent.accent)
                    text(
                        task.title ?? tr("Görev adı gizli", "Task hidden", "Tarea oculta"),
                        detail: task.agent.title, color: task.agent.accent)
                    if count > 1 {
                        Text("\(index + 1)/\(count)").monospacedDigit().font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    Circle().fill(.mint).frame(width: 7, height: 7)
                        .shadow(color: .mint.opacity(0.8), radius: 4)
                }
            }
            if rows != .tasks, media.playing {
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
            }
        }
        .padding(.horizontal, 21)
        .animation(reduced ? nil : .easeInOut(duration: 0.25), value: index)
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
