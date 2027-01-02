import AppKit
import XCTest

@testable import DockDock

final class ExpansionTests: XCTestCase {
    var config: Configuration { Configuration(first: Space(name: "Kod", symbol: "star", theme: .forest)) }
    func testToolsAndThemeFilesRemainPortable() throws {
        var c = config
        c.active.widgets = Widget.allCases
        XCTAssertEqual(c.active.widgets.count, 42)
        XCTAssertEqual(Set(c.active.widgets.map(\.rawValue)).count, 42)
        c.active.customFinish = ThemeFinish()
        c.voiceShortcut = true
        XCTAssertEqual(try Configuration.load(JSONEncoder().encode(c)), c)
        for theme in Theme.allCases {
            XCTAssertEqual(theme.palette.count, 7)
            let item = ThemeFile(theme: theme, finish: ThemeFinish(), glass: 0.67, moving: true)
            let data = try JSONEncoder().encode(item)
            XCTAssertEqual(try ThemeFile.decode(data), item)
            XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("widgets"))
        }
    }
    func testThemeImportRejectsInvalidAndOversizedData() throws {
        let invalid = ThemeFile(theme: .mono, finish: ThemeFinish(radius: 777), glass: 0.5, moving: true)
        XCTAssertThrowsError(try ThemeFile.decode(JSONEncoder().encode(invalid)))
        XCTAssertThrowsError(try ThemeFile.decode(Data(repeating: 32, count: 8193)))
        var c = config
        c.active.customFinish = ThemeFinish(transparency: 1)
        XCTAssertThrowsError(try Configuration.load(JSONEncoder().encode(c)))
    }
    func testHotkeyOptIn() {
        var c = config
        XCTAssertFalse(DockShortcut.requested(c).contains { $0.id == 23 })
        c.voiceShortcut = true
        XCTAssertTrue(KeyChord.validID(23))
        XCTAssertEqual(DockShortcut.requested(c).first { $0.id == 23 }?.label, "⌃⌥A")
    }
    func testCalculator() {
        XCTAssertEqual(Arithmetic.calculate(4, "×", 5), 20)
        XCTAssertEqual(Arithmetic.calculate(2, "−", 6), -4)
        XCTAssertNil(Arithmetic.calculate(10, "÷", 0))
        XCTAssertNil(Arithmetic.calculate(.greatestFiniteMagnitude, "×", 4))
    }
    func testUtilityBoundaries() {
        XCTAssertNil(LocalUtility.repository("../dockdock"))
        XCTAssertNil(LocalUtility.repository("test/repo?per_page=2"))
        XCTAssertEqual(LocalUtility.repository("account/demo.app"), "account/demo.app")
        XCTAssertNil(LocalUtility.website("file:///etc"))
        XCTAssertNil(LocalUtility.website("https://a:b@example.org"))
        XCTAssertEqual(LocalUtility.website("example.org")?.scheme, "https")
    }
    func testBluetoothParsingSkipsPrivateFields() throws {
        let data = Data(
            #"{"SPBluetoothDataType":[{"device_connected":[{"Demo":{"device_address":"private","device_batteryLevelLeft":"61%"}}]}]}"#
                .utf8)
        XCTAssertEqual(try LocalUtility.bluetooth(data), ["Demo · L 61%"])
    }
    func testTurkishVoiceCommands() {
        func parse(_ words: String) -> VoiceCommand? { VoiceCommand.parse(words, config: config) }
        XCTAssertEqual(parse("25 dakikalık odak başlat."), .focus(25))
        XCTAssertEqual(parse("Safari’yi sola al!"), .window("safariyi", .left))
        XCTAssertEqual(parse("Safari ve Codex'i yan yana aç"), .split("safari", "codexi"))
        XCTAssertEqual(parse("Sesi yüzde 30 yap"), .volume(30))
        XCTAssertEqual(parse("Spotify'ı aç ve sesi yüzde 30 yap"), .openAndVolume("spotifyi", 30))
        XCTAssertEqual(parse("Hatırlat 18:30 Alışveriş"), .reminder("Alışveriş", 1110))
        XCTAssertEqual(parse("Not al Bugün güzel"), .note("Bugün güzel"))
        XCTAssertEqual(parse("Codex’in ne kadar limiti kalmış?"), .query(.codex))
        XCTAssertEqual(parse("Antigravity hangi görev üzerinde çalışıyor?"), .query(.antigravity))
        XCTAssertEqual(parse("Yarınki toplantılarımı göster"), .meetings(true))
        let c = config
        XCTAssertEqual(VoiceCommand.parse("Kod çalışma alanına geç", config: c), .workspace(c.active.id))
    }
    func testReminderTimeAndGitHubBoundaries() {
        XCTAssertNil(VoiceCommand.parse("Hatırlat 25:00 Toplantı", config: config))
        XCTAssertNil(VoiceCommand.parse("Hatırlat 1:2:03 Toplantı", config: config))
        XCTAssertEqual(
            VoiceCommand.parse("Not al GitHub Actions durumu", config: config), .note("GitHub Actions durumu")
        )
        XCTAssertEqual(VoiceCommand.parse("GitHub Actions neden hata verdi?", config: config), .github)
    }
    @MainActor func testCancelledActionDoesNotUpdateNote() async {
        let store = Store(testConfiguration: config)
        let before = store.scratch
        let task = Task { try await VoiceExecutor.run(.note("cancelled"), store: store) }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Cancelled action ran")
        } catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertEqual(store.scratch, before)
    }
    func testRejectsUnrecognizedOrDestructiveCommands() {
        for words in [
            "E-posta gönder", "dosyaları sil", "yaz satır\niki", "0 dakika odak başlat", "Sesi yüzde 130 yap",
            "sesi 30 yap ve sil", "42; shutdown", "",
        ] {
            XCTAssertNil(VoiceCommand.parse(words, config: config), words)
        }
    }
    @MainActor func testLocalActionsWithoutMicrophone() async throws {
        let store = Store(testConfiguration: config)
        _ = try await VoiceExecutor.run(.focus(12), store: store)
        XCTAssertEqual(store.focus.remaining(at: .now), 720)
        _ = try await VoiceExecutor.run(.pause, store: store)
        XCTAssertNil(store.focus.end)
        _ = try await VoiceExecutor.run(.resume, store: store)
        XCTAssertNotNil(store.focus.end)
        store.scratch = ""
        _ = try await VoiceExecutor.run(.note("QA"), store: store)
        XCTAssertEqual(store.scratch, "QA")
        store.assistantMonitor.demoTask()
        let answer = try await VoiceExecutor.run(.query(.codex), store: store)
        XCTAssertTrue(answer.contains("76"))
    }
    func testModelRequestsNeverMixKeysOrHosts() throws {
        for provider in ModelProvider.allCases where provider != .apple {
            let req = try provider.request(
                model: "demo", key: "do-not-leak", text: "question", image: Data([1, 2, 3]))
            let data = try XCTUnwrap(req.httpBody)
            let body = String(decoding: data, as: UTF8.self)
            XCTAssertTrue(body.contains("AQID"))
            XCTAssertFalse(body.contains("do-not-leak"))
            XCTAssertFalse(req.url!.absoluteString.contains("do-not-leak"))
            if provider.local {
                XCTAssertEqual(req.url?.host, "127.0.0.1")
                XCTAssertNil(req.value(forHTTPHeaderField: "Authorization"))
            } else {
                XCTAssertEqual(req.url?.scheme, "https")
                XCTAssertThrowsError(try provider.request(model: "demo", key: "", text: "x", image: nil))
            }
            XCTAssertThrowsError(
                try provider.request(model: "../../test", key: "demo", text: "x", image: nil))
        }
    }
    func testResponseAdapters() throws {
        let samples: [ModelProvider: String] = [
            .openAI: #"{"choices":[{"message":{"content":"OK"}}]}"#,
            .claude: #"{"content":[{"text":"OK"}]}"#,
            .gemini: #"{"candidates":[{"content":{"parts":[{"text":"OK"}]}}]}"#,
        ]
        for (type, string) in samples { XCTAssertEqual(try type.parse(Data(string.utf8)), "OK") }
    }
    func testScreenAdviceCannotInventCoordinates() {
        let items = [OnDeviceGuide.Line(text: "Save", rect: CGRect(x: 0.2, y: 0.5, width: 0.1, height: 0.25))]
        let reply = OnDeviceGuide.guide(#"{"answer":"Here","target":0}"#, lines: items)
        XCTAssertEqual(ScreenAdvice.read(reply).point, CGPoint(x: 0.25, y: 0.375))
        XCTAssertNil(ScreenAdvice.read(#"{"answer":"Wait","x":1.1,"y":0.5}"#).point)
        XCTAssertNil(ScreenAdvice.read("click 1 2").point)
        XCTAssertNil(
            ScreenAdvice.read(OnDeviceGuide.guide(#"{"answer":"Here","target":5}"#, lines: items)).point)
    }
    func testAppleLocalAnswer() async throws {
        guard ProcessInfo.processInfo.environment["DOCKDOCK_TEST_APPLE_AI"] == "1", OnDeviceGuide.available
        else { throw XCTSkip("Local Apple model not enabled") }
        let answer = try await ModelProvider.apple.ask(model: "Apple", text: "Türkçe merhaba de.", image: nil)
        XCTAssertFalse(answer.isEmpty)
    }
    @MainActor func testAppleLocalGuideOnSyntheticPanel() async throws {
        guard ProcessInfo.processInfo.environment["DOCKDOCK_TEST_APPLE_AI"] == "1", OnDeviceGuide.available
        else { throw XCTSkip("Local Apple model not enabled") }
        let image = NSImage(size: NSSize(width: 640, height: 200))
        image.lockFocus()
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: 640, height: 200)).fill()
        ("Save Document" as NSString).draw(
            at: CGPoint(x: 140, y: 90),
            withAttributes: [.font: NSFont.systemFont(ofSize: 36), .foregroundColor: NSColor.black])
        image.unlockFocus()
        let data = try XCTUnwrap(image.tiffRepresentation)
        let lines = try OnDeviceGuide.lines(in: data)
        XCTAssertTrue(lines.contains { $0.text.contains("Save") })
        let answer = try await OnDeviceGuide.ask("Where is Save Document?", image: data)
        XCTAssertFalse(ScreenAdvice.read(answer).answer.isEmpty)
    }
}
