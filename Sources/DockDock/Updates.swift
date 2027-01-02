import SwiftUI

#if canImport(Sparkle)
    import Sparkle
#endif

enum ReleaseVersion {
    static func components(_ value: String) -> [Int]? {
        let text = value.hasPrefix("v") ? String(value.dropFirst()) : value
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3,
            parts.allSatisfy({ part in
                !part.isEmpty && part.count <= 8 && part.allSatisfy { $0.isASCII && $0.isNumber }
            })
        else { return nil }
        return parts.compactMap { Int($0) }
    }
    static func newer(_ value: String, than current: String) -> Bool {
        guard let next = components(value), let old = components(current) else { return false }
        return old.lexicographicallyPrecedes(next)
    }
}

@MainActor final class ReleaseMonitor: ObservableObject {
    static let shared = ReleaseMonitor()
    @Published private(set) var checking = false
    @Published private(set) var message = ""
    @Published private(set) var available: String?
    private var schedule: Timer?
    var automatic: Bool {
        get {
            #if canImport(Sparkle)
                return driver?.updater.automaticallyChecksForUpdates ?? false
            #else
                return UserDefaults.standard.bool(forKey: "updates.check")
            #endif
        }
        set {
            objectWillChange.send()
            #if canImport(Sparkle)
                driver?.updater.automaticallyChecksForUpdates = newValue
            #else
                UserDefaults.standard.set(newValue, forKey: "updates.check")
                reschedule()
            #endif
        }
    }
    #if canImport(Sparkle)
        private var driver: SPUStandardUpdaterController?
    #endif
    func start() {
        #if canImport(Sparkle)
            driver = SPUStandardUpdaterController(
                startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        #else
            reschedule()
        #endif
    }
    private func reschedule() {
        schedule?.invalidate()
        schedule = nil
        guard automatic else { return }
        let last = UserDefaults.standard.object(forKey: "updates.last") as? Date ?? .distantPast
        let timer = Timer(fire: max(.now, last.addingTimeInterval(86400)), interval: 86400, repeats: true) {
            [weak self] _ in Task { @MainActor in self?.check() }
        }
        timer.tolerance = 600
        RunLoop.main.add(timer, forMode: .common)
        schedule = timer
    }
    func check() {
        #if canImport(Sparkle)
            driver?.checkForUpdates(nil)
        #else
            guard !checking else { return }
            checking = true
            message = ""
            Task {
                defer { checking = false }
                do {
                    let url = URL(string: "https://api.github.com/repos/erenergul/dockdock/releases/latest")!
                    let client = URLSession(
                        configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)
                    defer { client.invalidateAndCancel() }
                    let (data, response) = try await client.data(
                        for: URLRequest(url: url, timeoutInterval: 12))
                    let status = (response as? HTTPURLResponse)?.statusCode
                    guard status == 200 || status == 404 else { throw UtilityError.unavailable }
                    UserDefaults.standard.set(Date.now, forKey: "updates.last")
                    if status == 404 {
                        available = nil
                        message = tr(
                            "Henüz yayımlanmış sürüm yok.", "No release yet.", "Sin versiones publicadas.")
                        return
                    }
                    struct Release: Decodable { var tag_name: String }
                    let tag = try JSONDecoder().decode(Release.self, from: data).tag_name
                    guard ReleaseVersion.components(tag) != nil else { throw UtilityError.invalid }
                    available = ReleaseVersion.newer(tag, than: BuildInfo.version) ? tag : nil
                    if available == nil { message = tr("Güncelsin.", "Up to date.", "Al día.") }
                } catch { message = error.localizedDescription }
            }
        #endif
    }
}

struct UpdateOptions: View {
    @ObservedObject var monitor = ReleaseMonitor.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Toggle(
                    tr(
                        "Güncellemeleri otomatik denetle", "Automatically check for updates",
                        "Buscar actualizaciones automáticamente"), isOn: $monitor.automatic)
                Spacer()
                if monitor.checking { ProgressView().controlSize(.small) }
                Button(tr("Şimdi denetle", "Check now", "Buscar ahora")) { monitor.check() }.disabled(
                    monitor.checking)
            }
            if !monitor.message.isEmpty { Text(monitor.message).font(.caption) }
            #if !canImport(Sparkle)
                Text(
                    tr(
                        "Yerel derleme · Yeni sürümler GitHub’da açılır. İmzayı korumak için otomatik kurulum kapalı.",
                        "Local build · Releases open on GitHub. Manual installation preserves your signing choice.",
                        "Versión local · Instalación manual para conservar la firma.")
                ).font(.caption).foregroundStyle(.secondary)
                if let value = monitor.available {
                    Link(
                        "DockDock " + value + " ↗",
                        destination: URL(string: "https://github.com/erenergul/dockdock/releases/latest")!)
                }
            #endif
        }.padding(14).background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }
}
