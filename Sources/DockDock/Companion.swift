import SwiftUI

enum Companion: String, Codable, CaseIterable {
    case off, cat, dog
    var title: String {
        switch self {
        case .off: tr("Kapalı", "Off", "Desactivado")
        case .cat: tr("Kedi", "Cat", "Gato")
        case .dog: tr("Köpek", "Dog", "Perro")
        }
    }
}

struct PetProgress: Codable, Equatable {
    var meals = 0
    var games = 0
    var lastSnack: Date?
    var lastPlay: Date?
    var level: Int { 1 + (meals + games) / 5 }
    var points: Int { (meals + games) % 5 }
    mutating func care(play: Bool, now: Date) {
        guard now.timeIntervalSince((play ? lastPlay : lastSnack) ?? .distantPast) >= 60 else { return }
        if play {
            games += 1
            lastPlay = now
        } else {
            meals += 1
            lastSnack = now
        }
    }
}
@MainActor final class PetActivity: ObservableObject {
    enum Action { case snack, play }
    @Published var reaction: (Action, Date)?
    @Published private(set) var profiles: [String: PetProgress] = {
        guard !CommandLine.arguments.contains("--preview"),
            let data = UserDefaults.standard.data(forKey: "petProgress"),
            let profiles = try? JSONDecoder().decode([String: PetProgress].self, from: data)
        else { return [:] }
        return profiles
    }()
    func respond(_ action: Action, pet: Companion = .off) {
        if pet != .off {
            profiles[pet.rawValue, default: PetProgress()].care(play: action == .play, now: .now)
            if !CommandLine.arguments.contains("--preview"), let data = try? JSONEncoder().encode(profiles) {
                UserDefaults.standard.set(data, forKey: "petProgress")
            }
        }
        reaction = (action, Date())
    }
}

struct CompanionOptions: View {
    @ObservedObject var store: Store
    var body: some View {
        let pet = store.config.active.pet ?? .off
        HStack(spacing: 12) {
            Picker(
                tr("Evcil hayvan", "Dock pet", "Mascota del Dock"),
                selection: Binding(get: { pet }, set: { store.config.active.pet = $0 })
            ) {
                ForEach(Companion.allCases, id: \.self) { Text($0.title).tag($0) }
            }.pickerStyle(.segmented)
            if pet != .off {
                Button {
                    store.activity.respond(.snack, pet: pet)
                } label: {
                    Label(tr("Besle", "Feed", "Alimentar"), systemImage: "heart.fill")
                }
                Button {
                    store.activity.respond(.play, pet: pet)
                } label: {
                    Label(tr("Oyna", "Play", "Jugar"), systemImage: "tennisball.fill")
                }
            }
        }
        if pet != .off { CareMeter(activity: store.activity, pet: pet) }
    }
}
struct CareMeter: View {
    @ObservedObject var activity: PetActivity
    let pet: Companion
    var body: some View {
        let profile = activity.profiles[pet.rawValue] ?? PetProgress()
        HStack {
            Text(tr("Seviye ", "Level ", "Nivel ") + String(profile.level)).bold()
            ForEach(0..<5, id: \.self) { id in
                Image(systemName: id < profile.points ? "heart.fill" : "heart").foregroundStyle(.pink)
            }
            Spacer()
            Label(String(profile.meals), systemImage: "fork.knife")
            Label(String(profile.games), systemImage: "tennisball")
            Text(
                tr(
                    "Her etkinlik dakikada bir puan verir.", "Each action earns one point per minute.",
                    "Cada acción suma un punto por minuto.")
            ).font(.caption).foregroundStyle(.secondary)
        }.padding(10).background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct CompanionWalk: View {
    let pet: Companion
    let moving: Bool
    @ObservedObject var activity: PetActivity
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    var body: some View {
        let still = reduced || !moving || lowPower
        TimelineView(.animation(minimumInterval: 1.0 / 16, paused: still)) { tick in
            Canvas { ctx, size in
                let elapsed = activity.reaction.map { tick.date.timeIntervalSince($0.1) } ?? 99
                let reacting = elapsed >= 0 && elapsed < 3
                let playing = reacting && activity.reaction?.0 == .play
                let time = still ? 3 : tick.date.timeIntervalSinceReferenceDate
                let distance = max(1, size.width - 48)
                let progress = (time * 32 / distance).truncatingRemainder(dividingBy: 2)
                let x = 24 + (1 - abs(progress - 1)) * distance
                let y = size.height - 2 - (playing && !still ? 9 * abs(sin(elapsed * 7)) : 0)
                ctx.translateBy(x: x.rounded(), y: y.rounded())
                ctx.scaleBy(x: progress > 1 ? -2 : 2, y: 2)
                let step = still ? 0 : Int(time * 7) % 2
                let cat = pet == .cat
                let level = activity.profiles[pet.rawValue]?.level ?? 1
                let fur = Color(hex: cat ? 0xffad61 : 0xd59666)
                let dark = Color(hex: cat ? 0xaa5334 : 0x713a32)
                let cream = Color(hex: 0xffefce)
                let ink = Color(hex: 0x35212b)
                func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Color) {
                    ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
                }
                rect(-10, -8 - step, 2, 5, fur)
                rect(-10, -9 - step, 2, 2, cream)
                rect(-9, -5, 4, 2, fur)
                rect(-6 + step, -3, 2, 3, dark)
                rect(1 + step, -3, 2, 3, dark)
                rect(-4 - step, -3, 2, 3, cream)
                rect(3 - step, -3, 2, 3, cream)
                rect(-7, -7, 13, 5, fur)
                rect(-6, -8, 11, 2, fur)
                rect(-2, -4, 7, 2, cream)
                rect(-5, -8, 1, 3, dark)
                rect(-3, -8, 1, 2, dark)
                rect(0, -11, 9, 6, fur)
                rect(1, -12, 7, 2, fur)
                if cat {
                    rect(0, -14, 2, 4, fur)
                    rect(1, -13, 2, 2, fur)
                    rect(7, -14, 2, 4, fur)
                    rect(6, -13, 2, 2, fur)
                } else {
                    rect(-1, -12, 3, 5, dark)
                    rect(8, -12, 2, 4, dark)
                }
                rect(1, -7, 7, 2, cream)
                rect(3, -9, 1, reacting ? 1 : 2, ink)
                rect(7, -9, 1, reacting ? 1 : 2, ink)
                rect(5, -7, 1, 1, ink)
                rect(0, -5, 6, 1, level >= 2 ? .pink : .teal)
                if level >= 3 {
                    rect(1, -15, 6, 2, .yellow)
                    for x in [1, 3, 6] { rect(x, -16, 1, 1, .yellow) }
                }
                if reacting {
                    if playing {
                        rect(8, -18, 3, 3, .yellow)
                        rect(9, -18, 1, 1, .white)
                    } else {
                        rect(2, -19, 2, 2, .pink)
                        rect(5, -19, 2, 2, .pink)
                        rect(3, -18, 3, 2, .pink)
                        rect(4, -16, 1, 1, .pink)
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .allowsHitTesting(false)
    }
}
