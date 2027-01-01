import SwiftUI
import XCTest

@testable import DockDock

final class Island96Tests: XCTestCase {
    private let layout = IslandGeometry(
        screen: CGRect(x: -1800, y: 110, width: 1800, height: 1169),
        visible: CGRect(x: -1800, y: 110, width: 1800, height: 1131), inset: 38,
        left: CGRect(x: -1800, y: 1241, width: 790, height: 38),
        right: CGRect(x: -790, y: 1241, width: 790, height: 38), button: nil)

    func testHoverAcceptsWingsAndCentreButNotNeighbouringMenu() {
        let frame = layout.frame(.compact)
        for x in [frame.minX + 30, frame.midX, frame.maxX - 30] {
            XCTAssertTrue(layout.compactHit(CGPoint(x: x, y: frame.midY)))
        }
        XCTAssertFalse(layout.compactHit(CGPoint(x: frame.minX - 1, y: frame.midY)))
        XCTAssertFalse(layout.compactHit(CGPoint(x: frame.maxX + 1, y: frame.midY)))
        XCTAssertFalse(layout.compactHit(CGPoint(x: frame.midX, y: frame.minY - 1)))
    }

    func testAnimatedMaskKeepsCameraCoveredWithoutMovingTopEdge() {
        let bounds = CGRect(origin: .zero, size: layout.frame(.open).size)
        var mask = IslandContour(camera: true, size: layout.frame(.compact).size)
        let small = mask.size
        for i in 0...20 {
            let t = CGFloat(i) / 20
            mask.animatableData = .init(
                small.width + (bounds.width - small.width) * t,
                small.height + (bounds.height - small.height) * t)
            let path = mask.path(in: bounds)
            XCTAssertEqual(path.boundingRect.midX, bounds.midX, accuracy: 0.01)
            XCTAssertEqual(path.boundingRect.minY, bounds.minY, accuracy: 0.01)
            XCTAssertEqual(path.boundingRect.height, mask.size.height, accuracy: 0.01)
            for x in [bounds.midX - layout.cutout / 2, bounds.midX + layout.cutout / 2] {
                XCTAssertTrue(path.contains(CGPoint(x: x, y: layout.band - 1)))
            }
        }
    }

    func testMenuOnlyModeHasRoundedCornersAndNoLip() {
        let rect = CGRect(x: 0, y: 0, width: 654, height: 370)
        let path = IslandContour(camera: false, size: rect.size).path(in: rect)
        XCTAssertFalse(path.contains(CGPoint(x: 1, y: 1)))
        XCTAssertTrue(path.contains(CGPoint(x: rect.midX, y: 1)))
    }
}
