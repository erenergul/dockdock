import XCTest

@testable import DockDock

final class NextTests: XCTestCase {
    var config: Configuration { Configuration(first: Space(name: "Kod", symbol: "star", theme: .glass)) }
    func testTurkishSpokenNumbers() {
        XCTAssertEqual(VoiceCommand.parse("Yirmi beş dakika odak başlat.", config: config), .focus(25))
        XCTAssertEqual(VoiceCommand.parse("Altı dakika odaklan", config: config), .focus(6))
        XCTAssertNil(VoiceCommand.parse("Altmış bir dakika odak başlat", config: config))
    }
    func testOneGestureOneDecision() {
        XCTAssertEqual(DokiDecision.read("Evet, devam et."), .accept)
        XCTAssertEqual(DokiDecision.read("Evet devam etme"), .unknown)
        XCTAssertEqual(DokiDecision.read("İptal"), .reject)
        XCTAssertEqual(DokiDecision.read("maybe yes proceed"), .unknown)
    }
    @MainActor func testReviewHasLimitedVoiceScope() async {
        XCTAssertTrue(Doki.permitsVoice(.open("Safari")))
        XCTAssertFalse(Doki.permitsVoice(.volume(90)))
        XCTAssertFalse(Doki.permitsVoice(.typeText("Hello")))
        XCTAssertFalse(Doki.permitsVoice(.note("Hi")))
        XCTAssertFalse(Doki.permitsVoice(.minimizeAll))
    }
    func testRoutineValidation() throws {
        let item = try DokiRoutine.create(
            "Çalışmaya başlayalım", "Safari aç\nCodex aç\n25 dakika odak başlat", config: config)
        XCTAssertTrue(item.matches("Çalışmaya başlayalım!"))
        XCTAssertFalse(item.matches("Çalışmaya başlayalım mı?"))
        XCTAssertEqual(try CommandPlan.parse(item.commands, config: config).steps.count, 3)
        for invalid in [
            "", "yaz Merhaba", "unsupported",
            Array(repeating: "Open Safari", count: 6).joined(separator: "\n"),
        ] { XCTAssertThrowsError(try DokiRoutine.create("test", invalid, config: config)) }
    }
    @MainActor func testRoutineWaitsAndSurvivesRestart() async throws {
        let suite = "DockDock.Test." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        let store = Store(testConfiguration: config)
        let initial = Doki(store: store, preferences: prefs)
        try initial.saveRoutine("Günaydın", "10 dakika odak başlat")
        try initial.saveRoutine("Günaydın", "15 dakika odak başlat")
        let second = Doki(store: store, preferences: prefs)
        XCTAssertEqual(second.routines.count, 1)
        second.simulate("Günaydın")
        for _ in 0..<20 where second.phase == .working { try await Task.sleep(for: .milliseconds(15)) }
        XCTAssertEqual(second.phase, .review)
        XCTAssertTrue(second.voiceApproval)
        XCTAssertFalse(store.focus.inProgress)
        second.cancel()
        second.remove(try XCTUnwrap(second.routines.first))
        XCTAssertTrue(Doki(store: store, preferences: prefs).routines.isEmpty)
    }
    @MainActor func testCloudRequiresExplicitApprovalBeforeContact() async throws {
        let suite = "DockDock.Test." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        prefs.set(ModelProvider.openAI.rawValue, forKey: "doki.provider")
        let store = Store(testConfiguration: config)
        let doki = Doki(store: store, preferences: prefs)
        doki.simulate("Ağaçların yaprakları neden yeşildir?")
        for _ in 0..<25 where doki.phase == .working { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(doki.phase, .review)
        XCTAssertFalse(doki.voiceApproval)
        XCTAssertTrue(doki.steps.first?.contains("OpenAI") == true)
        doki.cancel()
        XCTAssertTrue(doki.steps.isEmpty)
    }
    func testMemoryExpiresAndDoesNotMoveBetweenModels() {
        var history = DokiConversation()
        let date = Date.now
        for i in 1...4 { history.add("Prompt \(i)", answer: "Answer \(i)", scope: "one", now: date) }
        XCTAssertEqual(history.count, 3)
        let prompt = history.prompt("next", scope: "one", now: date)
        XCTAssertTrue(prompt.contains("Answer 4"))
        XCTAssertFalse(prompt.contains("Answer 1"))
        XCTAssertEqual(history.prompt("next", scope: "two", now: date), "next")
        XCTAssertEqual(history.prompt("next", scope: "one", now: date.addingTimeInterval(601)), "next")
        XCTAssertEqual(history.count, 0)
    }
    func testLocalPortsOnly() {
        let lines = "cnode\nn*:3000\nn127.0.0.1:3000\nn[::1]:8080\nn192.0.2.1:443\nn*:65536"
        XCTAssertEqual(LocalPort.parse(lines).map(\.id), [3000, 8080])
    }
    func testDockerParser() {
        let rows = LocalContainer.parse(
            "abcdef123456\tservice\trunning\ninvalid\tx\tstopped\n-a\tattack\trunning\n")
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.running, true)
    }
    func testGitSummary() {
        let repo = RepoSummary(
            status: "## main...origin/main\n M file.swift\n?? notes.md\n", commit: "abcd hello\n")
        XCTAssertEqual(repo.branch, "main...origin/main")
        XCTAssertEqual(repo.changes.count, 2)
        XCTAssertEqual(repo.commit, "abcd hello")
    }
    func testDeviceData() throws {
        let object = [
            "SPBluetoothDataType": [
                [
                    "device_connected": [
                        ["AirPods": ["device_batteryLevelLeft": "80%", "device_batteryLevelCase": "15%"]],
                        ["Mouse": ["device_batteryLevel": "55%"]],
                    ]
                ]
            ]
        ]
        let result = try PodBattery.parse(JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(result.count, 1)
        XCTAssertTrue(result[0].contains("80%"))
        XCTAssertTrue(result[0].contains("15%"))
    }
    func testSavedTargets() {
        XCTAssertNotNil(Transfer.endpoint("user@dev.local:2222", ssh: true))
        XCTAssertNotNil(Transfer.endpoint("example.org/health", ssh: false))
        for value in [
            "-v", "user:secret@server", "host;id", "@host", "demo:70000", "//host", "user@host?x=y", "host\n",
        ] { XCTAssertNil(Transfer.endpoint(value, ssh: true)) }
        for value in [
            "https://user:pass@example.org", "https://example.org?q=secret", "http://a.com", "file:///tmp/x",
        ] { XCTAssertNil(Transfer.endpoint(value, ssh: false)) }
    }
    func testDownloads() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data(repeating: 1, count: 30).write(to: folder.appendingPathComponent("test.crdownload"))
        XCTAssertEqual(TransferProgress.scan(in: folder, now: .now)?.bytes, 30)
        XCTAssertNil(TransferProgress.scan(in: folder, now: Date().addingTimeInterval(90)))
        XCTAssertNil(TransferProgress(bytes: 20, total: 0).fraction)
        XCTAssertEqual(TransferProgress(bytes: 80, total: 100).label, "80%")
    }
    func testCheckedThemes() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Resources/Themes.json"))
        var items = try GalleryDesign.read(data)
        XCTAssertGreaterThanOrEqual(items.count, 6)
        items.append(items[0])
        XCTAssertThrowsError(try GalleryDesign.read(JSONEncoder().encode(items)))
        XCTAssertThrowsError(try GalleryDesign.read(Data(repeating: 0, count: 65537)))
    }
    func testReleaseOrder() {
        XCTAssertTrue(ReleaseVersion.newer("v0.10.1", than: "0.9.9"))
        XCTAssertFalse(ReleaseVersion.newer("0.9.9", than: "0.9.9"))
        XCTAssertFalse(ReleaseVersion.newer("1.2.0-beta", than: "0.9.9"))
        XCTAssertFalse(ReleaseVersion.newer("0.9", than: "0.9.9"))
    }
}
