import SwiftUI
import UniformTypeIdentifiers

struct ThemeFinish: Codable, Equatable {
    var start = 0x214264
    var end = 0x231b41
    var radius = 19.0
    var shadow = 3.0
    var transparency = 0.12
    var valid: Bool {
        (0...0xffffff).contains(start) && (0...0xffffff).contains(end) && (0...36).contains(radius)
            && (0...15).contains(shadow) && (0...0.9).contains(transparency)
    }
}

struct ThemeFile: Codable, Equatable {
    var theme: Theme
    var finish: ThemeFinish?
    var glass: Double
    var moving: Bool
    static func decode(_ data: Data) throws -> Self {
        guard data.count <= 8192 else { throw UtilityError.invalid }
        let item = try JSONDecoder().decode(Self.self, from: data)
        guard item.finish?.valid != false, (0...1).contains(item.glass) else { throw UtilityError.invalid }
        return item
    }
}

struct ThemeWorkshop: View {
    @ObservedObject var store: Store
    @State private var error = ""
    private var finish: Binding<ThemeFinish> {
        Binding(
            get: { store.config.active.customFinish ?? ThemeFinish() },
            set: { store.config.active.customFinish = $0 })
    }
    private func color(_ key: WritableKeyPath<ThemeFinish, Int>) -> Binding<Color> {
        Binding(
            get: { Color(hex: finish.wrappedValue[keyPath: key]) },
            set: { c in
                guard let rgb = NSColor(c).usingColorSpace(.sRGB) else { return }
                finish.wrappedValue[keyPath: key] = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
                    .reduce(0) { $0 * 256 + Int((min(1, max(0, $1)) * 255).rounded()) }
            })
    }
    private func transfer(_ save: Bool) {
        do {
            error = ""
            if save {
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.json]
                panel.nameFieldStringValue = "DockDock-theme.json"
                guard panel.runModal() == .OK, let url = panel.url else { return }
                let s = store.config.active
                let theme = ThemeFile(
                    theme: s.theme, finish: s.customFinish, glass: s.transparency,
                    moving: store.config.themeMotion != false)
                try JSONEncoder().encode(theme).write(to: url, options: .atomic)
            } else {
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.json]
                guard panel.runModal() == .OK, let url = panel.url else { return }
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                let item = try ThemeFile.decode(handle.read(upToCount: 8193) ?? Data())
                var config = store.config
                config.active.theme = item.theme
                config.active.customFinish = item.finish
                config.active.transparency = item.glass
                config.themeMotion = item.moving
                store.config = config
            }
        } catch { self.error = error.localizedDescription }
    }
    var body: some View {
        DisclosureGroup(tr("Tema atölyesi", "Theme workshop", "Taller de temas")) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Toggle(
                        tr("Özel yüzey", "Custom surface", "Superficie propia"),
                        isOn: Binding(
                            get: { store.config.active.customFinish != nil },
                            set: { store.config.active.customFinish = $0 ? ThemeFinish() : nil })
                    ).toggleStyle(.switch)
                    Spacer()
                    Button(tr("İçe aktar", "Import", "Importar")) { transfer(false) }
                    Button(tr("Paylaş…", "Export…", "Exportar…")) { transfer(true) }
                }
                if store.config.active.customFinish != nil {
                    HStack {
                        ColorPicker(
                            tr("Başlangıç", "Start", "Inicio"), selection: color(\.start),
                            supportsOpacity: false)
                        ColorPicker(
                            tr("Bitiş", "End", "Fin"), selection: color(\.end), supportsOpacity: false)
                        Surface(theme: store.config.active.theme, radius: 12, finish: finish.wrappedValue)
                            .frame(width: 130, height: 38)
                    }
                    Grid(alignment: .leading) {
                        GridRow {
                            Text(tr("Köşe", "Corner", "Esquina"))
                            Slider(value: finish.radius, in: 0...36, step: 1)
                        }
                        GridRow {
                            Text(tr("Gölge", "Shadow", "Sombra"))
                            Slider(value: finish.shadow, in: 0...15, step: 1)
                        }
                        GridRow {
                            Text(tr("Şeffaflık", "Transparency", "Transparencia"))
                            Slider(value: finish.transparency, in: 0...0.9)
                        }
                    }
                }
                Toggle(
                    tr(
                        "Tüm alanlarda tema hareketi", "Theme motion in all spaces",
                        "Animación en todos los espacios"),
                    isOn: Binding(
                        get: { store.config.themeMotion != false }, set: { store.config.themeMotion = $0 }))
                if !error.isEmpty { Text(error).foregroundStyle(.orange) }
            }.padding(.top, 10)
        }.padding(14).background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct DynamicSurface: View {
    @State private var hue = 0.57
    @Environment(\.scenePhase) private var phase
    private func update() {
        guard let screen = NSScreen.main, let url = NSWorkspace.shared.desktopImageURL(for: screen) else {
            return
        }
        Task {
            let result = await Task.detached(priority: .utility) { () -> Double? in
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                    let image = CGImageSourceCreateThumbnailAtIndex(
                        source, 0,
                        [
                            kCGImageSourceThumbnailMaxPixelSize: 16,
                            kCGImageSourceCreateThumbnailFromImageAlways: true,
                        ] as CFDictionary),
                    let ctx = CGContext(
                        data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                else { return nil }
                ctx.interpolationQuality = .high
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                guard let p = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
                return NSColor(
                    srgbRed: CGFloat(p[0]) / 255, green: CGFloat(p[1]) / 255, blue: CGFloat(p[2]) / 255,
                    alpha: 1
                ).hueComponent
            }.value
            if let result { hue = result }
        }
    }
    var body: some View {
        TimelineView(.periodic(from: .now, by: 300)) { tick in
            let hour = Calendar.current.component(.hour, from: tick.date)
            let v = (7..<19).contains(hour) ? 0.44 : 0.23
            LinearGradient(
                colors: [
                    Color(hue: hue, saturation: 0.62, brightness: v),
                    Color(
                        hue: (hue + 0.12).truncatingRemainder(dividingBy: 1), saturation: 0.73,
                        brightness: v * 0.55),
                ], startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .onChange(of: tick.date, initial: true) { update() }
            .onChange(of: phase) { _, value in if value == .active { update() } }
            .onReceive(
                NSWorkspace.shared.notificationCenter.publisher(
                    for: NSWorkspace.activeSpaceDidChangeNotification)
            ) { _ in update() }
        }
    }
}

extension SceneDrawing {
    func extended(_ theme: Theme, _ c: inout GraphicsContext) {
        let w = width
        let h = height
        let t = time
        let p = theme.palette
        func seed(_ i: Int) -> Double {
            let n = sin(Double(i) * 127.1 + 311.7) * 43758.5453
            return n - floor(n)
        }
        func halo(_ x: Double, _ y: Double, _ r: Double, _ color: Color) {
            c.fill(
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                with: .radialGradient(
                    Gradient(colors: [color, .clear]), center: CGPoint(x: x, y: y), startRadius: 0,
                    endRadius: r))
        }
        func box(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ color: Color) {
            c.fill(Path(CGRect(x: x, y: y, width: a, height: b)), with: .color(color))
        }
        func dot(_ x: Double, _ y: Double, _ r: Double, _ color: Color) {
            c.fill(
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(color))
        }
        func line(_ x: Double, _ y: Double, _ u: Double, _ v: Double, _ color: Color, _ thickness: Double = 1)
        {
            var path = Path()
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: u, y: v))
            c.stroke(path, with: .color(color), lineWidth: thickness)
        }
        let count = Int(w / max(1, h)) + 1
        switch theme {
        case .neonRain:
            let moon = w * 0.72
            halo(moon, h * 0.42, h * 0.83, .pink.opacity(0.46))
            dot(moon, h * 0.43, h * 0.33, Color(hex: 0xff97bc))
            for i in 0...count * 5 {
                let x = Double(i) * h / 5
                let y = h * (0.35 + seed(i * 17) * 0.54)
                box(x, y, h * 0.205, h, p[3].opacity(0.9))
            }
            var x = 0.0
            var index = 0
            while x < w {
                let width = h * (0.19 + 0.39 * seed(index + 57))
                let y = h * (0.22 + seed(index) * 0.61)
                let light = index.isMultiple(of: 3) ? p[6] : Color.pink
                box(x, y, width, h, p[0])
                if index.isMultiple(of: 3) {
                    box(x + width * 0.33, y - h * 0.15, 1, h * 0.15, p[0])
                    dot(x + width * 0.33, y - h * 0.15, 1, light)
                    halo(x + width * 0.33, y - h * 0.15, 6, light.opacity(0.7))
                }
                box(x, y, width * 0.95, 1, light)
                box(x + width * 0.85, y, 1.1, h * 0.35, light.opacity(0.66))
                for j in 1...6 {
                    for k in 0...1 where seed(index * 43 + j * 2 + k) > 0.38 {
                        box(
                            x + width * (0.12 + Double(k) * 0.35), y + Double(j) * 4, width * 0.23, 1.4,
                            p[2].opacity(0.8))
                    }
                }
                x += width
                index += 1
            }
            var rain = Path()
            for i in 0..<count * 5 {
                let y = (t * 1.8 + seed(i * 13)).truncatingRemainder(dividingBy: 1) * h
                let x = w * seed(i)
                rain.move(to: .init(x: x, y: y))
                rain.addLine(to: .init(x: x - 2, y: y + 7))
            }
            c.stroke(rain, with: .color(.cyan.opacity(0.62)), lineWidth: 0.9)
        case .lofiRoom:
            let unit = h / 24
            box(0, 20 * unit, w, h, p[5])
            let center = (w - min(w, h * 3)) / 2
            let u = min(unit, w / 72)
            let x = center
            box(0, 20 * u, w, 1.3 * u, p[2])
            box(x, 2 * u, 28 * u, 18 * u, p[0])
            for j in 0...12 {
                let v = Double(j) / 13
                box(
                    x + u, (3 + v * 16) * u, 26 * u, 1.32 * u,
                    Color(hue: 0.77 + 0.21 * v, saturation: 0.42, brightness: 0.48 + 0.48 * v))
            }
            dot(x + 8 * u, 9 * u, 3.5 * u, p[2])
            for i in 0...9 {
                let y = (13 + seed(i) * 5) * u
                box(x + Double(i) * 2.7 * u, y, 2.72 * u, 20 * u - y, p[3])
            }
            box(x + 14 * u, 2 * u, u, 18 * u, p[0])
            box(x, 11 * u, 28 * u, u, p[0])
            box(x + 32 * u, 6 * u, 20 * u, 12 * u, p[0])
            box(x + 34 * u, 8 * u, 16 * u, 8 * u, p[4])
            for j in 0...3 {
                box(
                    x + 35 * u, Double(9 + j * 2) * u, Double(4 + j * 2) * u, u,
                    j % 2 == 0 ? p[6] : Color(hex: 0xc1eacf))
            }
            box(x + 40 * u, 18 * u, 4 * u, 2 * u, p[0])
            box(x + 56 * u, 16 * u, 5 * u, 4 * u, p[2])
            box(x + 61 * u, 17 * u, 1.5 * u, 2 * u, p[6])
            for j in 0...4 {
                box(
                    x + u * (58 + sin(t * 2 + Double(j))), u * Double(14 - j), u, u,
                    .white.opacity(0.65 - Double(j) * 0.11))
            }
            let lamp = x + 68 * u
            halo(lamp, 15 * u, 11 * u, .orange.opacity(0.5))
            line(lamp + 3 * u, 20 * u, lamp + 5 * u, 6 * u, p[0], 2 * u)
            line(lamp + 5 * u, 6 * u, lamp, 7 * u, p[0], 2 * u)
            box(lamp - 3 * u, 6 * u, 6 * u, 3 * u, p[3])
            box(lamp - 4 * u, 9 * u, 8 * u, u, p[2])
            for i in 0..<(count * 4) {
                let j = Double(i) * 6 * u
                if j > center - 9 * u && j < center + 78 * u { continue }
                if i % 7 < 4 {
                    let a = (4 + seed(i) * 7) * u
                    box(j, 20 * u - a, 5 * u, a, p[3 + i % 3])
                    box(j, 21 * u - a, 5 * u, u, p[6])
                } else if i % 7 == 5 {
                    box(j, 14 * u, 6 * u, 6 * u, p[3])
                    for k in 0...3 {
                        let px = j + Double(k) * 3 * u - 1.5 * u
                        let py = Double(k % 2 == 0 ? 8 : 11) * u
                        line(j + 3 * u, 14 * u, px, py, .mint, 1.5 * u)
                        box(px - u, py - 2 * u, 2.5 * u, 3 * u, .teal)
                    }
                }
            }
        case .deepSpace:
            for i in 0...count { halo(seed(i * 43) * w, 0.95 * h, h * 1.16, p[2].opacity(0.19)) }
            for i in 0..<count * 6 {
                dot(
                    seed(i) * w, seed(i * 7) * h, i % 3 == 0 ? 1.25 : 0.72,
                    .white.opacity(0.65 + 0.32 * sin(t + Double(i))))
            }
            let x = w * 0.73
            let y = h * 0.53
            halo(x, y, h * 0.64, p[2].opacity(0.56))
            dot(x, y, h * 0.34, p[2])
            dot(x + h * 0.08, y - h * 0.04, h * 0.29, p[3])
            c.stroke(
                Path(ellipseIn: CGRect(x: x - h * 0.56, y: y - h * 0.1, width: h * 1.12, height: h * 0.2)),
                with: .color(p[6]), lineWidth: 1.5)
            let a = t.truncatingRemainder(dividingBy: 5)
            if a < 1.3 { line(w * 0.42 - h * a, a * h, w * 0.42 - h * a + 23, a * h - 16, p[6], 1.5) }
        case .ocean:
            halo(w * 0.77, h * 0.45, h * 0.77, .orange.opacity(0.46))
            dot(w * 0.77, h * 0.37, h * 0.25, Color(hex: 0xffd799))
            for i in 0..<4 {
                let x = w * 0.21 + Double(i) * 16 + sin(t * 0.42) * 6
                let y = h * (0.19 + seed(i) * 0.13)
                line(x - 4, y - 1.5, x, y, p[0])
                line(x, y, x + 4, y - 2, p[0])
            }
            for layer in 0...3 {
                var path = Path()
                path.move(to: .init(x: 0, y: h))
                for x in stride(from: 0.0, through: w + 4, by: 4) {
                    let phase = x * 0.048 + Double(layer) * 1.9 + t * (layer % 2 == 0 ? 1.3 : -1.1)
                    let y = h * (0.45 + Double(layer) * 0.14 + sin(phase) * 0.11 + cos(phase * 0.47) * 0.055)
                    path.addLine(to: .init(x: x, y: y))
                }
                path.addLine(to: .init(x: w, y: h))
                path.closeSubpath()
                c.fill(path, with: .color(p[[1, 3, 4, 5][layer]]))
                c.stroke(path, with: .color(p[6].opacity(0.7)), lineWidth: 1)
            }
        case .forest:
            for i in 0...count * 2 {
                let x = Double(i) * h / 2
                let y = (0.06 + seed(i) * 0.37) * h
                let sway = sin(t * 1.35 + Double(i)) * h * 0.04
                for j in 0...2 {
                    let base = y + h * Double(j) * 0.16
                    let r = h * (0.17 + Double(j) * 0.07)
                    var path = Path()
                    path.move(to: .init(x: x + sway, y: base))
                    path.addLine(to: .init(x: x - r, y: base + h * 0.43))
                    path.addLine(to: .init(x: x + r, y: base + h * 0.43))
                    path.closeSubpath()
                    c.fill(path, with: .color(p[i % 2 == 0 ? 4 : 3]))
                }
            }
            for i in 0..<count * 2 {
                let x = seed(i) * w + cos(t + Double(i)) * 4
                let y = (0.5 + 0.32 * sin(t * 0.7 + Double(i) * 3)) * h
                halo(x, y, 5, p[6].opacity(0.65))
                dot(x, y, 1.05, p[6])
            }
        default: break
        }
    }
}
