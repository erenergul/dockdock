import XCTest

@testable import DockDock

final class DokiTests: XCTestCase {
    func testWakePhrase() {
        XCTAssertNil(DokiPhrase.command("dinle"))
        XCTAssertNil(DokiPhrase.command("hey dokidoki"))
        XCTAssertNil(DokiPhrase.command("they doki"))
        XCTAssertEqual(DokiPhrase.command("Hey Doki!"), "")
        XCTAssertEqual(DokiPhrase.command("Hey, Doki 25 dakika odak başlat"), "25 dakika odak başlat")
        XCTAssertEqual(DokiPhrase.command("önceki konuşma. HEY DOKİ, Codex limiti?"), "Codex limiti")
        XCTAssertEqual(DokiPhrase.command("Hey Doki test Hey Doki başla"), "başla")
    }
    func testOptionRequiresTwoCleanTaps() {
        var gesture = OptionGesture()
        for (i, pressed) in [true, false, true, false, true, false].enumerated() {
            XCTAssertEqual(
                gesture.sample(option: pressed, other: false, inputCount: 0, at: Double(i) * 0.11), i == 3)
        }
    }
    func testOptionRejectsOtherShortcutsAndLongPress() {
        for scenario in 0...3 {
            var gesture = OptionGesture()
            let times: [Double] =
                scenario == 0
                ? [0, 0.5, 0.65, 0.77] : scenario == 1 ? [0, 0.1, 0.7, 0.8] : [0, 0.1, 0.2, 0.28]
            for (i, pressed) in [true, false, true, false].enumerated() {
                XCTAssertFalse(
                    gesture.sample(
                        option: pressed, other: scenario == 2 && i == 1,
                        inputCount: scenario == 3 && i >= 2 ? 1 : 0, at: times[i]))
            }
        }
    }
    func testSpeechEndNeedsWordsAndSilence() {
        var boundary = SpeechBoundary()
        XCTAssertFalse(boundary.finished(at: 5))
        boundary.lastWord = 5
        XCTAssertFalse(boundary.finished(at: 6))
        boundary.sound(0.6, at: 6.1)
        XCTAssertFalse(boundary.finished(at: 6.4))
        XCTAssertTrue(boundary.finished(at: 7))
        boundary.sound(0.8, at: 8.9)
        XCTAssertTrue(boundary.finished(at: 9))
    }
    func testNotchPlacement() {
        for camera in [false, true] {
            let bounds = CGRect(x: 100, y: 50, width: 1400, height: 900)
            let layout = IslandGeometry(
                screen: bounds, visible: bounds.insetBy(dx: 0, dy: 32), inset: camera ? 40 : 0,
                left: camera ? CGRect(x: 100, y: 910, width: 600, height: 40) : nil,
                right: camera ? CGRect(x: 900, y: 910, width: 600, height: 40) : nil, button: nil)
            for panel in [DokiPanel.prompt, .review, .result] {
                let rect = layout.frame(.voice(panel))
                XCTAssertTrue(bounds.contains(rect))
                XCTAssertEqual(rect.maxY, layout.top)
                XCTAssertEqual(rect.midX, layout.center)
                XCTAssertGreaterThan(rect.width - layout.cutout, 300)
                XCTAssertLessThan(rect.height, layout.frame(.open).height)
            }
        }
    }
    @MainActor private func context() -> (Store, Doki) {
        let store = Store(
            testConfiguration: Configuration(first: Space(name: "Test", symbol: "star", theme: .glass)))
        return (
            store, Doki(store: store, preferences: UserDefaults(suiteName: "DokiTests." + UUID().uuidString)!)
        )
    }
    @MainActor private func settle(_ doki: Doki) async throws {
        for _ in 0..<50 where doki.phase == .working { try await Task.sleep(for: .milliseconds(10)) }
    }
    @MainActor func testDefaultsAndAutomaticCommand() async throws {
        let (store, doki) = context()
        XCTAssertTrue(doki.doubleOption)
        XCTAssertFalse(doki.wakeEnabled)
        XCTAssertFalse(doki.readResults)
        doki.simulate("15 dakika odak başlat")
        try await settle(doki)
        XCTAssertEqual(doki.phase, .success)
        XCTAssertTrue(store.focus.inProgress)
        XCTAssertTrue(doki.result.contains("15"))
        doki.cancel()
        XCTAssertFalse(doki.panelVisible)
        XCTAssertTrue(doki.transcript.isEmpty)
        XCTAssertTrue(doki.result.isEmpty)
    }
    @MainActor func testWakeWordHidesAmbientSpeechAndWaitsForApproval() async throws {
        let (store, doki) = context()
        doki.simulate("Ortamda geçen konuşma", standby: true, finish: false)
        XCTAssertTrue(doki.transcript.isEmpty)
        XCTAssertFalse(doki.panelVisible)
        doki.simulate("önceki konuşma Hey Doki 25 dakika odak başlat", standby: true)
        try await settle(doki)
        XCTAssertEqual(doki.transcript, "25 dakika odak başlat")
        XCTAssertEqual(doki.phase, .review)
        XCTAssertFalse(store.focus.inProgress)
        doki.confirm()
        try await settle(doki)
        XCTAssertTrue(store.focus.inProgress)
        XCTAssertEqual(doki.phase, .success)
        doki.cancel()
    }
    @MainActor func testCancelSleepAndManualPanelDiscardApproval() async throws {
        for route in 0..<3 {
            let (store, doki) = context()
            doki.simulate("Not al Deneme")
            try await settle(doki)
            XCTAssertEqual(doki.phase, .review)
            switch route {
            case 0: doki.cancel()
            case 1: doki.setSuspended(true)
            default: doki.manualPanel(store, visible: true)
            }
            let before = store.scratch
            doki.confirm()
            await Task.yield()
            XCTAssertEqual(store.scratch, before)
            XCTAssertEqual(doki.phase, .off)
            XCTAssertTrue(doki.steps.isEmpty)
        }
    }
    @MainActor func testMultiStepRunsOnlyOnce() async throws {
        let (store, doki) = context()
        store.scratch = ""
        doki.simulate("25 dakika odak başlat sonra not al Merhaba")
        try await settle(doki)
        XCTAssertEqual(doki.steps.count, 2)
        XCTAssertFalse(store.focus.inProgress)
        doki.confirm()
        doki.confirm()
        try await settle(doki)
        XCTAssertEqual(store.scratch, "Merhaba")
        XCTAssertTrue(store.focus.inProgress)
        doki.cancel()
    }
    @MainActor func testReviewBoundary() async {
        XCTAssertTrue(Doki.needsReview(.volume(95), focusRunning: false))
        XCTAssertTrue(Doki.needsReview(.focus(25), focusRunning: true))
        XCTAssertTrue(Doki.needsReview(.github, focusRunning: false))
        XCTAssertTrue(Doki.needsReview(.minimizeAll, focusRunning: false))
        XCTAssertFalse(Doki.needsReview(.pause, focusRunning: true))
    }
}
