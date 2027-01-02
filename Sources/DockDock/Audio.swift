import AudioToolbox
import CoreAudio
import SwiftUI

struct Output: Identifiable, Equatable {
    let id: AudioDeviceID
    let name: String
}
enum SoundHardware {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static func property(_ selector: AudioObjectPropertySelector, output: Bool = false, element: UInt32 = 0)
        -> AudioObjectPropertyAddress
    {
        .init(
            mSelector: selector,
            mScope: output ? kAudioDevicePropertyScopeOutput : kAudioObjectPropertyScopeGlobal,
            mElement: element)
    }
    static func read(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
        var address = property(selector)
        var value: UInt32 = 0
        var size: UInt32 = 4
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }
    static func outputs(input: Bool = false) -> [Output] {
        var address = property(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else {
            return []
        }
        var ids = Array(repeating: AudioDeviceID(0), count: Int(size) / 4)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var streams = property(kAudioDevicePropertyStreams, output: true)
            if input { streams.mScope = kAudioDevicePropertyScopeInput }
            var bytes: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &bytes) == noErr, bytes > 0,
                read(id, kAudioDevicePropertyDeviceIsAlive) == 1
            else { return nil }
            var key = property(kAudioObjectPropertyName)
            var name: Unmanaged<CFString>?
            bytes = UInt32(MemoryLayout.size(ofValue: name))
            guard AudioObjectGetPropertyData(id, &key, 0, nil, &bytes, &name) == noErr, let name else {
                return nil
            }
            return Output(id: id, name: name.takeRetainedValue() as String)
        }.sorted { $0.name < $1.name }
    }
    static func volume(_ device: UInt32) -> Float? {
        var key = property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, output: true)
        var value: Float = 0
        var size: UInt32 = 4
        var settable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(device, &key, &settable) == noErr, settable.boolValue,
            AudioObjectGetPropertyData(device, &key, 0, nil, &size, &value) == noErr
        else { return nil }
        return min(1, max(0, value))
    }
}
enum MixerPlayer: String, CaseIterable {
    case music = "Music"
    case spotify = "Spotify"
    case vlc = "VLC"
    var id: String {
        switch self {
        case .music: "com.apple.Music"
        case .spotify: "com.spotify.client"
        case .vlc: "org.videolan.vlc"
        }
    }
    var maximum: Int { self == .vlc ? 256 : 100 }
    func volume(_ set: Int? = nil) -> Double? {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty else { return nil }
        let property = self == .vlc ? "audio volume" : "sound volume"
        let change = set.map { "set \(property) to \(min(maximum,max(0,$0)))" } ?? ""
        let script = """
            with timeout of 3 seconds
                tell application id "\(id)"
                    \(change)
                    return \(property)
                end tell
            end timeout
            """
        var failure: NSDictionary?
        guard let value = NSAppleScript(source: script)?.executeAndReturnError(&failure), failure == nil
        else { return nil }
        return min(1, max(0, Double(value.int32Value) / Double(maximum)))
    }
}
@MainActor final class AudioOutputs: ObservableObject {
    @Published var devices: [Output] = []
    @Published var selected: UInt32 = 0
    @Published var level: Double?
    @Published var mix: [MixerPlayer: Double] = [:]
    @Published var busy: Set<MixerPlayer> = []
    @Published var message = ""
    var preview: Bool { CommandLine.arguments.contains("--preview") }
    var adjusting = false
    func refresh() {
        guard !adjusting else { return }
        if preview {
            devices = [Output(id: 1, name: "MacBook Pro"), Output(id: 2, name: "Studio USB")]
            selected = 1
            level = 0.42
            return
        }
        let list = SoundHardware.outputs()
        if list != devices { devices = list }
        let active = SoundHardware.read(SoundHardware.system, kAudioHardwarePropertyDefaultOutputDevice) ?? 0
        if active != selected { selected = active }
        let volume = active == 0 ? nil : SoundHardware.volume(active).map(Double.init)
        if level != volume { level = volume }
        for player in Array(mix.keys)
        where NSRunningApplication.runningApplications(withBundleIdentifier: player.id).isEmpty {
            mix[player] = nil
        }
    }
    func choose(_ output: Output) {
        guard !preview, SoundHardware.outputs().contains(output) else {
            refresh()
            return
        }
        var key = SoundHardware.property(kAudioHardwarePropertyDefaultOutputDevice)
        var id = output.id
        result(AudioObjectSetPropertyData(SoundHardware.system, &key, 0, nil, 4, &id))
    }
    func volume(_ amount: Double) {
        guard !preview,
            let active = SoundHardware.read(SoundHardware.system, kAudioHardwarePropertyDefaultOutputDevice),
            active == selected
        else {
            refresh()
            return
        }
        var key = SoundHardware.property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, output: true)
        var value = Float(min(1, max(0, amount)))
        result(AudioObjectSetPropertyData(active, &key, 0, nil, 4, &value))
    }
    private func result(_ code: OSStatus) {
        message =
            code == noErr
            ? ""
            : tr(
                "Ses ayarı değiştirilemedi.", "Could not change output settings.",
                "No se pudo cambiar la salida.")
        refresh()
    }
    func player(_ target: MixerPlayer, write: Bool = false) {
        guard !preview, busy.insert(target).inserted else { return }
        let value = write ? mix[target].map { Int(($0 * Double(target.maximum)).rounded()) } : nil
        Task {
            let reading = await Task.detached { target.volume(value) }.value
            busy.remove(target)
            mix[target] = reading
            message =
                reading == nil
                ? tr(
                    "Oynatıcıyı aç ve Otomasyon iznini kontrol et.",
                    "Open the player and check Automation access.",
                    "Abre el reproductor y revisa el permiso de Automatización.") : ""
        }
    }
}
struct OutputFace: View {
    @ObservedObject var audio: AudioOutputs
    let vertical: Bool
    let size: CGFloat
    var body: some View {
        Image(systemName: "speaker.wave.2.fill").font(.system(size: size * 0.43))
        if !vertical {
            VStack(alignment: .leading, spacing: 3) {
                Text(audio.devices.first { $0.id == audio.selected }?.name ?? Widget.audio.title)
                if let level = audio.level {
                    ProgressView(value: level).tint(.primary)
                } else {
                    Text(tr("Çıkış seç", "Select output", "Elegir salida")).opacity(0.7)
                }
            }
        }
    }
}
struct AudioPanel: View {
    @ObservedObject var audio: AudioOutputs
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Ses çıkışı", "Output device", "Dispositivo de salida")).font(.headline)
            ScrollView {
                VStack(spacing: 5) {
                    ForEach(audio.devices) { output in
                        Button {
                            audio.choose(output)
                        } label: {
                            HStack {
                                Image(
                                    systemName: output.id == audio.selected
                                        ? "checkmark.circle.fill" : "circle"
                                )
                                .foregroundStyle(output.id == audio.selected ? Color.mint : Color.secondary)
                                Text(output.name).lineLimit(1)
                                Spacer()
                            }.padding(9).background(
                                .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain)
                    }
                }
            }.frame(height: min(144, CGFloat(audio.devices.count) * 42))
            if audio.level != nil {
                HStack {
                    Image(systemName: "speaker.fill")
                    Slider(value: Binding(get: { audio.level ?? 0 }, set: { audio.level = $0 }), in: 0...1) {
                        editing in
                        audio.adjusting = editing
                        if !editing, let level = audio.level { audio.volume(level) }
                    }.accessibilityLabel(tr("Çıkış sesi", "Output volume", "Volumen de salida"))
                    Text((audio.level ?? 0).formatted(.percent.precision(.fractionLength(0))))
                        .monospacedDigit()
                }
            } else {
                Text(
                    tr(
                        "Ses ayarı aygıttan yapılır.", "Use the device’s volume control.",
                        "Ajusta el volumen en el dispositivo.")
                ).font(.caption)
            }
            Divider()
            Text(tr("Uygulama sesleri", "App volumes", "Volumen por app")).font(.headline)
            ForEach(MixerPlayer.allCases, id: \.self) { player in
                HStack {
                    Text(player.rawValue).frame(width: 76, alignment: .leading)
                    if audio.mix[player] != nil {
                        Slider(
                            value: Binding(get: { audio.mix[player] ?? 0 }, set: { audio.mix[player] = $0 }),
                            in: 0...1
                        ) { editing in
                            if !editing { audio.player(player, write: true) }
                        }.accessibilityLabel(player.rawValue)
                        Button {
                            audio.player(player)
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }.accessibilityLabel(tr("Yenile", "Refresh", "Actualizar"))
                    } else {
                        Spacer()
                        Button(tr("Bağlan", "Connect", "Conectar")) { audio.player(player) }
                    }
                }.disabled(audio.busy.contains(player))
            }
            Text(
                audio.message.isEmpty
                    ? tr(
                        "Oynatıcı açık olmalı. Bağlanırken macOS Otomasyon izni isteyebilir.",
                        "Open the player first. macOS may request Automation access.",
                        "Abre primero el reproductor. macOS puede pedir permiso de Automatización.")
                    : audio.message
            )
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.onDisappear { audio.adjusting = false }.task {
            while !Task.isCancelled {
                audio.refresh()
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
            }
        }
    }
}
