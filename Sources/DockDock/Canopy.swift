import SwiftUI

extension Theme {
    var illustrated: Bool {
        [
            .neonRain, .lofiRoom, .deepSpace, .ocean, .forest, .aurora, .pixel, .blossom, .studio, .kelp,
            .eclipse, .cinder, .alpine,
        ].contains(self)
    }
    func height(icon: CGFloat) -> CGFloat {
        guard illustrated else { return 0 }
        return (icon * (self == .studio ? 0.66 : 1.15)).rounded()
    }
}

struct Canopy: View {
    let theme: Theme
    var moving = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        let still = !moving || reduceMotion || lowPower
        Group {
            if theme == .kelp && !still {
                KelpScene()
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 20, paused: still)) { timeline in
                    Canvas { context, size in
                        let t = still ? 6.5 : timeline.date.timeIntervalSinceReferenceDate
                        guard size.width > 0, size.height > 0 else { return }
                        let scene = SceneDrawing(width: size.width, height: size.height, time: t)
                        switch theme {
                        case .neonRain, .lofiRoom, .deepSpace, .ocean, .forest:
                            scene.extended(theme, &context)
                        case .aurora: scene.aurora(&context)
                        case .blossom: scene.blossom(&context)
                        case .pixel: scene.skyline(&context)
                        case .studio: scene.lanterns(&context)
                        case .kelp, .eclipse, .cinder, .alpine: scene.landscape(theme, &context)
                        default: break
                        }
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct SceneDrawing {
    let width: CGFloat
    let height: CGFloat
    let time: Double

    func noise(_ seed: Int) -> Double {
        let x = sin(Double(seed) * 78.233 + 5.321) * 28463.724
        return x - floor(x)
    }

    private func glow(_ c: inout GraphicsContext, _ point: CGPoint, _ radius: Double, _ color: Color) {
        let bounds = CGRect(
            x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
        c.fill(
            Path(ellipseIn: bounds),
            with: .radialGradient(
                Gradient(colors: [color, .clear]), center: point, startRadius: 0, endRadius: radius))
    }

    func aurora(_ c: inout GraphicsContext) {
        let h = height
        let w = width
        let area = Path(CGRect(x: 0, y: 0, width: w, height: h))
        c.fill(
            area,
            with: .linearGradient(
                Gradient(colors: [.clear, Color(hex: 0x0e244b).opacity(0.46), Color(hex: 0x102137)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        for band in 0...2 {
            let phase = Double(band) * 2.6
            let colors = [0x37ffd0, 0x31caff, 0xb574ff]
            let color = Color(hex: colors[band])
            var path = Path()
            path.move(to: CGPoint(x: 0, y: 0))
            for x in stride(from: 0.0, through: w + 5, by: 5) {
                let wave =
                    sin(x * 0.012 + time * 0.31 + phase) * 0.22 + cos(x * 0.023 - time * 0.42 + phase) * 0.12
                path.addLine(to: CGPoint(x: x, y: h * (0.58 + wave)))
            }
            path.addLine(to: CGPoint(x: w, y: 0))
            path.closeSubpath()
            c.drawLayer { layer in
                layer.addFilter(.blur(radius: max(1, h * 0.052)))
                layer.fill(
                    path,
                    with: .linearGradient(
                        Gradient(colors: [.clear, color.opacity(0.48), color.opacity(0.92)]),
                        startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.8)))
            }
        }
        for i in 0..<Int(w / 8) {
            let x = noise(391 + i) * w
            let y = noise(i) * h * 0.65
            let d = 0.8 + noise(i + 89) * 1.3
            c.fill(
                Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)),
                with: .color(.white.opacity(0.6 + 0.35 * sin(Double(i) * 2.2 + time * 1.3))))
        }
        let moon = CGPoint(x: w * 0.76, y: h * 0.39)
        glow(&c, moon, h * 0.39, .white.opacity(0.55))
        c.fill(
            Path(
                ellipseIn: CGRect(
                    x: moon.x - h * 0.144, y: moon.y - h * 0.144, width: h * 0.288, height: h * 0.288)),
            with: .color(Color(hex: 0xeaffff)))
        for layer in 0...1 {
            var peaks = Path()
            peaks.move(to: CGPoint(x: 0, y: h))
            for x in stride(from: 0.0, through: w + 2, by: 2) {
                let distance = abs(
                    (x / h * 0.51 + Double(layer) * 0.39).truncatingRemainder(dividingBy: 1) - 0.5)
                let y =
                    0.44 + distance * 0.65 + 0.19 * Double(layer) + noise(Int(x)) * 0.055 + sin(x * 0.044)
                    * 0.07
                peaks.addLine(to: CGPoint(x: x, y: h * y))
            }
            peaks.addLine(to: CGPoint(x: w, y: h))
            c.fill(peaks, with: .color(Color(hex: layer == 0 ? 0x244b64 : 0x162e47)))
        }
        var forest = Path()
        for i in 0...Int(w / 6) {
            let x = Double(i) * 6
            let size = (0.15 + noise(i + 652) * 0.32) * h
            for row in 0...2 {
                let y = h - size + Double(row) * size * 0.21
                let span = size * (0.12 + Double(row) * 0.056)
                forest.move(to: CGPoint(x: x, y: y))
                forest.addLine(to: CGPoint(x: x - span, y: y + size * 0.6))
                forest.addLine(to: CGPoint(x: x + span, y: y + size * 0.6))
                forest.closeSubpath()
            }
        }
        c.fill(forest, with: .color(Color(hex: 0x0c2033)))
    }

    func skyline(_ c: inout GraphicsContext) {
        let h = height
        let w = width
        let u = max(1, round(h / 23))
        let sun = CGPoint(x: (w * 0.25).rounded(), y: h * 0.43)
        glow(&c, sun, h * 0.43, .pink.opacity(0.55))
        for i in -7...7 where i != 3 && i != 5 {
            let r = round(sqrt(56.25 - Double(i * i))) * u
            let strip = CGRect(x: sun.x - r, y: sun.y + Double(i) * u, width: r * 2, height: u)
            c.fill(
                Path(strip), with: .color(Color(hex: i < -2 ? 0xffe29b : (i < 2 ? 0xff9557 : 0xff507e))))
        }
        for layer in 0...1 {
            var x = 0.0
            var i = layer * 359
            while x < w {
                let bw = (4 + floor(noise(i) * 10)) * u
                let top = (h * (0.18 + noise(i + 58) * 0.51 + Double(layer) * 0.24)).rounded()
                let shade = layer == 0 ? Color(hex: 0x59428b) : Color(hex: 0x1a153b)
                c.fill(Path(CGRect(x: x, y: top, width: bw, height: h - top)), with: .color(shade))
                if i % 4 == 1 {
                    c.fill(
                        Path(CGRect(x: x + bw / 2, y: top - 3 * u, width: u, height: u * 4)),
                        with: .color(shade))
                    c.fill(
                        Path(CGRect(x: x + bw / 2, y: top - 3 * u, width: u, height: u)),
                        with: .color(.pink.opacity(sin(time * 3 + Double(i)) > 0 ? 1 : 0.34)))
                }
                var windows = Path()
                for row in 1...5 where top + Double(2 * row) * u < h {
                    for col in 1...3 where Double(col * 2) * u < bw && noise(i + row * 17 + col * 11) > 0.41 {
                        windows.addRect(
                            CGRect(
                                x: x + Double(col * 2) * u - u, y: top + Double(row * 2) * u, width: u,
                                height: u))
                    }
                }
                let neon: [Int] = [0xff91c5, 0x75e4ff, 0xffce80, 0xc096ff]
                c.fill(windows, with: .color(Color(hex: neon[i % 4]).opacity(layer == 1 ? 0.86 : 0.44)))
                x += bw + Double(layer) * u
                i += 1
            }
        }
        let rail = CGRect(x: 0, y: h - 1.5 * u, width: w, height: u)
        c.fill(Path(rail), with: .color(Color(hex: 0x9188e0)))
        let train = (time * 48).truncatingRemainder(dividingBy: w + 100 * u) - 80 * u
        for i in 0...3 {
            let x = (train + Double(i) * 16 * u).rounded()
            c.fill(
                Path(CGRect(x: x, y: h - 5.5 * u, width: 15 * u, height: u * 4)),
                with: .color(Color(hex: 0x796fec)))
            for j in 0...3 {
                c.fill(
                    Path(CGRect(x: x + u + Double(j) * 3.5 * u, y: h - 5 * u, width: 2.5 * u, height: 2 * u)),
                    with: .color(Color(hex: 0xffe1ad)))
            }
        }
    }

    func blossom(_ c: inout GraphicsContext) {
        let h = height
        let w = width
        for end in [false, true] {
            let span = min(w * 0.47, h * 7)
            var canopy = c
            if end {
                canopy.translateBy(x: w, y: 0)
                canopy.scaleBy(x: -1, y: 1)
            }
            let trunk = Color(hex: 0x562339)
            for i in 0..<7 {
                let u = Double(i) / 7
                let a = CGPoint(x: span * u, y: h * (1 - u * 0.6))
                let b = CGPoint(x: span * (u + 0.15), y: h * (i % 2 == 0 ? 0.27 : 0.59))
                var branch = Path()
                branch.move(to: CGPoint(x: 0, y: h))
                branch.addQuadCurve(to: a, control: CGPoint(x: span * u * 0.7, y: h * 0.86))
                branch.addLine(to: b)
                canopy.stroke(
                    branch, with: .color(trunk), style: StrokeStyle(lineWidth: h * 0.056, lineCap: .round))
                for j in 0..<12 {
                    let id = i * 38 + j + (end ? 61 : 0)
                    let x = b.x + (noise(id) - 0.5) * h * 1.4
                    let y = b.y + (noise(id + 239) - 0.5) * h * 0.45
                    let r = h * (0.055 + noise(id + 37) * 0.083)
                    let petals: [Int] = [0xffc4d3, 0xff80ac, 0xffe5d9, 0xe7558a]
                    var flower = Path()
                    for k in 0..<5 {
                        let a = Double(k) * Double.pi * 0.4
                        flower.addEllipse(
                            in: CGRect(
                                x: x + r * (cos(a) * 0.66 - 0.55), y: y + r * (sin(a) * 0.66 - 0.55),
                                width: r * 1.1,
                                height: r * 1.1))
                    }
                    canopy.fill(flower, with: .color(Color(hex: petals[id % 4])))
                    canopy.fill(
                        Path(
                            ellipseIn: CGRect(
                                x: x - r * 0.26, y: y - r * 0.26, width: r * 0.52, height: r * 0.52)
                        ),
                        with: .color(Color(hex: 0xffdf88)))
                }
            }
        }
        for i in 0..<Int(w / 29) {
            let progress = (time * 0.22 + noise(i + 44)).truncatingRemainder(dividingBy: 1)
            var petal = c
            petal.translateBy(x: noise(i) * w + sin(time + Double(i)) * 13, y: progress * h)
            petal.rotate(by: .radians(Double(i) + time * 1.4))
            petal.fill(
                Path(ellipseIn: CGRect(x: -3, y: -1.5, width: 6, height: 3)),
                with: .color(Color(hex: 0xffbada).opacity(sin(progress * .pi))))
        }
    }

    func lanterns(_ c: inout GraphicsContext) {
        let h = height
        let count = max(1, Int(width / 120))
        let step = width / Double(count)
        for i in 0..<count {
            let x = Double(i) * step
            var line = Path()
            line.move(to: CGPoint(x: x, y: h * 0.18))
            line.addQuadCurve(
                to: CGPoint(x: x + step, y: h * 0.18), control: CGPoint(x: x + step / 2, y: h * 1.02))
            c.stroke(line, with: .color(Color(hex: 0x372328)), lineWidth: 1.4)
            for j in 0..<5 {
                let t = (Double(j) + 0.5) / 5
                let p = CGPoint(x: x + t * step, y: h * (0.18 + 1.68 * t * (1 - t)) + 4)
                let bulb = Color(hex: [0xffbe63, 0xf48283, 0x87f4e2, 0xffea97][(i * 5 + j) % 4])
                let power = 0.72 + 0.26 * sin(time * 2.2 + Double(i * 5 + j))
                glow(&c, p, 11, bulb.opacity(power))
                c.fill(Path(CGRect(x: p.x - 2, y: p.y - 5, width: 4, height: 4)), with: .color(.black))
                c.fill(
                    Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 2, width: 6, height: 8)), with: .color(bulb))
                c.fill(
                    Path(ellipseIn: CGRect(x: p.x - 1.5, y: p.y, width: 3, height: 4)),
                    with: .color(.white.opacity(power)))
            }
        }
    }
}

struct EdgeScene: View {
    let theme: Theme
    let edge: Edge
    let moving: Bool
    let pet: Companion
    let activity: PetActivity

    var body: some View {
        GeometryReader { proxy in
            let vertical = edge != .bottom
            ZStack(alignment: .bottom) {
                if theme.illustrated { Canopy(theme: theme, moving: moving) }
                if pet != .off { CompanionWalk(pet: pet, moving: moving, activity: activity) }
            }
            .frame(
                width: vertical ? proxy.size.height : proxy.size.width,
                height: vertical ? proxy.size.width : proxy.size.height
            )
            .rotationEffect(.degrees(edge == .left ? 90 : edge == .right ? -90 : 0))
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}

@MainActor final class Decoration {
    private var window: NSPanel?
    private var current: Theme?
    private var side: Edge?
    private var animated = true
    private var companion = Companion.off

    func suspend(parent: NSPanel) {
        guard let window else { return }
        parent.removeChildWindow(window)
        window.orderOut(nil)
        window.contentView = nil
        self.window = nil
    }

    func update(
        parent: NSPanel, theme: Theme, edge: Edge, moving: Bool, icon: CGFloat, pet: Companion,
        activity: PetActivity
    ) {
        guard parent.isVisible, theme.illustrated || pet != .off else {
            suspend(parent: parent)
            return
        }
        let panel =
            window
            ?? NSPanel(
                contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered,
                defer: false)
        if window == nil || current != theme || side != edge || animated != moving || companion != pet {
            companion = pet
            let host = NSHostingView(
                rootView: EdgeScene(theme: theme, edge: edge, moving: moving, pet: pet, activity: activity))
            host.sizingOptions = []
            panel.contentView = host
            current = theme
            side = edge
            animated = moving
        }
        if window == nil {
            window = panel
            panel.ignoresMouseEvents = true
            panel.level = parent.level
            panel.hidesOnDeactivate = false
            panel.hasShadow = false
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            parent.addChildWindow(panel, ordered: .below)
        }
        panel.collectionBehavior = parent.collectionBehavior
        let f = parent.frame
        let h = max(theme.height(icon: icon), pet == .off ? 0 : 50)
        let bounds: CGRect
        switch edge {
        case .bottom: bounds = CGRect(x: f.minX + 7, y: f.maxY - 2, width: f.width - 14, height: h)
        case .left: bounds = CGRect(x: f.maxX - 2, y: f.minY + 7, width: h, height: f.height - 14)
        case .right: bounds = CGRect(x: f.minX - h + 2, y: f.minY + 7, width: h, height: f.height - 14)
        }
        if panel.frame != bounds { panel.setFrame(bounds, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}

extension SceneDrawing {
    func landscape(_ theme: Theme, _ c: inout GraphicsContext) {
        let w = width
        let h = height
        let palette = theme.palette
        let base = palette[0]
        let light = palette[2]
        c.fill(
            Path(CGRect(x: 0, y: 0, width: w, height: h)),
            with: .linearGradient(
                Gradient(colors: [.clear, palette[1].opacity(0.42), base]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        if theme == .eclipse || theme == .alpine {
            let center = CGPoint(x: w * 0.70, y: h * 0.45)
            glow(&c, center, h * 0.65, light.opacity(0.85))
            let disc = CGRect(
                x: center.x - h * 0.24, y: center.y - h * 0.24, width: h * 0.48, height: h * 0.48)
            c.fill(Path(ellipseIn: disc), with: .color(light))
            if theme == .eclipse {
                c.fill(
                    Path(ellipseIn: disc.offsetBy(dx: h * (0.03 + sin(time * 0.21) * 0.06), dy: -h * 0.018)),
                    with: .color(base))
            }
        }
        if theme == .kelp {
            // Group similar blade heights so the number of gradient fills stays
            // constant as the Dock grows. Each tip still follows its own wave.
            let bands = 6
            var blades = Array(repeating: Path(), count: bands * 2)
            for i in 0..<Int(w / 7) {
                let x = w * noise(i + 90)
                let seed = noise(i + 13)
                let bucket = 2 * Int(seed * Double(bands)) + i % 2
                let length = h * (0.22 + seed * 0.66)
                let dx = length * 0.26 * sin(time * 0.88 + x * 0.04)
                let tip = CGPoint(x: x + dx, y: h - length)
                blades[bucket].move(to: CGPoint(x: x, y: h))
                blades[bucket].addQuadCurve(to: tip, control: CGPoint(x: x - 8, y: h - length * 0.55))
                blades[bucket].addQuadCurve(
                    to: CGPoint(x: x + 4, y: h), control: CGPoint(x: x + 4, y: h - length * 0.42))
                blades[bucket].closeSubpath()
            }
            for (i, path) in blades.enumerated().reversed() where !path.isEmpty {
                let seed = (Double(i / 2) + 0.5) / Double(bands)
                let tip = h * (0.78 - seed * 0.66)
                c.fill(
                    path,
                    with: .linearGradient(
                        Gradient(colors: [palette[i % 2 == 0 ? 6 : 1].opacity(0.83), base]),
                        startPoint: CGPoint(x: 0, y: tip), endPoint: CGPoint(x: 0, y: h)))
            }
        } else {
            for layer in 0...1 {
                var ridge = Path()
                ridge.move(to: CGPoint(x: 0, y: h))
                let step = max(14, h * 0.52)
                for i in 0...Int(w / step) + 1 {
                    let y = 0.9 - (noise(i + layer * 27) + 0.25) * (layer == 0 ? 0.46 : 0.21)
                    ridge.addLine(to: CGPoint(x: Double(i) * step, y: h * y))
                }
                ridge.addLine(to: CGPoint(x: w, y: h))
                ridge.closeSubpath()
                let crest = theme == .alpine && layer == 0 ? Color.white : palette[layer == 0 ? 3 : 0]
                c.fill(
                    ridge,
                    with: .linearGradient(
                        Gradient(colors: [crest, base]),
                        startPoint: CGPoint(x: 0, y: h * 0.42), endPoint: CGPoint(x: 0, y: h * 0.94)))
            }
        }
        var bubbles = Array(repeating: Path(), count: theme == .kelp ? 16 : 0)
        for i in 0..<max(5, Int(w / 13)) {
            let t = time * (0.11 + noise(i + 111) * 0.15)
            let progress =
                theme == .eclipse ? noise(i + 43) : (noise(i + 43) + t).truncatingRemainder(dividingBy: 1)
            let y = h * (theme == .alpine ? progress : 1 - progress)
            let x = w * noise(i + 91) + (theme == .eclipse ? 0 : sin(t * 5 + Double(i)) * 6)
            let r = noise(i + 29) * 1.2 + 0.45
            let color = theme == .cinder ? light : .white
            let alpha = 0.85 * sin(progress * Double.pi) * (0.75 + 0.25 * sin(t * 9))
            let dot = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            if theme == .cinder { glow(&c, CGPoint(x: x, y: y), r * 5, Color.orange.opacity(alpha)) }
            if theme == .kelp {
                let level = Int((alpha * 15).rounded())
                if level > 0 { bubbles[level].addPath(dot) }
            } else {
                c.fill(dot, with: .color(color.opacity(alpha)))
            }
        }
        for (level, path) in bubbles.enumerated() where !path.isEmpty {
            c.stroke(path, with: .color(.white.opacity(Double(level) / 15)), lineWidth: 0.7)
        }
    }
}
