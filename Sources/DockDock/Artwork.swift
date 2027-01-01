import SwiftUI

struct Badge {
    let symbol: String
    let paint: Int
    let glyph: [Int]

    static func forPin(_ pin: Pin) -> Badge? {
        let name = pin.url.deletingPathExtension().lastPathComponent.lowercased()
        if !pin.url.isFileURL {
            return .init(
                symbol: "link", paint: 0x648cf0, glyph: [0x0e, 0x11, 0x21, 0x42, 0x84, 0x48, 0x30, 0])
        }
        switch name {
        case "finder":
            return .init(
                symbol: "folder.fill", paint: 0x4f99d9, glyph: [0, 0xe0, 0xfe, 0x81, 0x81, 0x81, 0xff, 0])
        case "safari", "firefox", "google chrome", "arc", "dia":
            return .init(
                symbol: "safari", paint: 0x419da0, glyph: [0x3c, 0x42, 0x85, 0x99, 0x99, 0xa1, 0x42, 0x3c])
        case "messages":
            return .init(
                symbol: "message.fill", paint: 0x4b9c71,
                glyph: [0, 0x7e, 0xff, 0xff, 0xff, 0x7e, 0x30, 0x20])
        case "mail":
            return .init(
                symbol: "envelope", paint: 0x637db6, glyph: [0, 0xff, 0xc3, 0xa5, 0x99, 0x81, 0xff, 0])
        case "notes":
            return .init(
                symbol: "note.text", paint: 0xca9040, glyph: [0x7e, 0x7e, 0, 0x7e, 0x42, 0x7a, 0x42, 0x7e])
        case "music", "spotify":
            return .init(
                symbol: "music.note", paint: 0xc75972, glyph: [0x07, 0x1f, 0x11, 0x11, 0x17, 0x77, 0x70, 0])
        case "calendar":
            return .init(
                symbol: "calendar", paint: 0xc9533c,
                glyph: [0x24, 0xff, 0x81, 0xff, 0xa5, 0x81, 0xa5, 0xff])
        case "reminders":
            return .init(
                symbol: "list.bullet", paint: 0x6385b6, glyph: [0, 0x9f, 0, 0x9f, 0, 0x9f, 0, 0])
        case "terminal", "iterm":
            return .init(
                symbol: "terminal", paint: 0x335853, glyph: [0, 0x40, 0x20, 0x10, 0x20, 0x4e, 0, 0])
        case "xcode":
            return .init(
                symbol: "hammer", paint: 0x5679dc, glyph: [0x78, 0x3c, 0x1e, 0x36, 0x60, 0xc0, 0, 0])
        case "codex":
            return .init(symbol: "terminal.fill", paint: 0x1666ac, glyph: [0, 126, 66, 98, 82, 106, 126, 0])
        case "claude":
            return .init(symbol: "asterisk", paint: 0xd06038, glyph: [0, 74, 44, 126, 52, 82, 0, 0])
        case "antigravity":
            return .init(symbol: "sparkles", paint: 0x785bea, glyph: [8, 8, 20, 34, 65, 20, 34, 0])
        case "visual studio code", "cursor":
            return .init(
                symbol: "chevron.left.forwardslash.chevron.right", paint: 0x2463b6,
                glyph: [0, 18, 38, 74, 74, 38, 18, 0])
        case "photos":
            return .init(symbol: "photo.fill", paint: 0xbe5462, glyph: [0, 126, 82, 66, 74, 118, 126, 0])
        case "calculator":
            return .init(
                symbol: "plus.forwardslash.minus", paint: 0xb17114, glyph: [0, 126, 66, 126, 90, 66, 90, 126])
        case "activity monitor":
            return .init(
                symbol: "waveform.path.ecg", paint: 0x517267,
                glyph: [0, 0x20, 0x20, 0x52, 0x52, 0x8d, 0x04, 0])
        default: return nil
        }
    }
}

struct PinArtwork: View {
    let pin: Pin
    let theme: Theme
    let size: Double
    @ObservedObject var store: Store

    var body: some View {
        let pack = store.config.active.pack ?? .theme
        let pixel = pack == .pixel || (pack == .theme && theme == .pixel)
        let symbols = pack == .symbols || (pack == .theme && theme == .studio)
        if let icon = store.icons.load(pin.customIcon) {
            Image(nsImage: icon).resizable().scaledToFit()
        } else if pack == .graphite {
            let shape = RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
            ZStack {
                shape.fill(
                    LinearGradient(
                        colors: [Color(hex: 0x434853), Color(hex: 0x141720)], startPoint: .top,
                        endPoint: .bottom))
                shape.strokeBorder(.white.opacity(0.21))
                if let badge = Badge.forPin(pin) {
                    Image(systemName: badge.symbol).font(.system(size: size * 0.44, weight: .medium))
                        .foregroundStyle(.white)
                } else {
                    Image(nsImage: store.image(pin)).resizable().scaledToFit().saturation(0).padding(
                        size * 0.11)
                }
            }.padding(size * 0.06)
        } else if let art = Badge.forPin(pin), pixel || symbols {
            let shape = RoundedRectangle(cornerRadius: pixel ? 4 : size * 0.23)
            let color = Color(hex: art.paint)
            ZStack {
                shape.fill(
                    LinearGradient(
                        colors: [color.opacity(0.97), color.opacity(0.57)], startPoint: .top,
                        endPoint: .bottom)
                )
                shape.strokeBorder(.white.opacity(pixel ? 0.46 : 0.3), lineWidth: pixel ? 2 : 1)
                if pixel {
                    Canvas { ctx, rect in
                        let unit = rect.width / 8
                        for (y, row) in art.glyph.enumerated() {
                            for x in 0..<8 where row & (128 >> x) != 0 {
                                let dot = CGRect(
                                    x: CGFloat(x) * unit, y: CGFloat(y) * unit, width: unit + 0.2,
                                    height: unit + 0.2)
                                ctx.fill(Path(dot), with: .color(.white))
                            }
                        }
                    }.padding(size * 0.16)
                } else {
                    Image(systemName: art.symbol).font(.system(size: size * 0.45, weight: .medium))
                        .foregroundStyle(
                            Color(hex: 0xffe7be))
                }
            }.padding(size * 0.06).shadow(color: .black.opacity(0.28), radius: 1, y: 2)
        } else if pin.url.isFileURL {
            Image(nsImage: store.image(pin)).resizable().scaledToFit()
        } else {
            Image(systemName: "globe").resizable().scaledToFit().padding(size * 0.16)
                .foregroundStyle(.white).background(
                    .blue.gradient, in: RoundedRectangle(cornerRadius: size * 0.22)
                )
                .padding(3)
        }
    }
}
