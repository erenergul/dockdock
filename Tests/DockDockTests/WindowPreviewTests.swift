import ScreenCaptureKit
import SwiftUI
import XCTest

@testable import DockDock

final class WindowPreviewTests: XCTestCase {
    @MainActor
    func testWindowLabelsIdentifyDocumentsEvenInIconOnlyLayouts() {
        func label(_ app: String, _ title: String) -> String {
            WindowCard(id: 1, name: title, frame: .zero, image: nil).label(for: app)
        }
        XCTAssertEqual(label("Editor", " Plan.swift\n"), "Editor · Plan.swift")
        XCTAssertNotEqual(label("Editor", "Plan.swift"), label("Editor", "Draft.swift"))
        XCTAssertEqual(label("Editor", " Editor "), "Editor")
        XCTAssertEqual(label("Editor", "  "), "Editor")
        XCTAssertEqual(label("", "Document"), "Document")
        XCTAssertFalse(label("", "").isEmpty)
    }

    func testIndependentModesAndMigration() throws {
        var config = Configuration(first: Space(name: "A", symbol: "star", theme: .black))
        XCTAssertEqual(config.hoverMode, .off)
        XCTAssertEqual(config.switcherMode, .off)
        config.windowPreviews = true
        config.switcherImages = true
        let old = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertEqual(old.hoverMode, .still)
        XCTAssertEqual(old.switcherMode, .still)
        for hover in PreviewMode.allCases {
            for switcher in PreviewMode.allCases {
                config.hoverMode = hover
                config.switcherMode = switcher
                let saved = try Configuration.load(JSONEncoder().encode(config))
                XCTAssertEqual(saved.hoverMode, hover)
                XCTAssertEqual(saved.switcherMode, switcher)
            }
        }
    }

    func testPriorityAndVisibleBudget() {
        let ids: [CGWindowID] = [1, 2, 3, 4, 5, 6, 7]
        func modes(_ preferred: CGWindowID?, _ mode: PreviewMode = .live) -> [PreviewMode] {
            ids.map {
                VisibleWindows.mode(
                    for: $0, visible: Array(ids.dropFirst()),
                    preferred: preferred, setting: mode)
            }
        }
        XCTAssertEqual(modes(7), [.off, .live, .live, .live, .still, .still, .live])
        XCTAssertEqual(modes(1), [.off, .live, .live, .live, .live, .still, .still])
        XCTAssertEqual(modes(nil), modes(3))
        XCTAssertEqual(modes(5, .still), [.off] + Array(repeating: .still, count: 6))
        XCTAssertEqual(modes(nil, .off), Array(repeating: .off, count: 7))
    }

    func testDenseLayoutsFollowTheSelectedWindowWhenPreviewsAreEnabled() {
        for layout in [SwitcherLayout.compact, .icons] {
            XCTAssertNil(layout.selectedPreviewHeight(.off))
            XCTAssertEqual(layout.selectedPreviewHeight(.still), 112)
            XCTAssertEqual(layout.selectedPreviewHeight(.live), 112)
        }
        for layout in [SwitcherLayout.list, .cards, .grid] {
            XCTAssertNil(layout.selectedPreviewHeight(.live))
        }
        XCTAssertEqual(SwitcherLayout.stage.selectedPreviewHeight(.live), 150)
    }

    func testCaptureBoundsAndAudio() {
        for size in [CGSize(width: 2560, height: 1440), CGSize(width: 600, height: 1200), .zero] {
            let config = PreviewCapture.settings(for: CGRect(origin: .zero, size: size), live: true)
            XCTAssertTrue((2...480).contains(config.width))
            XCTAssertTrue((2...300).contains(config.height))
            XCTAssertTrue(config.width.isMultiple(of: 2) && config.height.isMultiple(of: 2))
            XCTAssertEqual(config.queueDepth, 3)
            XCTAssertFalse(config.capturesAudio)
            XCTAssertFalse(config.showsCursor)
            XCTAssertEqual(config.minimumFrameInterval, CMTime(value: 1, timescale: 15))
        }
    }

    func testFrameCopyPreservesColorStrideAndLifetime() async throws {
        var pixelBuffer: CVPixelBuffer?
        let properties = [kCVPixelBufferBytesPerRowAlignmentKey: 64] as CFDictionary
        XCTAssertEqual(
            CVPixelBufferCreate(nil, 7, 3, kCVPixelFormatType_32BGRA, properties, &pixelBuffer),
            kCVReturnSuccess)
        let buffer = try XCTUnwrap(pixelBuffer)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        XCTAssertGreaterThan(stride, 7 * 4)
        func fill(_ color: UInt32) throws {
            XCTAssertEqual(CVPixelBufferLockBaseAddress(buffer, []), kCVReturnSuccess)
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            let address = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer))
            memset(address, 0, stride * 3)
            address.storeBytes(of: color, toByteOffset: stride * 2 + 6 * 4, as: UInt32.self)
        }
        try fill(0x8040_2010)
        let output = PreviewFrames()
        output.receive(.complete, buffer: buffer)
        // ScreenCaptureKit can reuse the buffer before the thumbnail reads it.
        try fill(0xFF00_0000)
        output.finish()
        var frames = output.frames.makeAsyncIterator()
        guard let next = await frames.next(), let image = next else {
            return XCTFail("Missing BGRA frame")
        }
        XCTAssertEqual(image.width, 7)
        XCTAssertEqual(image.height, 3)
        XCTAssertEqual(image.bytesPerRow, stride)
        XCTAssertEqual(image.alphaInfo, .premultipliedFirst)
        XCTAssertTrue(image.bitmapInfo.contains(.byteOrder32Little))
        let data = try XCTUnwrap(image.dataProvider?.data)
        let bytes = try XCTUnwrap(CFDataGetBytePtr(data))
        let offset = stride * 2 + 6 * 4
        XCTAssertGreaterThanOrEqual(CFDataGetLength(data), offset + 4)
        XCTAssertEqual((0..<4).map { bytes[offset + $0] }, [0x10, 0x20, 0x40, 0x80])
    }

    func testLatestFrameWinsAndBlankClears() async throws {
        let output = PreviewFrames()
        for width in [80, 112] {
            var buffer: CVPixelBuffer?
            XCTAssertEqual(
                CVPixelBufferCreate(nil, width, 64, kCVPixelFormatType_32BGRA, nil, &buffer),
                kCVReturnSuccess)
            output.receive(.complete, buffer: try XCTUnwrap(buffer))
        }
        output.receive(.idle, buffer: nil)
        output.finish()
        var iterator = output.frames.makeAsyncIterator()
        let next = await iterator.next()
        XCTAssertEqual(next??.width, 112)
        let paused = PreviewFrames()
        paused.receive(.blank, buffer: nil)
        paused.receive(.stopped, buffer: nil)
        iterator = paused.frames.makeAsyncIterator()
        guard case .some(.none) = await iterator.next() else {
            return XCTFail("Expected a cleared frame")
        }
        guard case .none = await iterator.next() else { return XCTFail("Stream must finish") }
    }

    @MainActor
    func testCancelledHoverDoesNotStartPreparing() async throws {
        let card = WindowCard(id: 1, name: "Demo", frame: .zero, image: nil)
        let prepare = Task { @MainActor in try await WindowFeed.prepare([card], columns: 1) }
        prepare.cancel()
        do {
            try await prepare.value
            XCTFail("An abandoned hover must stop")
        } catch is CancellationError {}
        XCTAssertFalse(card.feed.playing)
        XCTAssertNil(card.feed.image)
    }

    @MainActor
    func testInterruptedPreviewsDismissImmediatelyAndLeaveOtherCardsOpen() throws {
        guard ProcessInfo.processInfo.environment["DOCKDOCK_TEST_PANELS"] == "1" else {
            throw XCTSkip("Optional test presents local sample panels")
        }
        _ = NSApplication.shared
        let screen = try XCTUnwrap(NSScreen.main).visibleFrame
        let dock = CGRect(x: screen.midX - 150, y: screen.minY + 8, width: 300, height: 64)
        let tile = CGRect(x: dock.midX - 28, y: dock.minY, width: 56, height: 56)
        var config = Configuration(first: Space(name: "Test", symbol: "star", theme: .glass))
        config.switcherMode = .off
        let store = Store(testConfiguration: config)
        store.panelFrame = { dock }
        defer {
            store.peek.close()
            store.cards.dismiss(immediately: true)
            store.popover = nil
        }
        store.peek.show(
            Text("Demo"), tile: tile, dock: dock, screen: screen, edge: .bottom, theme: .glass,
            style: .liquid, junction: store.cards.junction, interactive: true)
        XCTAssertTrue(store.peek.isOpen)
        store.endWindowPreviews()
        XCTAssertFalse(store.peek.isOpen)
        XCTAssertNil(store.cards.junction.state)

        store.toggleCard(.windows)
        let switcher = try XCTUnwrap(store.cards.window)
        store.endWindowPreviews()
        store.endWindowPreviews()
        XCTAssertNil(store.popover)
        XCTAssertNil(store.cards.window)
        XCTAssertNil(switcher.contentView)
        store.toggleCard(.clock)
        let clock = try XCTUnwrap(store.cards.window)
        store.endWindowPreviews()
        XCTAssertTrue(store.cards.window === clock)
        XCTAssertNotNil(clock.contentView)
    }

    @MainActor
    func testLiveFeedHandoffAndDismissal() async throws {
        guard #available(macOS 14.4, *),
            ProcessInfo.processInfo.environment["DOCKDOCK_TEST_CAPTURE"] == "1",
            CGPreflightScreenCaptureAccess()
        else { throw XCTSkip("Optional preview test needs existing capture permission") }
        _ = NSApplication.shared
        let panel = NSPanel(
            contentRect: CGRect(x: 50, y: 50, width: 240, height: 150),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = true
        panel.level = .floating
        panel.backgroundColor = .blue
        panel.orderFrontRegardless()
        defer { panel.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(180))
        let content = try await SCShareableContent.currentProcess
        let source = try XCTUnwrap(
            content.windows.first { $0.windowID == CGWindowID(panel.windowNumber) })
        let cards = (0..<2).map { index in
            WindowCard(
                id: CGWindowID(index), name: "Demo", frame: source.frame, image: nil, source: source)
        }
        try await WindowFeed.prepare(cards, columns: 1)
        let feed = cards[0].feed
        defer { feed.setMode(.off) }
        for _ in 0..<40 where !feed.playing { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(feed.playing)
        XCTAssertNil(cards[1].feed.image)
        let frame = try XCTUnwrap(feed.image)
        // A layout transition may show the new tile before hiding the old tile.
        let old = UUID()
        let replacement = UUID()
        feed.attach(old, mode: .live)
        feed.attach(replacement, mode: .live)
        feed.detach(old)
        XCTAssertTrue(feed.playing)
        XCTAssertTrue(feed.image === frame)
        let preview = NSPanel(
            contentRect: CGRect(x: 50, y: 210, width: 160, height: 100),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        preview.contentView = NSHostingView(
            rootView: WindowThumbnail(feed: feed, mode: .live) { Color.gray })
        preview.orderFrontRegardless()
        // Require a fresh frame after the handoff, independent of compositor timing.
        panel.backgroundColor = .red
        panel.display()
        for _ in 0..<40 {
            try await Task.sleep(for: .milliseconds(50))
            if feed.playing, let image = feed.image, image !== frame { break }
        }
        XCTAssertTrue(feed.playing)
        XCTAssertNotNil(feed.image)
        XCTAssertFalse(feed.image === frame)
        preview.orderOut(nil)
        preview.contentView = nil
        for _ in 0..<20 where feed.playing { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertFalse(feed.playing)
        XCTAssertNil(feed.image)
    }

    @MainActor
    func testStillCaptureAfterScrollingBeyondFirstTwelveEntries() async throws {
        guard #available(macOS 14.4, *),
            ProcessInfo.processInfo.environment["DOCKDOCK_TEST_CAPTURE"] == "1",
            CGPreflightScreenCaptureAccess()
        else { throw XCTSkip("Optional preview test needs existing capture permission") }
        _ = NSApplication.shared
        let panel = NSPanel(
            contentRect: CGRect(x: 50, y: 50, width: 240, height: 150),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .blue
        panel.level = .normal
        panel.orderFrontRegardless()
        defer { panel.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(180))
        let content = try await SCShareableContent.currentProcess
        let id = CGWindowID(panel.windowNumber)
        let source = try XCTUnwrap(content.windows.first { $0.windowID == id })
        let entries = (0...12).map { index in
            WindowList.Entry(
                app: .current,
                card: WindowCard(
                    id: id + CGWindowID(12 - index), name: "Demo", frame: source.frame, image: nil))
        }
        let matched = WindowList.matchSources(entries, windows: [source])
        XCTAssertTrue(matched.prefix(12).allSatisfy { $0.card.feed.source == nil })
        let feed = try XCTUnwrap(matched.last?.card.feed)
        XCTAssertEqual(feed.source?.windowID, id)
        XCTAssertNil(feed.image)
        let viewer = UUID()
        feed.attach(viewer, mode: .still)
        for _ in 0..<40 where feed.image == nil { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertNotNil(feed.image)
        XCTAssertFalse(feed.playing)
        feed.detach(viewer)
        XCTAssertNil(feed.image)
    }

    // Only the test process's own sample panel is eligible. Never ask for desktop access.
    @MainActor
    func testOwnWindowStream() async throws {
        guard #available(macOS 14.4, *),
            ProcessInfo.processInfo.environment["DOCKDOCK_TEST_CAPTURE"] == "1"
        else { throw XCTSkip("Optional test requires an interactive desktop and macOS 14.4+") }
        _ = NSApplication.shared
        let panel = NSPanel(
            contentRect: CGRect(x: 50, y: 50, width: 240, height: 150),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = true
        panel.backgroundColor = .red
        panel.orderFrontRegardless()
        defer { panel.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(200))
        let content = try await SCShareableContent.currentProcess
        let source = try XCTUnwrap(
            content.windows.first { $0.windowID == CGWindowID(panel.windowNumber) })
        let filter = SCContentFilter(desktopIndependentWindow: source)
        var colors = Set<Int>()
        var visible = [CGWindowID]()
        var stopped = false
        let preview = NSPanel(
            contentRect: CGRect(x: 50, y: 210, width: 160, height: 100),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let view = ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(1..<4) { index in
                    Color.gray.frame(width: 160, height: 100).reportVisibleWindow(CGWindowID(index))
                }
            }
        }.frame(width: 160, height: 100)
            .coordinateSpace(name: "previewViewport")
            .onPreferenceChange(VisibleWindows.self) { visible = $0 }
            .task { @MainActor in
                defer { stopped = true }
                do {
                    try await PreviewFrames().play(filter, frame: source.frame) { image in
                        guard let image, let bytes = image.dataProvider?.data,
                            let pixels = CFDataGetBytePtr(bytes)
                        else { return }
                        let center = image.bytesPerRow * (image.height / 2) + image.width / 2 * 4
                        colors.insert(Int(pixels[center]) - Int(pixels[center + 2]))
                    }
                } catch is CancellationError {
                } catch { XCTFail("Test capture failed: \(error)") }
            }
        preview.contentView = NSHostingView(rootView: view)
        preview.orderFrontRegardless()
        defer { preview.orderOut(nil) }
        for i in 0..<25 {
            try await Task.sleep(for: .milliseconds(120))
            if colors.count >= 2 || stopped { break }
            panel.backgroundColor = i.isMultiple(of: 2) ? .blue : .red
            panel.display()
        }
        XCTAssertEqual(visible, [1])
        XCTAssertGreaterThanOrEqual(colors.count, 2)
        XCTAssertFalse(stopped)
        preview.orderOut(nil)
        preview.contentView = nil
        for _ in 0..<20 {
            if stopped { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(stopped, "Detaching the preview must stop the stream")
    }
}
