import XCTest
import SwiftUI

@testable import DockDock

final class ShelfAndFocusTests: XCTestCase {
    private var space: Space { Space(name: "A", symbol: "star", theme: .lagoon, widgets: [.shelf]) }
    private let a = URL(fileURLWithPath: "/tmp/DockDock-Example/rapor 1.pdf")
    private let b = URL(fileURLWithPath: "/tmp/DockDock-Example/özet.txt")
    private let time = Date(timeIntervalSince1970: 1_800_000_000)

    func testFileAndReorderDragsStayDistinct() async throws {
        func read(_ provider: NSItemProvider) async throws -> DockDrop {
            try await withCheckedThrowingContinuation { continuation in
                _ = provider.loadTransferable(type: DockDrop.self) { result in
                    continuation.resume(with: result)
                }
            }
        }
        let file = try await read(NSItemProvider(object: a as NSURL))
        guard case .item(let url) = file else { return XCTFail("Expected a file URL") }
        XCTAssertEqual(url, a)
        let key = "dockdock:" + space.id.uuidString + ":shelf"
        let drag = try await read(NSItemProvider(object: key as NSString))
        guard case .layout(let value) = drag else { return XCTFail("Expected a reorder payload") }
        XCTAssertEqual(value, key)
    }

    func testShelfRoutesDropSeparatelyFromDockPins() {
        var workspace = space
        let link = URL(string: "https://example.com")!
        XCTAssertTrue(workspace.acceptDrop([a, b, a], onShelf: true))
        XCTAssertFalse(workspace.acceptDrop([link], onShelf: true))
        XCTAssertEqual(workspace.shelf, [a, b])
        XCTAssertTrue(workspace.pins.isEmpty)
        XCTAssertTrue(workspace.acceptDrop([b, link], onShelf: false))
        XCTAssertEqual(workspace.pins.map(\.url), [b, link])
        workspace.addToShelf([b])
        XCTAssertEqual(workspace.shelf, [b, a])
        workspace.removeFromShelf(b)
        XCTAssertEqual(workspace.shelf, [a])
        XCTAssertEqual(workspace.pins.map(\.url), [b, link])
    }

    func testShelfVisibleOnlyInItsWorkspaceAndSurvivesBeingUnpinned() throws {
        var config = Configuration(first: space)
        config.spaces.append(Space(name: "B", symbol: "paperclip", theme: .black))
        config.active.addToShelf([a, b])
        config.active.toggle(.shelf)
        XCTAssertFalse(config.active.keys.contains("shelf"))
        config.next()
        XCTAssertNil(config.active.shelf)
        var loaded = try Configuration.load(JSONEncoder().encode(config))
        loaded.next()
        loaded.active.toggle(.shelf)
        XCTAssertEqual(loaded.active.shelf, [a, b])
        XCTAssertEqual(loaded.active.keys, ["shelf"])
    }

    func testLoadRejectsNonLocalShelfEntriesAndPreservesPins() throws {
        var config = Configuration(first: space)
        config.active.shelf = [
            a, URL(string: "file://remote/share/1")!, URL(string: "https://example.org")!, a,
        ]
        config.active.add(.file(b))
        let loaded = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertEqual(loaded.active.shelf, [a])
        XCTAssertEqual(loaded.active.pins.map(\.url), [b])
    }

    func testMovingFileKeepsOriginalReferenceAndRemovalLeavesContentIntact() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let moved = file.appendingPathExtension("moved")
        let data = Data("DockDock".utf8)
        try data.write(to: file)
        defer {
            try? FileManager.default.removeItem(at: file)
            try? FileManager.default.removeItem(at: moved)
        }
        var config = Configuration(first: space)
        config.active.addToShelf([file])
        try FileManager.default.moveItem(at: file, to: moved)
        config = try Configuration.load(JSONEncoder().encode(config))
        let original = try XCTUnwrap(config.active.shelf?.first)
        XCTAssertFalse(FileManager.default.fileExists(atPath: original.path))
        config.active.addToShelf([moved])
        config.active.removeFromShelf(original)
        config.active.removeFromShelf(moved.standardizedFileURL)
        XCTAssertNil(config.active.shelf)
        XCTAssertEqual(try Data(contentsOf: moved), data)
    }

    func testOldConfigLoadsWithoutAutoAddingShelf() throws {
        var config = Configuration(first: space)
        config.active.widgets = [.music, .focus, .clock]
        let data = try JSONEncoder().encode(config)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("shelf"))
        XCTAssertEqual(try Configuration.load(data), config)
    }

    func testRunningAndExpiredFocusAcrossLaunch() throws {
        var timer = FocusTimer(minutes: 5)
        timer.toggle(at: time)
        let data = try JSONEncoder().encode(timer)
        let later = time.addingTimeInterval(80)
        let active = FocusTimer.restore(data, at: later)
        XCTAssertEqual(active.remaining(at: later), 220)
        XCTAssertEqual(active.end, timer.end)
        var expired = FocusTimer.restore(data, at: time.addingTimeInterval(301))
        XCTAssertTrue(expired.finished)
        XCTAssertFalse(expired.finishIfDue(at: time.addingTimeInterval(302)))
        expired.toggle(at: time)
        XCTAssertEqual(expired.remaining(at: time), 300)
    }

    func testPausedFocusDoesNotCountOfflineTime() throws {
        var timer = FocusTimer(minutes: 15)
        timer.toggle(at: time)
        timer.toggle(at: time.addingTimeInterval(45.25))
        let later = time.addingTimeInterval(3600)
        var restored = FocusTimer.restore(try JSONEncoder().encode(timer), at: later)
        XCTAssertTrue(restored.inProgress)
        XCTAssertNil(restored.end)
        XCTAssertEqual(restored.remaining(at: later), 855)
        restored.toggle(at: later)
        XCTAssertEqual(restored.end, later.addingTimeInterval(854.75))
    }

    func testInvalidFocusStateFallsBackToDefault() {
        for invalid in ["{}", #"{"minutes":15,"paused":-1}"#, #"{"minutes":999,"paused":0}"#] {
            let timer = FocusTimer.restore(Data(invalid.utf8), at: time)
            XCTAssertEqual(timer.minutes, 25)
            XCTAssertFalse(timer.inProgress)
            XCTAssertFalse(timer.finished)
        }
    }
}
