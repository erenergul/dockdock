import SwiftUI

struct DockPreferences: Codable, Equatable {
    var autoHide: Bool?
    var delay: Double?
    var intoApplication: Bool?

    var hidden: Self {
        Self(autoHide: true, delay: max(3600, delay ?? 0), intoApplication: true)
    }

    // Restore only values we actually changed and that still match our override.
    func restored(from current: Self, managesTarget: Bool = true) -> Self {
        let applied = hidden
        return Self(
            autoHide: current.autoHide == applied.autoHide ? autoHide : current.autoHide,
            delay: current.delay == applied.delay ? delay : current.delay,
            intoApplication: managesTarget && current.intoApplication == applied.intoApplication
                ? intoApplication : current.intoApplication)
    }
}

struct DockOverride {
    private struct Backup: Codable {
        let id: UUID
        let original: DockPreferences
        // Earlier backups only owned auto-hide and delay.
        let managesTarget: Bool?

        func recovered(_ current: DockPreferences) -> DockPreferences {
            original.restored(from: current, managesTarget: managesTarget == true)
        }
    }

    enum Failure: Error { case busy, preferences, watchdog }
    let domain: String
    let directory: URL
    let restart: () -> Void

    private var file: URL { directory.appending(path: "system-dock.json") }
    private var app: CFString { domain as CFString }
    private let user = kCFPreferencesCurrentUser
    private let host = kCFPreferencesAnyHost

    func read() throws -> DockPreferences {
        guard CFPreferencesSynchronize(app, user, host) else { throw Failure.preferences }
        func value(_ key: String) throws -> NSNumber? {
            guard let raw = CFPreferencesCopyValue(key as CFString, app, user, host) else { return nil }
            guard let number = raw as? NSNumber else { throw Failure.preferences }
            return number
        }
        return try DockPreferences(
            autoHide: value("autohide")?.boolValue, delay: value("autohide-delay")?.doubleValue,
            intoApplication: value("minimize-to-application")?.boolValue)
    }

    private func apply(_ target: DockPreferences, to current: DockPreferences) throws {
        guard target != current else { return }
        if current.delay != target.delay {
            CFPreferencesSetValue(
                "autohide-delay" as CFString, target.delay as CFPropertyList?, app, user, host)
        }
        if current.autoHide != target.autoHide {
            CFPreferencesSetValue("autohide" as CFString, target.autoHide as CFPropertyList?, app, user, host)
        }
        if current.intoApplication != target.intoApplication {
            CFPreferencesSetValue(
                "minimize-to-application" as CFString,
                target.intoApplication as CFPropertyList?, app, user, host)
        }
        guard try read() == target else { throw Failure.preferences }
        restart()
    }

    // Only one GUI instance can own a session. A crash releases the descriptor automatically.
    func acquire() throws -> FileHandle {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fd = open(directory.appending(path: "system-dock.lock").path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw Failure.busy }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw Failure.busy }
        return handle
    }

    private func backup() throws -> Backup? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try JSONDecoder().decode(Backup.self, from: Data(contentsOf: file))
    }

    func hide(id: UUID) throws {
        let current = try read()
        let original = try backup()?.recovered(current) ?? current
        let data = try JSONEncoder().encode(Backup(id: id, original: original, managesTarget: true))
        try data.write(to: file, options: .atomic)
        try apply(original.hidden, to: current)
    }

    func restore(id: UUID? = nil) throws {
        guard let saved = try backup(), id == nil || saved.id == id else { return }
        let current = try read()
        try apply(saved.recovered(current), to: current)
        try FileManager.default.removeItem(at: file)
    }

    var needsRecovery: Bool { FileManager.default.fileExists(atPath: file.path) }
}

@MainActor
final class SystemDock: ObservableObject {
    static let shared = SystemDock()
    static let preference = "hideSystemDock"
    static var title: String {
        tr("macOS Dock’unu gizle", "Hide the macOS Dock", "Ocultar el Dock de macOS")
    }
    private static let control = DockOverride(
        domain: "com.apple.dock", directory: URL.applicationSupportDirectory.appending(path: "DockDock"),
        restart: {
            for dock in NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock")
            where dock.processIdentifier > 0
                && dock.bundleURL?.path == "/System/Library/CoreServices/Dock.app"
            {
                kill(dock.processIdentifier, SIGTERM)
            }
        })
    @Published private(set) var enabled = false
    @Published private(set) var failed = false
    private var lock: FileHandle?
    private var guardPipe: FileHandle?

    // A blocking read sleeps without polling. Only unexpected EOF launches recovery.
    private func watch(_ id: UUID) throws -> FileHandle {
        guard let executable = Bundle.main.executableURL else { throw DockOverride.Failure.watchdog }
        let pipe = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", #"read -r done || exec "$1" --restore-system-dock "$2""#,
            "DockDock-restore", executable.path, id.uuidString,
        ]
        process.standardInput = pipe
        _ = fcntl(pipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
        return pipe.fileHandleForWriting
    }

    static func recover(id: UUID) throws {
        let lock = try control.acquire()
        defer { try? lock.close() }
        try control.restore(id: id)
    }

    func start() {
        if UserDefaults.standard.bool(forKey: Self.preference) {
            setEnabled(true)
        } else if Self.control.needsRecovery {
            do {
                let lock = try Self.control.acquire()
                defer { try? lock.close() }
                try Self.control.restore()
            } catch { failed = true }
        }
    }

    func setEnabled(_ value: Bool) {
        failed = false
        if value && !enabled {
            let id = UUID()
            do {
                lock = try Self.control.acquire()
                guardPipe = try watch(id)
                try Self.control.hide(id: id)
                enabled = true
            } catch {
                failed = true
                if lock != nil { finish() }
                return
            }
        } else if !value {
            finish()
        }
        UserDefaults.standard.set(enabled, forKey: Self.preference)
    }

    func finish() {
        guard let lock else { return }
        do {
            try Self.control.restore()
            enabled = false
            try? lock.close()
            self.lock = nil
            try? guardPipe?.write(contentsOf: Data("done\n".utf8))
            try? guardPipe?.close()
            guardPipe = nil
        } catch { failed = true }
    }
}

struct SystemDockOptions: View {
    @ObservedObject private var dock = SystemDock.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(SystemDock.title, isOn: Binding(get: { dock.enabled }, set: dock.setEnabled))
                .toggleStyle(.switch)
            Text(
                tr(
                    "İmleci ekran kenarına götürdüğünde macOS Dock’u en az bir saat gizli kalır. Pencereler uygulama simgelerine küçülür. Dock kısa süreliğine yeniden başlar. DockDock’tan çıkınca önceki ayarların geri gelir.",
                    "While DockDock runs, the pointer must stay at the edge for at least an hour. Windows minimize into app icons. Quitting restores your settings. Changing this option restarts the macOS Dock.",
                    "Mientras DockDock esté abierto, el puntero debe permanecer en el borde al menos una hora. Las ventanas se minimizan en el icono de la app. Al salir se restauran tus ajustes. Cambiar esta opción reinicia el Dock de macOS."
                )
            ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if dock.failed {
                Text(
                    tr(
                        "Dock ayarı uygulanamadı. ⌥⌘D ile Dock’u gösterebilirsin.",
                        "Could not update the Dock. Press ⌥⌘D to show it.",
                        "No se pudo ajustar el Dock. Pulsa ⌥⌘D para mostrarlo.")
                )
                .foregroundStyle(.orange)
            }
        }.padding(16).background(Color.panel, in: RoundedRectangle(cornerRadius: 12))
    }
}
