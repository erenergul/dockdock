#if DEBUG
    import SwiftUI
    import ImageIO
    import UniformTypeIdentifiers

    enum PreviewFailure: Error { case windowBounds, decoration, hide, reveal, render }

    /// Render only DockDock's own sample views. No desktop capture permission is needed.
    @MainActor
    enum SceneSample {
        static func preview(
            settings: NSWindow, store: Store,
            save: @MainActor (NSWindow, String) async throws -> Void
        ) async throws {
            guard let editor = settings.contentView, let image = snapshot(editor) else {
                throw PreviewFailure.render
            }
            let card = WindowCard(
                id: 1, name: tr("Temalar", "Themes", "Temas"), frame: settings.frame, image: image)
            let sample = PeekCards(
                app: .current, cards: [card], theme: store.config.active.theme, columns: 1,
                close: {})
            guard let dock = store.panelFrame?(), let screen = settings.screen else {
                throw PreviewFailure.render
            }
            let tile = CGRect(x: dock.midX - 21, y: dock.midY - 21, width: 42, height: 42)
            store.peek.show(
                sample, tile: tile, dock: dock, screen: screen.visibleFrame, edge: store.config.edge,
                theme: store.config.active.theme, style: store.config.panelStyle ?? .joined,
                junction: store.cards.junction, interactive: true)
            defer { store.peek.close() }
            guard let window = store.peek.testPanel else { throw PreviewFailure.render }
            try await save(window, "peek")
        }

        // Exercise both presentation paths without recording another app or changing user settings.
        static func liquid(settings: NSWindow, panel: NSPanel, store: Store) async throws {
            store.config.panelStyle = .liquid
            store.config.active.widgets = [.date, .focus, .clock]
            store.config.active.theme = .lagoon
            store.config.active.size = 42
            store.page = 2
            try await Task.sleep(for: .milliseconds(350))
            guard let tile = store.cards.tile(.date, dock: panel.frame) else { throw PreviewFailure.render }
            store.toggleCard(.date)
            try await Task.sleep(for: .milliseconds(600))
            guard let popup = store.cards.window else { throw PreviewFailure.render }
            try await card(panel: panel, popup: popup, style: .liquid, tile: tile, controller: store.cards)
            store.popover = nil
            try await Task.sleep(for: .milliseconds(300))
            try await preview(settings: settings, store: store) { window, _ in
                try await Task.sleep(for: .milliseconds(610))
                guard window.frame.minY == panel.frame.maxY - 1,
                    store.cards.junction.state?.open == true, !window.hasShadow,
                    let dock = panel.contentView.flatMap(snapshot),
                    let peek = window.contentView.flatMap(snapshot)
                else { throw PreviewFailure.render }
                let sample = ZStack(alignment: .bottom) {
                    Image(decorative: dock, scale: 2).resizable()
                        .frame(width: panel.frame.width, height: panel.frame.height)
                    Image(decorative: peek, scale: 2).resizable()
                        .frame(width: window.frame.width, height: window.frame.height)
                        .offset(x: window.frame.midX - panel.frame.midX)
                        .padding(.bottom, panel.frame.height - 1)
                }.padding(16).background(Color(hex: 0x365570))
                let renderer = ImageRenderer(content: sample)
                renderer.scale = 2
                guard let frame = renderer.cgImage else { throw PreviewFailure.render }
                try NSBitmapImageRep(cgImage: frame).representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: ".local/peek-liquid.png"))
            }
            guard store.cards.junction.state == nil else { throw PreviewFailure.render }
            print("Liquid widget and window preview verified")
        }

        private static func snapshot(_ view: NSView) -> CGImage? {
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            return bitmap.cgImage
        }

        static func export(panel: NSPanel, store: Store) async throws {
            guard let view = panel.contentView, let base = snapshot(view) else {
                throw PreviewFailure.render
            }
            let width = view.bounds.width
            let height = view.bounds.height
            let sceneHeight = Theme.pixel.height(icon: height - 18)
            let w = width - 14
            let scale = min(1, 960 / width)
            let frames = 84
            let output = URL(fileURLWithPath: ".local/dockdock-pixel.gif")
            guard
                let target = CGImageDestinationCreateWithURL(
                    output as CFURL, UTType.gif.identifier as CFString, frames, nil)
            else {
                throw PreviewFailure.render
            }
            CGImageDestinationSetProperties(
                target,
                [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            let travel = (w + 100 * max(1, round(sceneHeight / 23))) / 48
            for index in 0..<frames {
                try autoreleasepool {
                    let elapsed = (0.28 + Double(index) / Double(frames)) * travel
                    let sample = VStack(spacing: -2) {
                        Canvas { ctx, size in
                            SceneDrawing(width: size.width, height: size.height, time: elapsed).skyline(
                                &ctx)
                        }.frame(width: w, height: sceneHeight)
                        Image(decorative: base, scale: 2).resizable().frame(width: width, height: height)
                    }.padding(.horizontal, 20).padding(.vertical, 16)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0x241937), Color(hex: 0x53326f)], startPoint: .top,
                                endPoint: .bottom))
                    let renderer = ImageRenderer(content: sample)
                    renderer.scale = scale
                    guard let frame = renderer.cgImage else { throw PreviewFailure.render }
                    let timing = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.08]]
                    CGImageDestinationAddImage(target, frame, timing as CFDictionary)
                }
                if index.isMultiple(of: 8) { await Task.yield() }
            }
            guard CGImageDestinationFinalize(target) else { throw PreviewFailure.render }
        }
    }
#endif

#if DEBUG
    extension SceneSample {
        // Slow-motion illustration, using the same renderer and geometry as live cards.
        static func card(
            panel: NSPanel, popup: NSPanel, style: PanelStyle, tile: CGRect, controller: WidgetPanel
        )
            async throws
        {
            guard let barView = panel.contentView, let base = snapshot(barView),
                let detail = popup.contentView, let card = snapshot(detail)
            else { throw PreviewFailure.render }
            let count = style == .liquid ? 45 : 25
            defer { controller.renderPhase(nil) }
            let file = URL(fileURLWithPath: ".local/open-" + style.rawValue + ".gif")
            guard
                let output = CGImageDestinationCreateWithURL(
                    file as CFURL, UTType.gif.identifier as CFString, count, nil)
            else { throw PreviewFailure.render }
            CGImageDestinationSetProperties(
                output,
                [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            let left = popup.frame.midX - panel.frame.midX
            let gap = popup.frame.minY - panel.frame.maxY
            let anchor = UnitPoint(x: (tile.midX - popup.frame.minX) / popup.frame.width, y: 1)
            for i in 0..<count {
                var image = card
                var dockImage = base
                if style == .liquid {
                    let t = max(0, Double(i - 31) / 13)
                    let closing = pow(1 - t, 3) + 3 * t * (1 - t) * (0.19 * (1 - t) + 0.16 * t)
                    controller.renderPhase(min(Double(i) / 30, closing))
                    try await Task.sleep(for: .milliseconds(30))
                    guard let frame = snapshot(detail) else { throw PreviewFailure.render }
                    image = frame
                    dockImage = snapshot(barView) ?? base
                }
                try autoreleasepool {
                    let phase = style == .liquid ? 1 : min(1, Double(i) / 15, Double(count - i - 1) / 8)
                    let sample = ZStack(alignment: .bottom) {
                        Image(decorative: dockImage, scale: 2).resizable()
                            .frame(width: panel.frame.width, height: panel.frame.height).offset(x: -left)
                        Image(decorative: image, scale: 2).resizable()
                            .frame(width: popup.frame.width, height: popup.frame.height)
                            .modifier(
                                ExpansionFrame(
                                    phase: phase, style: style, anchor: anchor, reduced: false)
                            )
                            .padding(.bottom, panel.frame.height + gap)
                    }.frame(width: 600, height: 464, alignment: .bottom).padding(.bottom, 16)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0x101e39), Color(hex: 0x536890)],
                                startPoint: .topLeading, endPoint: .bottomTrailing)
                        ).clipped()
                    let renderer = ImageRenderer(content: sample)
                    guard let image = renderer.cgImage else { throw PreviewFailure.render }
                    if style == .liquid && [4, 7, 10, 13, 18, 30].contains(i) {
                        let data = NSBitmapImageRep(cgImage: image).representation(
                            using: .png, properties: [:])
                        try data?.write(to: URL(fileURLWithPath: ".local/flow-\(i).png"))
                    }
                    let peak = style == .liquid ? 30 : 15
                    let duration =
                        i == peak ? 1.2 : i == 0 ? 0.34 : style == .liquid ? 0.055 : style.duration / 5
                    let timing = [
                        kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: duration]
                    ]
                    CGImageDestinationAddImage(output, image, timing as CFDictionary)
                }
            }
            guard CGImageDestinationFinalize(output) else { throw PreviewFailure.render }
        }
    }
#endif
