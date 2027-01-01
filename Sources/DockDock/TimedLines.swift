import SwiftUI
import UniformTypeIdentifiers

struct TimedLine: Equatable {
    let time: Double
    let text: String

    static func parse(_ source: String) -> [Self] {
        var offset: Double = 0
        var lines: [Self] = []
        for raw in source.split(whereSeparator: \.isNewline) {
            var rest = raw.drop(while: { $0 == "\u{feff}" || $0.isWhitespace })
            var times: [Double] = []
            while rest.first == "[", let end = rest.firstIndex(of: "]") {
                let token = rest[rest.index(after: rest.startIndex)..<end]
                rest = rest[rest.index(after: end)...]
                if token.hasPrefix("offset:"), let ms = Double(token.dropFirst(7)), abs(ms) < 600000 {
                    offset = ms / 1000
                    continue
                }
                let parts = token.split(separator: ":")
                guard parts.count == 2, let min = Int(parts[0]), (0...600).contains(min),
                    let sec = Double(parts[1]), (0..<60).contains(sec)
                else { continue }
                times.append(Double(min * 60) + sec)
            }
            let text = String(rest.prefix(500)).trimmingCharacters(in: .whitespaces)
            for time in times { lines.append(Self(time: time, text: text)) }
        }
        return lines.map { Self(time: max(0, $0.time + offset), text: $0.text) }.sorted { $0.time < $1.time }
    }
    static func index(in rows: [Self], at position: Double) -> Int? {
        var lo = 0
        var hi = rows.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if rows[mid].time <= position { lo = mid + 1 } else { hi = mid }
        }
        return lo == 0 ? nil : lo - 1
    }
}

struct TimedLines: View {
    @ObservedObject var session: MusicSession
    @ObservedObject var store: Store
    var body: some View {
        VStack(spacing: 6) {
            if !session.lines.isEmpty {
                TimelineView(.periodic(from: .now, by: 0.12)) { tick in
                    let time =
                        session.position
                        + (session.playing ? max(0, tick.date.timeIntervalSince(session.sampleTime)) : 0)
                    let index = TimedLine.index(in: session.lines, at: time) ?? -1
                    VStack(alignment: .leading, spacing: 5) {
                        Text(index >= 0 ? session.lines[index].text : "♪").font(.headline).lineLimit(2)
                        if session.lines.indices.contains(index + 1) {
                            Text(session.lines[index + 1].text).font(.callout).lineLimit(1).opacity(0.48)
                        }
                    }.frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                }
                Button(tr("Sözleri kaldır", "Remove timed lyrics", "Quitar letra")) { session.lines = [] }
            } else if !session.title.isEmpty {
                Button {
                    pick()
                } label: {
                    Label(
                        tr("LRC dosyası seç…", "Choose LRC file…", "Elegir archivo LRC…"),
                        systemImage: "text.quote")
                }
            }
        }.task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled && !session.lines.isEmpty { session.update() }
            }
        }
    }
    private func pick() {
        let track = session.title
        let artist = session.artist
        store.popover = nil
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "lrc") ?? .plainText]
        panel.begin { response in
            if response == .OK, let file = panel.url, session.title == track, session.artist == artist {
                do {
                    let handle = try FileHandle(forReadingFrom: file)
                    defer { try? handle.close() }
                    let data = try handle.read(upToCount: 524289) ?? Data()
                    guard data.count <= 524288, let string = String(data: data, encoding: .utf8) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    let lines = TimedLine.parse(string)
                    guard !lines.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
                    session.lines = lines
                    session.lyricError = ""
                    session.update()
                } catch {
                    session.lyricError = tr(
                        "Zaman damgalı bir UTF-8 LRC dosyası seç (en fazla 512 KiB).",
                        "Choose a timed UTF-8 LRC file up to 512 KiB.",
                        "Elige un LRC con marcas de tiempo en UTF-8 de hasta 512 KiB.")
                }
            }
            if store.popover == nil, store.config.active.widgets.contains(.music) { store.showCard?(.music) }
        }
    }
}
