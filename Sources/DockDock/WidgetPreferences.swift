import SwiftUI

enum RunningMark: String, Codable, CaseIterable {
    case theme, dot, line, twin, glow, hidden
    var label: String {
        switch self {
        case .theme: tr("Temaya göre", "Theme", "Tema")
        case .dot: tr("Nokta", "Dot", "Punto")
        case .twin: tr("Çift", "Twin", "Doble")
        case .line: tr("Çizgi", "Line", "Línea")
        case .glow: tr("Işık", "Glow", "Brillo")
        case .hidden: tr("Kapalı", "Off", "Desactivado")
        }
    }
}

struct RunningIndicator: View {
    let mark: RunningMark
    let theme: Theme
    let edge: Edge
    var rgb: Int?
    var body: some View {
        let value: RunningMark =
            mark == .theme ? (theme == .pixel || theme == .studio ? .line : .dot) : mark
        let length: CGFloat = value == .dot ? 4 : 13
        let tint = rgb.map { Color(hex: $0) } ?? (theme == .frost || value == .dot ? theme.ink : theme.tint)
        if value != .hidden {
            Group {
                if value == .twin {
                    HStack(spacing: 3) {
                        Circle().frame(width: 4, height: 4)
                        Circle().frame(width: 4, height: 4)
                    }.rotationEffect(.degrees(edge == .bottom ? 0 : 90))
                        .frame(width: edge == .bottom ? 11 : 4, height: edge == .bottom ? 4 : 11)
                } else {
                    Capsule().frame(
                        width: edge == .bottom ? length : 3.5, height: edge == .bottom ? 3.5 : length)
                }
            }.foregroundStyle(tint.opacity(0.92))
                .shadow(color: tint, radius: value == .glow ? 4 : 0)
                .frame(
                    maxWidth: .infinity, maxHeight: .infinity,
                    alignment: edge == .bottom ? .bottom : edge == .left ? .leading : .trailing
                )
                .offset(x: edge == .bottom ? 0 : edge == .left ? -4 : 4, y: edge == .bottom ? 4 : 0)
                .allowsHitTesting(false)
        }
    }
}

struct WidgetPreferences: View {
    @ObservedObject var store: Store
    var body: some View {
        IndicatorPicker(store: store)
        Toggle(
            tr("Saatte saniyeyi göster", "Show seconds on the clock", "Mostrar segundos en el reloj"),
            isOn: Binding(
                get: { store.config.clockSeconds == true }, set: { store.config.clockSeconds = $0 }))
        Picker(
            tr("Sistem verilerini yenile", "Refresh system data", "Actualizar datos del sistema"),
            selection:
                Binding(
                    get: { store.config.sampleSeconds ?? 2 }, set: { store.config.sampleSeconds = $0 })
        ) {
            ForEach([1, 2, 5, 10], id: \.self) { Text("\($0) " + tr("sn", "s", "s")).tag($0) }
        }.pickerStyle(.segmented)
    }
}

struct DockCapacity: View {
    @ObservedObject var store: Store
    var body: some View {
        let display =
            NSScreen.screens.first { $0.displayID == store.config.displayID } ?? NSScreen.screens.first
        let frame = display?.visibleFrame ?? .zero
        let limit = max(80, (store.config.edge == .bottom ? frame.width : frame.height) - 32)
        let layout = Metrics(store, limit: limit)
        let remaining = max(0, Int((limit - layout.total) / (layout.size + layout.gap)))
        let fill = min(1, layout.total / limit)
        HStack(spacing: 12) {
            Text(tr("Dock’ta yer", "Dock space", "Espacio del Dock")).fontWeight(.medium)
            ProgressView(value: fill).tint(fill > 0.95 ? .orange : Color.iris)
            Text(Double(fill).formatted(.percent.precision(.fractionLength(0)))).monospacedDigit()
            Text(
                layout.total > limit
                    ? tr("Kaydırma etkin", "Scrolling enabled", "Desplazamiento activo")
                    : tr(
                        "Yaklaşık \(remaining) simge daha sığar",
                        "Room for about \(remaining) more icons", "Caben unos \(remaining) iconos más")
            )
            .font(.callout).foregroundStyle(.secondary)
        }.padding(.horizontal, 14).frame(height: 41).background(
            Color.panel, in: RoundedRectangle(cornerRadius: 12))
    }
}

enum HoverDelay: String, Codable, CaseIterable {
    case fast, normal, deliberate
    var label: String {
        switch self {
        case .fast: tr("Hızlı", "Fast", "Rápida")
        case .normal: tr("Normal", "Normal", "Normal")
        case .deliberate: tr("Gecikmeli", "Delayed", "Con retraso")
        }
    }
    func timing(switching: Bool) -> (lookup: Int, reveal: Int) {
        switch self {
        case .fast: return switching ? (0, 18) : (12, 45)
        case .normal: return switching ? (15, 40) : (45, 95)
        case .deliberate: return (220, 340)
        }
    }
}

struct IndicatorPicker: View {
    @ObservedObject var store: Store
    private var selected: RunningMark { store.config.indicator ?? .theme }
    private var theme: Theme { store.config.active.theme }
    private var tint: Binding<Color> {
        Binding(
            get: { store.config.indicatorRGB.map { Color(hex: $0) } ?? theme.tint },
            set: { color in
                guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
                store.config.indicatorRGB = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
                    .reduce(0) { ($0 << 8) | Int((max(0, min(1, $1)) * 255).rounded()) }
            })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Çalışan uygulama işareti", "Running indicator", "Indicador de actividad")).font(
                .headline)
            HStack(spacing: 6) {
                ForEach(RunningMark.allCases, id: \.self) { mark in
                    Button {
                        store.config.indicator = mark
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: "app.fill").font(.system(size: 23))
                                .foregroundStyle(.secondary)
                                .overlay {
                                    RunningIndicator(
                                        mark: mark, theme: theme, edge: .bottom,
                                        rgb: store.config.indicatorRGB)
                                }
                            Text(mark.label).font(.caption).lineLimit(1).minimumScaleFactor(0.76)
                        }
                        .padding(.vertical, 10).frame(maxWidth: .infinity)
                        .background(
                            Color.primary.opacity(selected == mark ? 0.12 : 0.04),
                            in: RoundedRectangle(cornerRadius: 10)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10).stroke(
                                Color.iris, lineWidth: selected == mark ? 1.5 : 0)
                        )
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(selected == mark ? .isSelected : [])
                }
            }
            if selected != .hidden {
                HStack(spacing: 11) {
                    Button(tr("Tema rengi", "Theme color", "Color del tema")) {
                        store.config.indicatorRGB = nil
                    }.disabled(store.config.indicatorRGB == nil)
                    ForEach(
                        [0xffffff, 0xff7377, 0xffbe54, 0x6de9b3, 0x60caff, 0xbe95ff, 0xff92cd], id: \.self
                    ) { rgb in
                        Button {
                            store.config.indicatorRGB = rgb
                        } label: {
                            Circle().fill(Color(hex: rgb)).frame(width: 18, height: 18)
                                .overlay {
                                    if store.config.indicatorRGB == rgb {
                                        Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(
                                            .black)
                                    }
                                }
                        }.buttonStyle(.plain).accessibilityLabel(String(format: "#%06X", rgb))
                    }
                    Spacer()
                    ColorPicker(
                        tr("Özel renk", "Custom color", "Color personalizado"), selection: tint,
                        supportsOpacity: false
                    )
                    .fixedSize()
                }
            }
        }.padding(14).background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }
}
