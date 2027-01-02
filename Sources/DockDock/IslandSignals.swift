import AVFoundation
import CoreAudio
import SwiftUI

struct TransferProgress: Equatable {
    var bytes: Int64
    var total: Int64?
    var fraction: Double? {
        guard let total, total > 0 else { return nil }
        return min(1, max(0, Double(bytes) / Double(total)))
    }
    var label: String {
        if let fraction { return "\(Int(fraction*100))%" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
    static func scan(in directory: URL, now: Date) -> Self? {
        let keys: Set<URLResourceKey> = [
            .isSymbolicLinkKey, .contentModificationDateKey, .fileSizeKey, .isDirectoryKey,
        ]
        guard
            let files = try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        else { return nil }
        var latest: Date = .distantPast
        var result: Self?
        for file in files where ["crdownload", "part", "download"].contains(file.pathExtension.lowercased()) {
            guard let attrs = try? file.resourceValues(forKeys: keys), attrs.isSymbolicLink != true else {
                continue
            }
            var date = attrs.contentModificationDate ?? .distantPast
            var bytes = Int64(attrs.fileSize ?? 0)
            var total: Int64?
            if attrs.isDirectory == true {
                let info = file.appendingPathComponent("Info.plist")
                guard let meta = try? info.resourceValues(forKeys: keys), meta.isSymbolicLink == false,
                    (meta.fileSize ?? Int.max) < 262144,
                    let data = try? Data(contentsOf: info),
                    let dict = try? PropertyListSerialization.propertyList(from: data, format: nil)
                        as? [String: Any]
                else { continue }
                total = dict["DownloadEntryProgressTotalToLoad"] as? Int64
                bytes = dict["DownloadEntryProgressBytesSoFar"] as? Int64 ?? 0
                let part = file.appendingPathComponent(file.deletingPathExtension().lastPathComponent)
                if let props = try? part.resourceValues(forKeys: keys), props.isSymbolicLink == false {
                    date = max(date, props.contentModificationDate ?? .distantPast)
                    bytes = max(bytes, Int64(props.fileSize ?? 0))
                }
            }
            if date > latest && now.timeIntervalSince(date) < 45 {
                latest = date
                result = Self(bytes: bytes, total: total)
            }
        }
        return result
    }
}
struct IslandSignal: Equatable {
    let symbol: String
    let title: String
    let detail: String
    var progress: Double? = nil
    var target: Widget?
    var tint: Color {
        switch symbol {
        case "record.circle": .red
        case "mic.fill": .orange
        case "video.fill", "airpodspro": .mint
        default: .cyan
        }
    }
}
@MainActor final class SignalSource {
    private var lastPortCheck = Date.distantPast
    private var lastDownload = Date.distantPast
    private var lastPrivacy = Date.distantPast
    private var privacy: IslandSignal?
    private var port: UInt32?
    private var transfer: TransferProgress?
    private var reading = false
    private var transient: (IslandSignal, Date)?
    var recording: Date?
    private let prefs = UserDefaults.standard
    var network: Bool { prefs.bool(forKey: "island.network") }
    private func refreshPrivacy(_ store: Store) {
        let inUse =
            SoundHardware.read(SoundHardware.system, kAudioHardwarePropertyDefaultInputDevice).map {
                SoundHardware.read($0, kAudioDevicePropertyDeviceIsRunningSomewhere) == 1
            } ?? false
        let video =
            AVCaptureDevice.default(for: .video)?.isInUseByAnotherApplication == true
            || store.popover == Widget.tool(.camera).rawValue
        let mic = inUse || store.doki.waiting || store.doki.phase == .listening
        privacy =
            video || mic
            ? IslandSignal(
                symbol: video ? "video.fill" : "mic.fill",
                title: video
                    ? (mic ? "Kamera + Mic" : tr("Kamera", "Camera", "Cámara"))
                    : tr("Mikrofon", "Microphone", "Micrófono"), detail: tr("Etkin", "Active", "En uso"),
                target: video ? nil : .tool(.microphone)) : nil
    }
    private func audioChange(now: Date) {
        guard
            let current = SoundHardware.read(SoundHardware.system, kAudioHardwarePropertyDefaultOutputDevice),
            current != port
        else { return }
        let was = port
        port = current
        guard let output = SoundHardware.outputs().first(where: { $0.id == current }) else { return }
        if was != nil {
            transient = (
                IslandSignal(
                    symbol: "speaker.wave.2.fill", title: tr("Ses çıkışı", "Audio output", "Salida"),
                    detail: output.name, target: .audio), now
            )
        }
        guard output.name.localizedCaseInsensitiveContains("airpods") else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            let line = try? await PodBattery.connected().first(where: { $0.contains(output.name) })
            guard let self, self.port == current else { return }
            let power = line?.components(separatedBy: " · ").dropFirst().joined(separator: " ") ?? ""
            self.transient = (
                IslandSignal(
                    symbol: "airpodspro", title: "AirPods",
                    detail: power.isEmpty ? tr("Bağlı", "Connected", "Conectado") : power,
                    target: .tool(.airpods)), .now
            )
        }
    }
    func tick(store: Store, now: Date) -> IslandSignal? {
        guard !CommandLine.arguments.contains("--preview"), store.config.islandEnabled != false else {
            return nil
        }
        if prefs.bool(forKey: "island.devices"), now.timeIntervalSince(lastPortCheck) > 1.8 {
            lastPortCheck = now
            audioChange(now: now)
        }
        if prefs.bool(forKey: "island.privacy"), now.timeIntervalSince(lastPrivacy) > 1.8 {
            lastPrivacy = now
            refreshPrivacy(store)
        }
        if prefs.bool(forKey: "island.downloads"), !reading,
            now.timeIntervalSince(lastDownload) > (transfer == nil ? 8 : 2)
        {
            reading = true
            lastDownload = now
            Task { [weak self] in
                let progress = await Task.detached(priority: .utility) {
                    TransferProgress.scan(in: .downloadsDirectory, now: now)
                }.value
                self?.transfer = progress
                self?.reading = false
            }
        }
        if let recording {
            let seconds = max(0, Int(now.timeIntervalSince(recording)))
            return IslandSignal(
                symbol: "record.circle", title: tr("Ekran kaydı", "Recording", "Grabación"),
                detail: String(format: "%02d:%02d", seconds / 60, seconds % 60), target: .tool(.capture))
        }
        if let (value, date) = transient, prefs.bool(forKey: "island.devices"),
            now.timeIntervalSince(date) < 6
        {
            return value
        }
        if let privacy, prefs.bool(forKey: "island.privacy") { return privacy }
        if let transfer, prefs.bool(forKey: "island.downloads") {
            return IslandSignal(
                symbol: "arrow.down.circle", title: Widget.downloads.title, detail: transfer.label,
                progress: transfer.fraction, target: .downloads)
        }
        if network && !store.focus.inProgress && !store.media.playing
            && store.agenda.upcoming.allSatisfy({
                $0.allDay || $0.start.timeIntervalSince(now) > 3600 || $0.end <= now
            })
        {
            return IslandSignal(
                symbol: "network", title: "↓ " + store.metrics.down, detail: "↑ " + store.metrics.up,
                target: .network)
        }
        return nil
    }
}

struct SignalOptions: View {
    @AppStorage("island.devices") var devices = false
    @AppStorage("island.downloads") var downloads = false
    @AppStorage("island.privacy") var privacy = false
    @AppStorage("island.network") var network = false
    var body: some View {
        DisclosureGroup(tr("Sistem göstergeleri", "System indicators", "Indicadores")) {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(
                    tr("AirPods ve ses çıkışı", "AirPods and audio output", "AirPods y salida de audio"),
                    isOn: $devices)
                Toggle(
                    tr(
                        "İndirilenler klasöründe devam eden aktarımlar", "Transfers in Downloads",
                        "Transferencias en Descargas"), isOn: $downloads)
                Toggle(
                    tr(
                        "Varsayılan kamera ve mikrofon etkinliği", "Default camera and microphone activity",
                        "Actividad de cámara y micrófono"), isOn: $privacy)
                Toggle(
                    tr("Boştayken ağ hızı", "Network speed while idle", "Velocidad de red en reposo"),
                    isOn: $network)
                Text(
                    tr(
                        "Kamera ve mikrofon göstergeleri yaklaşık bilgi verir. Gizlilik için macOS göstergelerini kullan.",
                        "Device indicators are estimates. Use macOS indicators for privacy.",
                        "Indicadores aproximados. Consulta macOS para la privacidad.")
                ).font(.caption).foregroundStyle(.secondary)
            }.padding(.vertical, 8)
        }
    }
}

struct SignalStrip: View {
    let item: IslandSignal
    let layout: IslandGeometry
    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 0) {
                Label(item.title, systemImage: item.symbol).foregroundStyle(item.tint).frame(
                    maxWidth: .infinity)
                Color.clear.frame(width: layout.cutout)
                Text(item.detail).monospacedDigit().contentTransition(.numericText()).frame(
                    maxWidth: .infinity)
            }.lineLimit(1).minimumScaleFactor(0.68).font(
                .system(size: 12, weight: .semibold, design: .rounded)
            ).padding(.horizontal, 12).frame(height: layout.band)
            if let value = item.progress {
                ProgressView(value: value).tint(item.tint).padding(.horizontal, 32)
            } else {
                Capsule().fill(item.tint.opacity(0.52)).frame(width: 38, height: 3)
            }
        }
    }
}
