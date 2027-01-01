import SwiftUI

enum RunningMark: String, Codable, CaseIterable {
    case theme, dot, line, glow, hidden
    var label: String {
        switch self {
        case .theme: tr("Temaya göre", "Theme", "Tema")
        case .dot: tr("Nokta", "Dot", "Punto")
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
    var body: some View {
        let value: RunningMark =
            mark == .theme ? (theme == .pixel || theme == .studio ? .line : .dot) : mark
        let length: CGFloat = value == .dot ? 4 : 13
        let tint = theme == .frost || value == .dot ? theme.ink : theme.tint
        if value != .hidden {
            Capsule().fill(tint.opacity(0.92))
                .frame(width: edge == .bottom ? length : 3.5, height: edge == .bottom ? 3.5 : length)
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
        Picker(
            tr("Çalışan uygulama işareti", "Running indicator", "Indicador de actividad"),
            selection:
                Binding(get: { store.config.indicator ?? .theme }, set: { store.config.indicator = $0 })
        ) {
            ForEach(RunningMark.allCases, id: \.self) { Text($0.label).tag($0) }
        }.pickerStyle(.segmented)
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
