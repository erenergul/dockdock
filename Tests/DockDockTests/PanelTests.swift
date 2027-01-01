import AppKit
import XCTest

@testable import DockDock

final class PanelTests: XCTestCase {
    func testAttachedEdgesStayConnectedOnSecondDisplay() {
        let screen = CGRect(x: -1440, y: 35, width: 1440, height: 900)
        let size = CGSize(width: 364, height: 284)
        for style in PanelStyle.allCases {
            for edge in Edge.allCases {
                let dock =
                    edge == .bottom
                    ? CGRect(x: -1380, y: 45, width: 1250, height: 64)
                    : CGRect(x: edge == .left ? -1420 : -84, y: 48, width: 64, height: 830)
                let tile = CGRect(x: dock.maxX - 55, y: dock.minY + 7, width: 48, height: 48)
                let card = PanelPlacement(
                    tile: tile, dock: dock, screen: screen, size: size, edge: edge, style: style)
                XCTAssertTrue(screen.contains(card.frame))
                let delta: CGFloat = style == .floating ? 8 : -1
                switch edge {
                case .bottom: XCTAssertEqual(card.frame.minY - dock.maxY, delta)
                case .left: XCTAssertEqual(card.frame.minX - dock.maxX, delta)
                case .right: XCTAssertEqual(dock.minX - card.frame.maxX, delta)
                }
            }
        }
    }

    func testCardFollowsTileAndClampsAtEdges() {
        let screen = CGRect(x: 0, y: 0, width: 1300, height: 750)
        let dock = CGRect(x: 10, y: 10, width: 1280, height: 60)
        for x in [40, 411, 830, 1260] {
            let tile = CGRect(x: x - 24, y: 16, width: 48, height: 48)
            let place = PanelPlacement(
                tile: tile, dock: dock, screen: screen,
                size: CGSize(width: 340, height: 260), edge: .bottom, style: .joined)
            XCTAssertTrue(screen.contains(place.frame))
            XCTAssertEqual(place.frame.minX + place.frame.width * place.anchor.x, tile.midX, accuracy: 2)
        }
    }

    func testNewSettingsAndWidgetsRoundTrip() throws {
        var config = Configuration(first: Space(name: "A", symbol: "star", theme: .black))
        let legacy = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertNil(legacy.panelStyle)
        XCTAssertNotEqual(legacy.historyEnabled, true)
        XCTAssertNotEqual(legacy.switcherImages, true)
        config.panelStyle = .liquid
        config.active.widgets = Widget.allCases
        config.indicator = .glow
        config.sampleSeconds = 5
        config.clockSeconds = true
        XCTAssertEqual(try Configuration.load(JSONEncoder().encode(config)), config)
        config.sampleSeconds = 0
        XCTAssertEqual(try Configuration.load(JSONEncoder().encode(config)).sampleSeconds, 2)
    }

    func testDeltasIgnoreNewAndResetAdapters() throws {
        let a = SystemSample(
            time: 10, busy: 90, idle: 0, adapters: ["en0": .init(received: 50, sent: 2)])
        let b = SystemSample(
            time: 12, busy: 95, idle: 15,
            adapters: ["en0": .init(received: 2050, sent: 1), "en1": .init(received: 1000, sent: 100)])
        let change = try XCTUnwrap(b.changes(since: a))
        XCTAssertEqual(change.cpu, 0.25)
        XCTAssertEqual(change.down, 1000)
        XCTAssertEqual(change.up, 0)
        XCTAssertNil(a.changes(since: b))
        XCTAssertNil(a.changes(since: a))
    }

    @MainActor func testPrivatePasteboardOnly() {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let history = ClipHistory()
        board.setString("skip", forType: .string)
        board.setString("1", forType: .init("org.nspasteboard.ConcealedType"))
        history.check(board)
        XCTAssertTrue(history.items.isEmpty)
        for i in 0..<23 {
            board.clearContents()
            board.setString("https://example.org/\(i)", forType: .string)
            history.check(board)
        }
        XCTAssertEqual(history.items.count, 20)
        XCTAssertEqual(history.items.first?.type, .web)
        XCTAssertEqual(history.items.last?.text, "https://example.org/3")
        history.enable(false)
        XCTAssertTrue(history.items.isEmpty)
    }
}

final class TileCoordinatesTests: XCTestCase {
    func testScrolledTileIsClippedBeforeConvertingToScreenSpace() throws {
        let dock = CGRect(x: -1300, y: 80, width: 72, height: 640)
        let tile = try XCTUnwrap(
            TileBounds.screenRect(CGRect(x: 8, y: -10, width: 56, height: 56), dock: dock))
        XCTAssertEqual(tile, CGRect(x: -1292, y: 674, width: 56, height: 46))
        XCTAssertNil(TileBounds.screenRect(CGRect(x: 8, y: 660, width: 56, height: 56), dock: dock))
    }
}

final class MotionTests: XCTestCase {
    func testAnimationsFitPanelAndSettleAtFullSize() {
        for style in PanelStyle.allCases {
            for tick in 0...100 {
                let sample = style.dimensions(at: Double(tick) / 100)
                XCTAssertTrue((0...1).contains(sample.width))
                XCTAssertTrue((0...1).contains(sample.height))
            }
            XCTAssertEqual(style.dimensions(at: 1).width, 1, accuracy: 0.0001)
            XCTAssertEqual(style.dimensions(at: 1).height, 1, accuracy: 0.0001)
        }
    }
}

final class LiquidTests: XCTestCase {
    func testCrestReboundsThenSettles() {
        let depth = 300.0
        let rise = (0...100).map { LiquidContour.travel(Double($0) / 100, depth: depth, clearance: 16) }
        XCTAssertEqual(rise[0], 0, accuracy: 0.001)
        XCTAssertTrue(rise[10] > 0 && rise[10] < 100)
        XCTAssertGreaterThan(rise[42], depth * 0.75)
        XCTAssertLessThan(rise[42], depth)
        XCTAssertGreaterThan(rise[68], depth + 8)
        XCTAssertLessThan(rise[86], rise[68])
        XCTAssertLessThan(rise.max()!, depth + 16)
        XCTAssertEqual(rise.last!, depth, accuracy: 0.001)
    }

    func testSourceAndOuterBoundsOnAllEdges() {
        for edge in Edge.allCases {
            let horizontal = edge == .bottom
            let rect = CGRect(x: 0, y: 0, width: horizontal ? 360 : 326, height: horizontal ? 326 : 360)
            for pivot in [0.04, 0.5, 0.96] {
                for i in 1...100 {
                    let outline = LiquidContour(
                        phase: Double(i) / 100, edge: edge, pivot: pivot,
                        sourceSpan: 96, miniature: false
                    ).path(in: rect)
                    let box = outline.boundingRect
                    XCTAssertTrue(rect.insetBy(dx: -0.01, dy: -0.01).contains(box))
                    switch edge {
                    case .bottom: XCTAssertEqual(box.maxY, rect.maxY, accuracy: 0.001)
                    case .left: XCTAssertEqual(box.minX, rect.minX, accuracy: 0.001)
                    case .right: XCTAssertEqual(box.maxX, rect.maxX, accuracy: 0.001)
                    }
                }
            }
        }
    }

    func testNoUndercutAcrossOpenPanel() {
        for edge in Edge.allCases {
            let rect = CGRect(x: 0, y: 0, width: 360, height: 360)
            let path = LiquidContour(
                phase: 1, edge: edge, pivot: 0.15, sourceSpan: 42,
                miniature: false
            ).path(in: rect)
            for along in stride(from: 13, through: 347, by: 3) {
                for depth in 1...20 {
                    let point: CGPoint
                    switch edge {
                    case .bottom: point = CGPoint(x: along, y: 360 - depth)
                    case .left: point = CGPoint(x: depth, y: along)
                    case .right: point = CGPoint(x: 360 - depth, y: along)
                    }
                    XCTAssertTrue(path.contains(point))
                }
            }
        }
    }

    func testWidePreviewJoinsOnlyTheFlatPartOfShortDock() {
        let dock = CGRect(x: 100, y: 10, width: 200, height: 68)
        let frame = CGRect(x: 20, y: 77, width: 400, height: 210)
        let join = PanelJoin(frame: frame, dock: dock, edge: .bottom)
        let contour = LiquidContour(
            phase: 1, edge: .bottom, pivot: 0.6, sourceSpan: 50,
            miniature: false, join: join)
        XCTAssertEqual(contour.footprint(length: 400), 100...260)
        let path = contour.path(in: CGRect(origin: .zero, size: frame.size))
        XCTAssertFalse(path.contains(CGPoint(x: 50, y: 209)))
        XCTAssertTrue(path.contains(CGPoint(x: 50, y: 100)))
        XCTAssertTrue(path.contains(CGPoint(x: 180, y: 209)))
    }

    func testLiquidDoesNotDistortText() {
        for i in 0...100 {
            let scale = PanelStyle.liquid.dimensions(at: Double(i) / 100)
            XCTAssertEqual(scale.width, 1)
            XCTAssertEqual(scale.height, 1)
        }
    }
}
