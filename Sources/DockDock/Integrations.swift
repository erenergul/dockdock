import EventKit
import SwiftUI

@MainActor
final class Agenda: ObservableObject {
    struct Meeting: Identifiable {
        let id = UUID()
        let title: String
        let start: Date
        let end: Date
        let allDay: Bool
        let color: Color
        var link: URL? = nil
        var place: String? = nil

        func caption(showDay: Bool) -> String {
            let prefix = showDay ? start.formatted(.dateTime.weekday()) + " · " : ""
            return prefix
                + (allDay
                    ? tr("Tüm gün", "All day", "Todo el día") : start.formatted(.dateTime.hour().minute()))
        }
    }

    private let events = EKEventStore()
    @Published var upcoming: [Meeting] = []
    @Published private(set) var monthEvents: [Meeting] = []
    private var visibleMonth: MonthGrid?
    private var monthOwner: UUID?
    func showMonth(_ grid: MonthGrid, owner: UUID) {
        monthOwner = owner
        visibleMonth = grid
        refresh()
    }
    func clearMonth(owner: UUID) {
        guard monthOwner == owner else { return }
        monthOwner = nil
        visibleMonth = nil
        monthEvents = []
    }
    @Published var message = ""
    @Published var connected = false

    func connect() {
        Task {
            do {
                connected = try await events.requestFullAccessToEvents()
                message =
                    connected
                    ? "" : tr("Takvim izni verilmedi.", "Calendar access denied.", "Sin acceso a Calendario.")
                refresh()
            } catch { message = error.localizedDescription }
        }
    }

    func refresh() {
        #if DEBUG
            if CommandLine.arguments.contains("--preview") { return }
        #endif
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            connected = false
            upcoming = []
            monthEvents = []
            return
        }
        connected = true
        let now = Date()
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        if let end = calendar.date(byAdding: .day, value: 7, to: start) {
            upcoming = meetings(from: start, to: end).filter { $0.end > now || $0.start >= now }
        }
        if let grid = visibleMonth, let first = grid.days.first, let last = grid.days.last,
            let end = grid.calendar.date(byAdding: .day, value: 1, to: last)
        {
            monthEvents = meetings(from: first, to: end)
        }
    }

    private func meetings(from start: Date, to end: Date) -> [Meeting] {
        let query = events.predicateForEvents(withStart: start, end: end, calendars: nil)
        return events.events(matching: query).filter { $0.status != .canceled }
            .sorted { $0.startDate < $1.startDate }.map {
                Meeting(
                    title: $0.title ?? "—", start: $0.startDate, end: $0.endDate,
                    allDay: $0.isAllDay, color: Color(cgColor: $0.calendar.cgColor),
                    link: MeetingLink.find([$0.url?.absoluteString, $0.location, $0.notes]),
                    place: $0.location)
            }
    }
}

@MainActor
final class MusicSession: ObservableObject {
    enum Player: String, CaseIterable {
        case apple = "Music"
        case spotify = "Spotify"
        var id: String { self == .apple ? "com.apple.Music" : "com.spotify.client" }
    }
    enum Action: String {
        case previous = "previous track"
        case toggle = "playpause"
        case next = "next track"
    }
    @Published var player: Player?
    @Published var title = ""
    @Published var artist = ""
    @Published var playing = false
    @Published var message = ""
    @Published var lines: [TimedLine] = []
    @Published var lyricError = ""
    @Published var duration = 0.0
    @Published var position = 0.0
    var sampleTime = Date.now
    private var busy = false

    func restorePlayer() {
        if let saved = UserDefaults.standard.string(forKey: "islandMusicPlayer") {
            player = Player(rawValue: saved)
        }
    }

    func connect(_ selection: Player?) {
        if !CommandLine.arguments.contains("--preview") {
            UserDefaults.standard.set(selection?.rawValue, forKey: "islandMusicPlayer")
        }
        lines = []
        lyricError = ""
        duration = 0
        player = selection
        title = ""
        artist = ""
        playing = false
        message = ""
        update()
    }

    func update(_ action: Action? = nil, seek: Double? = nil) {
        guard let player, !busy else { return }
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: player.id).isEmpty else {
            lines = []
            lyricError = ""
            title = ""
            artist = ""
            playing = false
            duration = 0
            message = player.rawValue + tr(" kapalı.", " is closed.", " está cerrado.")
            return
        }
        var command = action?.rawValue ?? ""
        if let seek, seek.isFinite, duration > 0 {
            command = "set player position to \(Int(max(0,min(duration,seek))))"
        }
        let source = """
            with timeout of 4 seconds
                tell application id "\(player.id)"
                    \(command)
                    if player state is stopped then return {"", "", false}
                    set songLength to 0
                    try
                        set songLength to duration of current track
                    end try
                    return {name of current track, artist of current track, player state is playing, player position, songLength}
                end tell
            end timeout
            """
        busy = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var failure: NSDictionary?
            let result = NSAppleScript(source: source)?.executeAndReturnError(&failure)
            let track = result?.atIndex(1)?.stringValue ?? ""
            let author = result?.atIndex(2)?.stringValue ?? ""
            let playing = result?.atIndex(3)?.booleanValue ?? false
            let position = result?.atIndex(4)?.doubleValue ?? 0
            let length = (result?.atIndex(5)?.doubleValue ?? 0) / (player == .spotify ? 1000 : 1)
            let failed = failure != nil
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.busy = false
                guard self.player == player else { return }
                if self.title != track || self.artist != author {
                    self.lines = []
                    self.lyricError = ""
                }
                self.duration = (0...86400).contains(length) ? length : 0
                self.position = position
                self.sampleTime = .now
                self.title = track
                self.artist = author
                self.playing = playing
                self.message =
                    failed
                    ? tr(
                        "Oynatıcıya erişilemedi. Otomasyon izinlerini kontrol et.",
                        "Check Automation access for this player.",
                        "Revisa el permiso de Automatización para este reproductor.") : ""
                if failed {
                    self.player = nil
                    UserDefaults.standard.removeObject(forKey: "islandMusicPlayer")
                }
            }
        }
    }
}
