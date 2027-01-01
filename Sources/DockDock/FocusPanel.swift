import SwiftUI

struct FocusPanel: View {
    @ObservedObject var store: Store
    private var timer: FocusTimer { store.focus }
    private var theme: Theme { store.config.active.theme }
    private var accent: Color { theme == .frost ? Color(hex: 0xa14b03) : Widget.focus.accent }

    var body: some View {
        VStack(spacing: 17) {
            HStack(spacing: 5) {
                ForEach(FocusTimer.presets, id: \.self) { minutes in
                    let chosen = timer.duration == Double(minutes * 60)
                    Button {
                        if !timer.inProgress { store.focus = FocusTimer(minutes: minutes) }
                    } label: {
                        Text("\(minutes) " + tr("dk", "min", "min")).font(.callout.weight(.semibold))
                            .frame(maxWidth: .infinity).frame(height: 27)
                            .background(chosen ? accent.opacity(0.19) : .clear, in: Capsule())
                            .foregroundStyle(chosen ? accent : theme.ink.opacity(0.75))
                            .contentShape(Capsule())
                    }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
                        .disabled(timer.inProgress && !chosen)
                }
            }.padding(3).background(theme.ink.opacity(0.06), in: Capsule())
                .help(
                    tr(
                        "Süreyi değiştirmek için önce sıfırla.", "Reset first to change the duration.",
                        "Reinicia para cambiar la duración."))
            TimelineView(.periodic(from: .now, by: 0.25)) { tick in
                ZStack {
                    Circle().stroke(theme.ink.opacity(0.10), lineWidth: 8)
                    Circle().trim(from: 0, to: timer.fraction(at: tick.date))
                        .stroke(
                            AngularGradient(
                                colors: [accent, accent.opacity(0.55), accent], center: .center),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 4) {
                        Image(systemName: timer.finished ? "checkmark.circle.fill" : "timer")
                            .font(.system(size: 17, weight: .medium)).foregroundStyle(accent)
                        Text(timer.text(at: tick.date)).font(
                            .system(size: 38, weight: .semibold, design: .rounded)
                        )
                        .monospacedDigit()
                        Text(timer.status).font(.callout.weight(.medium)).opacity(0.78)
                    }
                }.frame(width: 156, height: 156).padding(4)
            }
            HStack(spacing: 10) {
                Button {
                    store.focus = timer.resetTimer
                } label: {
                    Label(tr("Sıfırla", "Reset", "Reiniciar"), systemImage: "arrow.counterclockwise")
                        .frame(width: 108, height: 35).background(theme.ink.opacity(0.09), in: Capsule())
                }.disabled(!timer.inProgress && !timer.finished)
                Button {
                    store.toggleFocus()
                } label: {
                    Label(timer.action, systemImage: timer.end == nil ? "play.fill" : "pause.fill")
                        .frame(maxWidth: .infinity).frame(height: 35)
                        .foregroundStyle(theme == .frost ? .white : .black)
                        .background(accent, in: Capsule())
                }
            }.buttonStyle(.plain).font(.system(size: 13, weight: .semibold))
        }
    }
}
