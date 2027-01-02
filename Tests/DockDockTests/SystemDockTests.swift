import XCTest

@testable import DockDock

final class SystemDockTests: XCTestCase {
    private func check(_ block: (DockOverride, () -> Int) throws -> Void) throws {
        let domain = "org.dockdock.tests." + UUID().uuidString
        let directory = FileManager.default.temporaryDirectory.appending(path: domain)
        var restarts = 0
        let control = DockOverride(domain: domain, directory: directory) { restarts += 1 }
        defer {
            UserDefaults.standard.removePersistentDomain(forName: domain)
            try? FileManager.default.removeItem(at: directory)
        }
        let lock = try control.acquire()
        defer { try? lock.close() }
        try block(control, { restarts })
    }

    func testAbsentValuesAreRemovedAndRestartsOnlyOccurOnChanges() throws {
        try check { control, restarts in
            XCTAssertEqual(try control.read(), DockPreferences())
            let id = UUID()
            try control.hide(id: id)
            XCTAssertEqual(try control.read(), DockPreferences(autoHide: true, delay: 3600))
            try control.hide(id: id)
            XCTAssertEqual(restarts(), 1)
            try control.restore(id: id)
            try control.restore()
            XCTAssertEqual(restarts(), 2)
            XCTAssertEqual(try control.read(), DockPreferences())
            XCTAssertFalse(control.needsRecovery)
        }
    }

    func testRecoveryHonorsCustomDelayAndPreservesOtherKeys() throws {
        try check { control, _ in
            let prefs = try XCTUnwrap(UserDefaults(suiteName: control.domain))
            prefs.set(false, forKey: "autohide")
            prefs.set(0.375, forKey: "autohide-delay")
            prefs.set("left", forKey: "orientation")
            prefs.synchronize()
            let id = UUID()
            try control.hide(id: id)
            let next = UUID()
            try control.hide(id: next)
            try control.restore(id: id)
            XCTAssertEqual(try control.read(), DockPreferences(autoHide: true, delay: 3600))
            try control.restore(id: next)
            XCTAssertEqual(try control.read(), DockPreferences(autoHide: false, delay: 0.375))
            XCTAssertEqual(prefs.string(forKey: "orientation"), "left")
        }
    }

    func testManualChangesArePreserved() throws {
        try check { control, _ in
            try control.hide(id: UUID())
            let prefs = try XCTUnwrap(UserDefaults(suiteName: control.domain))
            prefs.set(false, forKey: "autohide")
            prefs.set(0.1, forKey: "autohide-delay")
            prefs.synchronize()
            try control.restore()
            XCTAssertEqual(try control.read(), DockPreferences(autoHide: false, delay: 0.1))
        }
    }

    func testLongerDelayIsPreserved() {
        let original = DockPreferences(autoHide: true, delay: 9000)
        XCTAssertEqual(original.hidden, original)
        XCTAssertEqual(original.restored(from: original.hidden), original)
    }

    func testSecondInstanceCannotOwnTheSameBackup() throws {
        try check { control, _ in
            XCTAssertThrowsError(try control.acquire())
        }
    }

    func testInvalidBackupPreventsOverwritingOriginals() throws {
        try check { control, restarts in
            try Data("broken".utf8).write(to: control.directory.appending(path: "system-dock.json"))
            XCTAssertThrowsError(try control.hide(id: UUID()))
            XCTAssertEqual(restarts(), 0)
            XCTAssertEqual(try control.read(), DockPreferences())
        }
    }
}
