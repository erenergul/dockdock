import AppKit
import XCTest

@testable import DockDock

final class CommandPlanTests: XCTestCase {
    private var config: Configuration {
        var c = Configuration(first: Space(name: "İş", symbol: "star", theme: .kelp))
        c.spaces.append(Space(name: "Kod", symbol: "star", theme: .glass))
        return c
    }
    func testOrderAndSeparators() throws {
        let c = config
        let plan = try XCTUnwrap(
            CommandPlan.chained(
                "Kod alanına geç, ardından 20 dakika odak başlat sonra Codex limiti", config: c))
        XCTAssertEqual(plan.steps, [.workspace(c.spaces[1].id), .focus(20), .query(.codex)])
        XCTAssertEqual(
            try CommandPlan.chained("Safari ve Codex’i yan yana aç sonra sesi yüzde 20 yap", config: c)?
                .steps, [.split("safari", "codexi"), .volume(20)])
        XCTAssertEqual(
            try CommandPlan.chained("Spotify'ı aç ve sesi yüzde 30 yap", config: c)?.steps,
            [.open("spotifyi"), .volume(30)])
        XCTAssertEqual(
            try CommandPlan.chained("Start focus 25 then Codex usage", config: c)?.steps,
            [.focus(25), .query(.codex)])
    }
    func testLiteralContentDoesNotTurnIntoCommands() throws {
        for text in [
            "Not al Bugün, sonra Safari aç", "Yaz dur ve devam et", "Hatırlat 15:20 dosyayı aç sonra gönder",
        ] {
            XCTAssertNil(try CommandPlan.chained(text, config: config))
        }
    }
    func testRejectPartialOrUntrustedPlans() {
        for text in [
            "Start focus 20 then delete files", "Sesi yüzde 20 yap sonra buraya yaz Merhaba",
            "Bugünkü toplantılar sonra GitHub Actions", "Start focus 20 then volume 101",
        ] {
            XCTAssertThrowsError(try CommandPlan.chained(text, config: config), text)
        }
        for steps in [
            ["note untrusted"], ["remind 14:15 hi"], ["type test"], ["GitHub Actions"], ["scroll down"],
            ["Open project in Xcode"], ["minimize all windows"], [],
            Array(repeating: "pause focus", count: 6),
        ] {
            XCTAssertThrowsError(try CommandPlan.validateSuggestions(steps, config: config))
        }
    }
    @MainActor func testReviewDoesNotMutateStore() async throws {
        let store = Store(testConfiguration: config)
        let plan = try CommandPlan([.focus(18), .pause, .note("Test")])
        let original = store.focus
        let note = store.scratch
        let labels = try plan.labels(store: store)
        XCTAssertEqual(original, store.focus)
        XCTAssertEqual(note, store.scratch)
        var changes = [Int]()
        let answer = try await plan.execute(store: store, confirmed: labels) { changes.append($0) }
        XCTAssertEqual(changes.last, 3)
        XCTAssertNil(store.focus.end)
        XCTAssertEqual(store.focus.remaining(at: .now), 18 * 60)
        XCTAssertTrue(store.scratch.hasSuffix("Test"))
        XCTAssertTrue(answer.contains("✓"))
    }
    @MainActor func testStaleApprovalAndMissingAppsHaveNoEffects() async throws {
        let store = Store(testConfiguration: config)
        let old = store.scratch
        let plan = try CommandPlan([.note("Test"), .workspace(store.config.selected)])
        let labels = try plan.labels(store: store)
        store.config.active.name = "Renamed"
        do {
            _ = try await plan.execute(store: store, confirmed: labels) { _ in XCTFail() }
            XCTFail()
        } catch {}
        XCTAssertEqual(old, store.scratch)
        XCTAssertThrowsError(try CommandPlan([.focus(30), .open("unknown-99b84cc2")]).labels(store: store))
    }
    @MainActor func testFirstFailureStopsLaterChanges() async throws {
        let store = Store(testConfiguration: config)
        let plan = try CommandPlan([.note("First"), .query(.codex), .note("Last")])
        do {
            _ = try await plan.execute(store: store, confirmed: plan.labels(store: store)) { _ in }
            XCTFail()
        } catch { XCTAssertTrue(error.localizedDescription.contains("2/3")) }
        XCTAssertTrue(store.scratch.hasSuffix("First"))
    }
    @MainActor func testCancellationBetweenSteps() async throws {
        let store = Store(testConfiguration: config)
        let plan = try CommandPlan([.note("First"), .note("Last")])
        let task = Task {
            try await plan.execute(store: store, confirmed: plan.labels(store: store)) { progress in
                if progress == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        do {
            _ = try await task.value
            XCTFail()
        } catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertTrue(store.scratch.hasSuffix("First"))
    }
    func testOnDevicePlan() async throws {
        guard ProcessInfo.processInfo.environment["DOCKDOCK_TEST_APPLE_AI"] == "1", OnDeviceGuide.available
        else { throw XCTSkip("Requires a local model") }
        let plan = try await CommandPlan.suggest("Sesi yüzde 35 yap ve 15 dakika odak başlat", config: config)
        XCTAssertEqual(plan.steps, [.volume(35), .focus(15)])
    }
}
