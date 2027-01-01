import Darwin
import SwiftUI

struct SystemSample {
    struct Traffic {
        var received: UInt64 = 0
        var sent: UInt64 = 0
    }
    let time: TimeInterval
    let busy: UInt64
    let idle: UInt64
    let adapters: [String: Traffic]

    func changes(since old: SystemSample) -> (cpu: Double, down: Double, up: Double)? {
        let seconds = time - old.time
        guard seconds > 0, busy >= old.busy, idle >= old.idle else { return nil }
        let active = Double(busy - old.busy)
        let total = active + Double(idle - old.idle)
        var down = 0.0
        var up = 0.0
        for (name, value) in adapters {
            guard let previous = old.adapters[name] else { continue }
            if value.received >= previous.received { down += Double(value.received - previous.received) }
            if value.sent >= previous.sent { up += Double(value.sent - previous.sent) }
        }
        return (total > 0 ? active / total : 0, down / seconds, up / seconds)
    }

    static func read(includeNetwork: Bool = true) -> SystemSample? {
        var cpu = host_cpu_load_info()
        var count = mach_msg_type_number_t(
            MemoryLayout.size(ofValue: cpu) / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &cpu) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let (user, system, idle, nice) = cpu.cpu_ticks
        return Self(
            time: ProcessInfo.processInfo.systemUptime,
            busy: UInt64(user) + UInt64(system) + UInt64(nice), idle: UInt64(idle),
            adapters: includeNetwork ? networkCounters() : [:])
    }

    private static func networkCounters() -> [String: Traffic] {
        // The kernel's 64-bit link counters avoid wrapping on fast connections.
        var adapters: [String: Traffic] = [:]
        var mib = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var size = 0
        if sysctl(&mib, 6, nil, &size, nil, 0) == 0, size > 0 {
            let buffer = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 8)
            defer { buffer.deallocate() }
            if sysctl(&mib, 6, buffer, &size, nil, 0) == 0 {
                var offset = 0
                while offset + 4 <= size {
                    let message = buffer.advanced(by: offset)
                    let length = Int(message.loadUnaligned(as: UInt16.self))
                    guard length >= 4, offset + length <= size else { break }
                    defer { offset += length }
                    guard message.load(fromByteOffset: 3, as: UInt8.self) == RTM_IFINFO2,
                        length >= MemoryLayout<if_msghdr2>.size
                    else { continue }
                    let info = message.loadUnaligned(as: if_msghdr2.self)
                    var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                    guard if_indextoname(UInt32(info.ifm_index), &name) != nil else { continue }
                    let id = String(cString: name)
                    guard id.hasPrefix("en") else { continue }
                    adapters[id] = Traffic(
                        received: info.ifm_data.ifi_ibytes, sent: info.ifm_data.ifi_obytes)
                }
            }
        }
        return adapters
    }
}

@MainActor
final class SystemMetrics: ObservableObject {
    @Published private(set) var history: [Double] = []
    private var previous: SystemSample?
    private(set) var down = "—"
    private(set) var up = "—"
    private(set) var ram = 0.0
    var cpu: Double { history.last ?? 0 }
    var label: String { history.isEmpty ? "—" : "\(Int((cpu * 100).rounded()))%" }
    func sample(includeNetwork: Bool = true) {
        guard let reading = SystemSample.read(includeNetwork: includeNetwork) else { return }
        defer { previous = reading }
        ram = (Double(Status.memory().dropLast()) ?? 0) / 100
        guard let previous, reading.time - previous.time < 22,
            let delta = reading.changes(since: previous)
        else {
            down = "—"
            up = "—"
            history = []
            return
        }
        let hasBaseline = reading.adapters.keys.contains { previous.adapters[$0] != nil }
        down = hasBaseline ? Self.rate(delta.down) : "—"
        up = hasBaseline ? Self.rate(delta.up) : "—"
        history = Array(history.suffix(29)) + [delta.cpu]
    }

    static func rate(_ value: Double) -> String {
        if value < 1000 { return "\(Int(value)) B/s" }
        let scale = value >= 1_000_000 ? 1_000_000.0 : 1000.0
        return String(format: "%.1f", value / scale) + (scale == 1000 ? " KB/s" : " MB/s")
    }
}

struct LoadGraph: View {
    let values: [Double]
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for index in 0..<30 {
                let x = size.width * CGFloat(index) / 29
                let i = values.count - 30 + index
                let value = i < 0 ? 0 : values[i]
                let point = CGPoint(x: x, y: (size.height - 2) * (1 - value) + 1)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            context.stroke(path, with: .color(.mint), lineWidth: 1.7)
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            context.fill(
                path,
                with: .linearGradient(
                    Gradient(colors: [.mint.opacity(0.55), .mint.opacity(0.06)]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        }
    }
}

struct MeterTile: View {
    let kind: Widget
    @ObservedObject var metrics: SystemMetrics
    let vertical: Bool
    var body: some View {
        switch kind {
        case .rings:
            ZStack {
                ForEach(0..<2, id: \.self) { i in
                    ZStack {
                        Circle().stroke(.primary.opacity(0.15), lineWidth: 3)
                        Circle().trim(from: 0, to: i == 0 ? metrics.cpu : metrics.ram)
                            .stroke(
                                i == 0 ? Color.mint : .orange,
                                style: StrokeStyle(lineWidth: 3, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                    }.padding(i == 0 ? 2 : 7)
                }
            }.aspectRatio(1, contentMode: .fit).padding(.vertical, 4)
        case .cpu:
            VStack(spacing: 1) {
                HStack {
                    if !vertical {
                        Text("CPU")
                        Spacer()
                    }
                    Text(metrics.label).monospacedDigit()
                }
                LoadGraph(values: metrics.history)
            }.padding(.vertical, 4)
        default:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 2) {
                    Image(systemName: "arrow.down").foregroundStyle(.cyan)
                    Text(metrics.down)
                }
                HStack(spacing: 2) {
                    Image(systemName: "arrow.up").foregroundStyle(.pink)
                    Text(metrics.up)
                }
            }.monospacedDigit().minimumScaleFactor(0.5)
        }
    }
}

struct LiveStats: View {
    @ObservedObject var metrics: SystemMetrics
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                MeterTile(kind: .rings, metrics: metrics, vertical: false).frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("CPU")
                        Spacer()
                        Text(metrics.label)
                    }.foregroundStyle(.mint)
                    HStack {
                        Text(tr("Bellek", "Memory", "Memoria"))
                        Spacer()
                        Text("\(Int((metrics.ram*100).rounded()))%")
                    }.foregroundStyle(.orange)
                }.font(.headline).monospacedDigit()
            }
            LoadGraph(values: metrics.history).frame(height: 50)
            HStack {
                Label(metrics.down, systemImage: "arrow.down.circle.fill")
                Spacer()
                Label(metrics.up, systemImage: "arrow.up.circle.fill")
            }.monospacedDigit()
        }.padding(12).background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct MetricDetail: View {
    let widget: Widget
    @ObservedObject var metrics: SystemMetrics
    let interval: Int

    var body: some View {
        TimelineView(.periodic(from: .now, by: Double(interval))) { _ in
            VStack(alignment: .leading, spacing: 12) {
                switch widget {
                case .rings:
                    LiveStats(metrics: metrics)
                case .network:
                    HStack(spacing: 9) {
                        metric(
                            "arrow.down.circle.fill", tr("İndirme", "Download", "Descarga"), metrics.down,
                            .cyan)
                        metric("arrow.up.circle.fill", tr("Yükleme", "Upload", "Subida"), metrics.up, .orange)
                    }
                case .cpu:
                    metric("cpu", tr("İşlemci kullanımı", "CPU usage", "Uso de CPU"), metrics.label, .mint)
                    LoadGraph(values: metrics.history).frame(height: 66)
                    HStack {
                        Text(tr("İşlemci çekirdeği", "Processor cores", "Núcleos"))
                        Spacer()
                        Text("\(ProcessInfo.processInfo.processorCount)")
                    }
                case .memory:
                    metric(
                        "memorychip", tr("Kullanılan bellek", "Memory used", "Memoria usada"),
                        Status.memory(), .mint)
                    ProgressView(value: metrics.ram).tint(.mint)
                    LabeledContent(
                        tr("Fiziksel bellek", "Physical memory", "Memoria física"),
                        value:
                            ByteCountFormatter.string(
                                fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory),
                                countStyle: .memory))
                case .battery:
                    let value = Status.battery()
                    let power = Double(value.dropLast()).map { $0 / 100 }
                    metric(
                        power == nil ? "powerplug" : "battery.75percent",
                        tr("Pil düzeyi", "Battery level", "Nivel de batería"),
                        value, (power ?? 1) < 0.2 ? .orange : .mint)
                    if let power { ProgressView(value: power).tint(power < 0.2 ? .orange : .mint) }
                    LabeledContent(
                        tr("Düşük Güç Modu", "Low Power Mode", "Modo de bajo consumo"),
                        value:
                            ProcessInfo.processInfo.isLowPowerModeEnabled
                            ? tr("Açık", "On", "Activado") : tr("Kapalı", "Off", "Desactivado")
                    )
                case .disk:
                    metric(
                        "internaldrive", tr("Kullanılabilir alan", "Available space", "Espacio disponible"),
                        Status.disk(),
                        .cyan)
                    if let drive = try? URL.homeDirectory.resourceValues(forKeys: [
                        .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
                    ]),
                        let total = drive.volumeTotalCapacity, total > 0,
                        let free = drive.volumeAvailableCapacityForImportantUsage
                    {
                        ProgressView(value: min(1, max(0, Double(free) / Double(total)))).tint(.cyan)
                        LabeledContent(
                            tr("Toplam kapasite", "Total capacity", "Capacidad total"),
                            value: ByteCountFormatter.string(
                                fromByteCount: Int64(total), countStyle: .file))
                    }
                default: EmptyView()
                }
            }
        }
    }

    private func metric(_ symbol: String, _ label: String, _ value: String, _ color: Color)
        -> some View
    {
        VStack(alignment: .leading, spacing: 7) {
            Label(label, systemImage: symbol).font(.callout).foregroundStyle(color)
            Text(value).font(.system(size: 26, weight: .semibold, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.62)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
    }
}
