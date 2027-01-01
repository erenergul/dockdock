import CoreImage
import ScreenCaptureKit
import SwiftUI

enum PreviewMode: String, CaseIterable {
    case off, still, live

    var label: String {
        switch self {
        case .off: tr("Kapalı", "Off", "Desactivado")
        case .still: tr("Sabit", "Still", "Fija")
        case .live: tr("Canlı", "Live", "En directo")
        }
    }
}

extension Configuration {
    // Old opt-ins remain still images until the user explicitly chooses live video.
    var hoverMode: PreviewMode {
        get { windowPreviews == true ? (liveHover == true ? .live : .still) : .off }
        set {
            windowPreviews = newValue != .off
            liveHover = newValue == .live
        }
    }

    var switcherMode: PreviewMode {
        get { switcherImages == true ? (liveSwitcher == true ? .live : .still) : .off }
        set {
            switcherImages = newValue != .off
            liveSwitcher = newValue == .live
        }
    }
}

struct VisibleWindows: PreferenceKey {
    static let defaultValue: [CGWindowID] = []
    static func reduce(value: inout [CGWindowID], nextValue: () -> [CGWindowID]) {
        value += nextValue()
    }

    static func mode(
        for id: CGWindowID, visible: [CGWindowID], preferred: CGWindowID?,
        setting: PreviewMode
    ) -> PreviewMode {
        guard visible.contains(id) else { return .off }
        guard setting == .live else { return setting }
        if id == preferred { return .live }
        let slots = preferred.map(visible.contains) == true ? 3 : 4
        return visible.lazy.filter { $0 != preferred }.prefix(slots).contains(id) ? .live : .still
    }
}

extension View {
    func reportVisibleWindow(_ id: CGWindowID) -> some View {
        background {
            GeometryReader { proxy in
                let viewport = proxy.bounds(of: .named("previewViewport")) ?? .zero
                let visible = viewport.intersects(CGRect(origin: .zero, size: proxy.size))
                Color.clear.preference(key: VisibleWindows.self, value: visible ? [id] : [])
            }
        }
    }
}

enum PreviewCapture {
    static func settings(for frame: CGRect, live: Bool) -> SCStreamConfiguration {
        let options = SCStreamConfiguration()
        let scale = min(
            (live ? 480 : 360) / max(1, frame.width), (live ? 300 : 220) / max(1, frame.height))
        options.width = max(2, Int(frame.width * scale / 2) * 2)
        options.height = max(2, Int(frame.height * scale / 2) * 2)
        options.showsCursor = false
        options.ignoreShadowsSingleWindow = true
        options.capturesAudio = false
        if live {
            options.pixelFormat = kCVPixelFormatType_32BGRA
            options.queueDepth = 3
            options.minimumFrameInterval = CMTime(value: 1, timescale: 15)
        }
        return options
    }
}

final class PreviewFrames: NSObject, SCStreamOutput, SCStreamDelegate {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    private let pipe = AsyncStream<CGImage?>.makeStream(bufferingPolicy: .bufferingNewest(1))
    var frames: AsyncStream<CGImage?> { pipe.stream }

    func stream(_ stream: SCStream, didStopWithError error: Error) { finish() }

    func finish() { pipe.continuation.finish() }

    func stream(
        _ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType
    ) {
        guard type == .screen, sample.isValid,
            let info = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
            let raw = info.first?[.status] as? Int, let status = SCFrameStatus(rawValue: raw)
        else { return }
        receive(status, buffer: sample.imageBuffer)
    }

    func receive(_ status: SCFrameStatus, buffer: CVPixelBuffer?) {
        switch status {
        case .complete:
            guard let buffer else { return }
            // Render on the capture queue so the UI never holds a ScreenCaptureKit surface.
            let image = CIImage(cvPixelBuffer: buffer)
            if let rendered = Self.context.createCGImage(
                image, from: image.extent, format: .BGRA8,
                colorSpace: CGColorSpaceCreateDeviceRGB(), deferred: false)
            {
                pipe.continuation.yield(rendered)
            }
        case .idle, .started: break
        case .stopped: finish()
        default: pipe.continuation.yield(nil)
        }
    }

    @MainActor
    func play(_ filter: SCContentFilter, frame: CGRect, update: @escaping (CGImage?) -> Void) async throws {
        let stream = SCStream(
            filter: filter, configuration: PreviewCapture.settings(for: frame, live: true),
            delegate: self)
        let queue = DispatchQueue(
            label: "org.dockdock.preview", qos: .userInitiated, autoreleaseFrequency: .workItem)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        defer {
            finish()
            try? stream.removeStreamOutput(self, type: .screen)
            stream.stopCapture(completionHandler: nil)
        }
        try await stream.startCapture()
        try Task.checkCancellation()
        // A stream can start successfully but deliver no frames when several
        // windows open together. Sample the same window until its stream responds.
        let startup = Task { @MainActor in
            try await Task.sleep(for: .milliseconds(120))
            let settings = PreviewCapture.settings(for: frame, live: false)
            while !Task.isCancelled, CGPreflightScreenCaptureAccess() {
                let still = try? await SCScreenshotManager.captureImage(
                    contentFilter: filter, configuration: settings)
                try Task.checkCancellation()
                update(still)
                try await Task.sleep(for: .milliseconds(still == nil ? 750 : 250))
            }
        }
        defer { startup.cancel() }
        for await image in frames {
            startup.cancel()
            try Task.checkCancellation()
            update(image)
        }
        try Task.checkCancellation()
        update(nil)
    }
}

/// The same feed supplies both the first frame and subsequent updates.
/// Owning the task here lets a hover begin while the app name is still visible.
@MainActor
final class WindowFeed: ObservableObject {
    let source: SCWindow?
    let sample: CGImage?
    @Published private(set) var image: CGImage?
    @Published private(set) var playing = false
    private var mode: PreviewMode = .off
    private var viewer: UUID?
    private var task: Task<Void, Never>?

    init(source: SCWindow?, sample: CGImage?) {
        self.source = source
        self.sample = sample
    }

    deinit { task?.cancel() }

    // SwiftUI can attach the replacement tile before removing its predecessor.
    // Only the current tile may stop this window's stream.
    func attach(_ id: UUID, mode: PreviewMode) {
        viewer = id
        setMode(mode)
    }

    func detach(_ id: UUID) {
        guard viewer == id else { return }
        viewer = nil
        setMode(.off)
    }

    func setMode(_ requested: PreviewMode) {
        setMode(requested, access: CGPreflightScreenCaptureAccess())
    }

    private func setMode(_ requested: PreviewMode, access: @autoclosure () -> Bool) {
        guard requested != mode else { return }
        task?.cancel()
        task = nil
        mode = requested
        playing = false
        guard requested != .off, let source, access() else {
            image = nil
            return
        }
        if requested == .still && image != nil { return }
        task = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let filter = SCContentFilter(desktopIndependentWindow: source)
            if requested == .live {
                do {
                    try await PreviewFrames().play(filter, frame: source.frame) { [weak self] frame in
                        guard !Task.isCancelled, let self, self.mode == requested else { return }
                        self.image = frame
                        if self.playing != (frame != nil) { self.playing = frame != nil }
                    }
                    return
                } catch {
                    guard !Task.isCancelled, CGPreflightScreenCaptureAccess() else { return }
                }
            }
            guard !Task.isCancelled, self?.image == nil else { return }
            let still = try? await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: PreviewCapture.settings(for: source.frame, live: false))
            guard !Task.isCancelled else { return }
            self?.image = still
        }
    }

    static func prepare(
        _ cards: [WindowCard], columns: Int, mode: PreviewMode = .live,
        reveal: ContinuousClock.Instant = .now
    ) async throws {
        try Task.checkCancellation()
        let feeds = cards.prefix(min(columns, 4)).map(\.feed)
        // Preflight once per batch, never cache permission between hovers.
        let allowed = mode != .off && feeds.contains { $0.source != nil } && CGPreflightScreenCaptureAccess()
        for feed in feeds { feed.setMode(mode, access: allowed) }
        do {
            // The entrance animation can run while the first frame arrives.
            if ContinuousClock.now < reveal {
                try await Task.sleep(until: reveal, clock: .continuous)
            }
            try Task.checkCancellation()
        } catch {
            for feed in feeds { feed.setMode(.off) }
            throw error
        }
    }
}

struct WindowThumbnail<Placeholder: View>: View {
    @ObservedObject var feed: WindowFeed
    @State private var viewer = UUID()
    let mode: PreviewMode
    @ViewBuilder let placeholder: () -> Placeholder

    var body: some View {
        ZStack {
            if let frame = (mode == .off ? nil : feed.image) ?? feed.sample {
                Image(decorative: frame, scale: 2).resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .transition(.opacity)
            } else {
                placeholder()
            }
        }
        .animation(.easeOut(duration: 0.09), value: feed.image != nil)
        .overlay(alignment: .topTrailing) {
            if feed.playing && mode == .live {
                Circle().fill(.mint).frame(width: 7, height: 7)
                    .padding(2).background(.black.opacity(0.7), in: Circle()).padding(3)
                    .help(tr("Canlı önizleme", "Live preview", "Vista en directo"))
                    .accessibilityLabel(tr("Canlı önizleme", "Live preview", "Vista en directo"))
            }
        }
        .onAppear { feed.attach(viewer, mode: mode) }
        .onChange(of: mode) { feed.attach(viewer, mode: mode) }
        .onDisappear { feed.detach(viewer) }
    }
}
