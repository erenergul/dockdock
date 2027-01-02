import SwiftUI

extension Color {
    init(hex: Int) {
        self.init(
            red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
            blue: Double(hex & 255) / 255)
    }
    static let iris = Color(hex: 0xb1a2ff)
    static let panel = Color(hex: 0x212127)
}

extension Theme {
    var palette: [Color] {
        let values: [Int]
        switch self {
        case .neonRain: values = [0x130d28, 0x38234d, 0xcf6cee, 0x5f286e, 0x271337, 0x100b23, 0x44e5ff]
        case .lofiRoom: values = [0x27192f, 0x94566c, 0xf7ae69, 0x9d526c, 0x493047, 0x22172c, 0xffd18a]
        case .deepSpace: values = [0x040722, 0x28234d, 0x927aff, 0x413384, 0x161736, 0x070924, 0x89caff]
        case .ocean: values = [0x0a2f4c, 0x06a9c8, 0xb9fff4, 0x097da3, 0x06506a, 0x062839, 0x77ffe8]
        case .mono: values = [0x181818, 0x828282, 0xdddddd, 0x515151, 0x2d2d2d, 0x090909, 0xffffff]
        case .holo: values = [0x243653, 0xb33299, 0xe6abfb, 0x6949aa, 0x2e2d60, 0x153f59, 0x86f7f0]
        case .forest: values = [0x061d24, 0x19685e, 0xf9db7f, 0x37624a, 0x194037, 0x0b2426, 0xd7fc8e]
        case .pure: values = [0x376589, 0x9fbdcb, 0xffd4ae, 0x335b89, 0x263e51, 0x122736, 0xa3f7ff]
        case .classic: values = [0x352d46, 0x9f86a0, 0xf9f7dc, 0x5b5872, 0x42404c, 0x24222b, 0xfdfacd]
        case .dynamic: values = [0x1d2a45, 0x4383b3, 0xffaf76, 0x285285, 0x233761, 0x121b31, 0x88d4ff]
        case .kelp: values = [0x0d332b, 0x297d62, 0xf5d685, 0x569e72, 0x1a5943, 0x092d28, 0xb5f590]
        case .cinder: values = [0x461b12, 0xd75929, 0xffde91, 0xb14924, 0x753526, 0x2d1512, 0xffba73]
        case .eclipse: values = [0x0b092a, 0x6345b7, 0xffad74, 0x39245a, 0x282152, 0x100e23, 0xd3afff]
        case .alpine: values = [0x14263e, 0x54888e, 0xffeec1, 0x366374, 0x244956, 0x132237, 0x9ee7ef]
        case .liquidGlass: values = [0x132438, 0x438bad, 0xffbd92, 0x60699a, 0x355170, 0x101c33, 0x94eaff]
        case .glass: values = [0x183655, 0x5c9bbd, 0xffc78a, 0x558aa8, 0x2a5573, 0x142639, 0x95dcff]
        case .black: values = [0x111023, 0x535875, 0xffaf83, 0x555773, 0x242536, 0x060609, 0xa6c9ff]
        case .aurora: values = [0x030c20, 0x153762, 0x47e6cf, 0x245868, 0x153249, 0x0c2033, 0x66f6ca]
        case .blossom: values = [0x542445, 0xd76695, 0xffd6ac, 0xb5577c, 0x76335b, 0x3c173b, 0xffb4c9]
        case .pixel: values = [0x100b33, 0x6336a5, 0xff6885, 0x502292, 0x2d175c, 0x151132, 0x67f6e0]
        case .studio: values = [0x4d2825, 0xc98043, 0xffe396, 0xb36c40, 0x72412f, 0x3b2723, 0xffce82]
        case .dusk: values = [0x312762, 0x9269d4, 0xffb493, 0x8155ad, 0x4a377e, 0x241b4b, 0xc0a9ff]
        case .lagoon: values = [0x04354b, 0x189b9a, 0xffdfa0, 0x298e8d, 0x126168, 0x07313a, 0x62f0d3]
        case .coral: values = [0x652c5c, 0xe26771, 0xffd397, 0xc85160, 0x862e4f, 0x411d37, 0xff9c93]
        case .frost: values = [0x3765aa, 0x85caff, 0xfff3dc, 0x77abdb, 0x3d72aa, 0x1a335e, 0x8cd2ff]
        }
        return values.map(Color.init(hex:))
    }
    var tint: Color { palette[6] }
    var cardInk: Color { self == .studio ? palette[5] : ink }
    var card: Color {
        switch self {
        case .liquidGlass: Color.black.opacity(0.28)
        case .studio: Color(hex: 0xffe8bd)
        case .aurora: Color(hex: 0x225060).opacity(0.8)
        case .blossom: Color(hex: 0xffc3dc).opacity(0.17)
        case .pixel: Color(hex: 0x100c27)
        case .black: Color(hex: 0x242428)
        case .frost: Color.white.opacity(0.65)
        default: Color.white.opacity(0.13)
        }
    }
    var design: Font.Design {
        self == .pixel || self == .classic ? .monospaced : self == .studio ? .serif : .rounded
    }
    var ink: Color { self == .frost ? palette[5] : .white }
}

struct Landscape: View {
    let theme: Theme
    var body: some View {
        let colors = theme.palette
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let rect = CGRect(origin: .zero, size: size)
            context.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: Array(colors.prefix(3))),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.76)))
            let sun = CGPoint(x: w * 0.76, y: h * 0.30)
            context.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xffda93).opacity(0.53), .clear]),
                    center: sun, startRadius: 0, endRadius: h * 0.82))
            for i in 1...51 {
                let d: CGFloat = i % 5 == 0 ? 1.8 : 0.9
                let dot = CGRect(
                    x: w * CGFloat((137 * i) % 101) / 101,
                    y: h * CGFloat((47 * i) % 79) / 185, width: d, height: d)
                context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.62)))
            }
            context.fill(
                Path(
                    ellipseIn: CGRect(
                        x: sun.x - h * 0.122, y: sun.y - h * 0.122, width: h * 0.244, height: h * 0.244)),
                with: .color(Color(hex: 0xfff1cf)))
            let ridges: [[CGFloat]] = [
                [
                    0.45, 0.35, 0.48, 0.32, 0.54, 0.49, 0.57, 0.39, 0.53, 0.43, 0.28, 0.41, 0.48, 0.56, 0.42,
                    0.46, 0.36,
                ],
                [
                    0.33, 0.45, 0.59, 0.51, 0.62, 0.53, 0.64, 0.7, 0.62, 0.66, 0.57, 0.61, 0.51, 0.54, 0.47,
                    0.38, 0.33,
                ],
                [
                    0.54, 0.63, 0.65, 0.74, 0.77, 0.69, 0.74, 0.79, 0.83, 0.81, 0.75, 0.69, 0.71, 0.59, 0.56,
                    0.48, 0.46,
                ],
            ]
            for (i, line) in ridges.enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for (j, y) in line.enumerated() {
                    let x = w * CGFloat(j) / CGFloat(line.count - 1)
                    if j > 0 {
                        let prev = line[j - 1]
                        for k in 1...8 {
                            let t = CGFloat(k) / 9
                            let noise =
                                0.011 * sin(CGFloat(123 * j + k * 31 + i * 9)) + 0.008
                                * cos(CGFloat(79 * k + j))
                            path.addLine(
                                to: CGPoint(x: x - w / 16 * (1 - t), y: (prev * (1 - t) + y * t + noise) * h))
                        }
                    }
                    path.addLine(to: CGPoint(x: x, y: y * h))
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                context.fill(
                    path,
                    with: .linearGradient(
                        Gradient(colors: [colors[i + 3], colors[i + 3].opacity(0.65)]),
                        startPoint: CGPoint(x: 0, y: h * 0.45), endPoint: CGPoint(x: 0, y: h)))
            }
        }
    }
}

private struct TransparencyKey: EnvironmentKey {
    static let defaultValue = 0.68
}

extension EnvironmentValues {
    var dockTransparency: Double {
        get { self[TransparencyKey.self] }
        set { self[TransparencyKey.self] = newValue }
    }
}

// Adjust the material only. The foreground, hit targets and running indicators stay opaque.
struct GlassPane<S: Shape>: View {
    let shape: S
    var panel = false
    @Environment(\.dockTransparency) private var transparency
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        let level = solid ? 0 : transparency * (panel ? 0.72 : 1)
        ZStack {
            if level > 0 {
                #if compiler(>=6.2)
                    if #available(macOS 26.0, *) {
                        Color.clear.glassEffect(.clear, in: shape).opacity(1 - 0.54 * level)
                    } else {
                        Backdrop().clipShape(shape).opacity(1 - 0.68 * level)
                    }
                #else
                    Backdrop().clipShape(shape).opacity(1 - 0.68 * level)
                #endif
            }
            shape.fill(Color(hex: 0x101827).opacity(1 - level))
            shape.fill(
                LinearGradient(
                    colors: [.white.opacity(0.19), .cyan.opacity(0.03), .clear, .white.opacity(0.08)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .allowsHitTesting(false)
    }
}

struct Surface: View {
    let theme: Theme
    let radius: Double
    var junction: LiquidJunction? = nil
    var finish: ThemeFinish? = nil
    var hoverPoint: UnitPoint = .center
    @Environment(\.accessibilityReduceTransparency) private var solid
    var body: some View {
        let shape = RoundedRectangle(
            cornerRadius: finish?.radius ?? (theme == .pixel ? 8 : radius), style: .continuous)
        ZStack {
            switch theme {
            case .pure:
                Backdrop().clipShape(shape).opacity(solid ? 0 : 0.35)
                shape.fill(Color.black.opacity(solid ? 1 : 0.22))
            case .holo:
                shape.fill(Color(hex: 0x15142c))
                shape.fill(
                    RadialGradient(
                        colors: [.mint.opacity(0.55), .purple.opacity(0.48), .pink.opacity(0.2), .clear],
                        center: hoverPoint, startRadius: 0, endRadius: 200))
            case .dynamic: DynamicSurface().clipShape(shape)
            case .classic:
                shape.fill(Color(hex: 0x34343d))
                shape.strokeBorder(.black, lineWidth: 4)
                shape.inset(by: 3).strokeBorder(.white.opacity(0.82), lineWidth: 2)
            case .liquidGlass:
                GlassPane(shape: shape)
                if !solid {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.51), .cyan.opacity(0.1), .clear, .white.opacity(0.26)],
                            startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    shape.fill(
                        RadialGradient(
                            colors: [.white.opacity(0.11), .cyan.opacity(0.035), .clear], center: hoverPoint,
                            startRadius: 1, endRadius: 127))
                    shape.inset(by: 1.2).strokeBorder(
                        RadialGradient(
                            colors: [.white.opacity(0.47), .clear], center: hoverPoint, startRadius: 5,
                            endRadius: 101), lineWidth: 1.5)
                }
            case .glass, .frost:
                Backdrop().clipShape(shape)
                shape.fill(theme == .glass ? .black.opacity(0.34) : .white.opacity(0.76))
                shape.fill(
                    LinearGradient(
                        colors: [.white.opacity(0.13), .clear, .white.opacity(0.06)], startPoint: .top,
                        endPoint: .bottom))
            case .black: shape.fill(Color(hex: 0x060608))
            case .studio:
                shape.fill(
                    LinearGradient(
                        colors: [Color(hex: 0x5a3b2e), Color(hex: 0x2b1b19)], startPoint: .top,
                        endPoint: .bottom))

            case .pixel:
                shape.fill(Color(hex: 0x241948))
                Canvas { context, size in
                    for i in 0..<Int(size.width / 3) {
                        let x = CGFloat((i * 137) % max(1, Int(size.width)))
                        let y = CGFloat((i * 47) % max(1, Int(size.height)))
                        context.fill(
                            Path(CGRect(x: x, y: y, width: 2, height: 2)),
                            with: .color(i % 2 == 0 ? .cyan.opacity(0.42) : .pink.opacity(0.5)))
                    }
                }.clipShape(shape)

            default:
                shape.fill(
                    LinearGradient(
                        colors: [theme.palette[4], theme.palette[5]], startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            }
            if let finish {
                shape.fill(
                    LinearGradient(
                        colors: [Color(hex: finish.start), Color(hex: finish.end)], startPoint: .topLeading,
                        endPoint: .bottomTrailing))
            }
            ZStack {
                if theme == .pixel { shape.strokeBorder(Color(hex: 0x9071ea), lineWidth: 2) }
                if theme == .studio { shape.strokeBorder(theme.tint.opacity(0.52), lineWidth: 2) }
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.47), .white.opacity(0.09), .white.opacity(0.22)],
                        startPoint: .top, endPoint: .bottom), lineWidth: 1)
            }.mask {
                if let junction { LiquidRimMask(junction: junction) } else { Color.white }
            }
        }.opacity(solid ? 1 : 1 - (finish?.transparency ?? 0))
            .shadow(
                color: .black.opacity((finish?.shadow ?? 0) > 0 ? 0.48 : 0), radius: finish?.shadow ?? 0, y: 2
            )
            .allowsHitTesting(false)
    }
}

struct Backdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .hudWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
