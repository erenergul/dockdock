import XCTest

@testable import DockDock

final class ModelTests: XCTestCase {
    let first = Space(name: "Test", symbol: "star", theme: .dusk)
    let second = Space(name: "Other", symbol: "heart", theme: .lagoon)

    func testSpacesHaveIndependentSettingsAndWrapAround() {
        var config = Configuration(first: first)
        config.spaces.append(second)
        config.active.size = 60
        config.next()
        XCTAssertEqual(config.active, second)
        config.next()
        XCTAssertEqual(config.active.size, 60)
        config.removeActive()
        config.removeActive()
        XCTAssertEqual(config.spaces, [second])
        XCTAssertEqual(config.selected, second.id)
    }

    func testWebValidation() {
        for url in [
            "file:///etc/hosts", "javascript:alert(1)", "ftp://example.org", "http://", "https://a b",
            "https://x:y@example.org", "", "example.com",
        ] {
            XCTAssertNil(Pin.web(url), url)
        }
        XCTAssertEqual(Pin.web(" https://example.org/docs ")?.title, "example.org")
        XCTAssertEqual(Pin.web("http://localhost:3000", title: " Local ")?.title, "Local")
    }

    func testReorderAndDeduplicate() throws {
        var space = first
        let a = try XCTUnwrap(Pin.web("https://example.org"))
        let b = Pin.file(URL(fileURLWithPath: "/Applications"))
        space.add(a)
        space.add(b)
        space.add(Pin(url: a.url, title: "Same"))
        space.move(a.id, by: -1)
        XCTAssertEqual(space.pins, [a, b])
        space.move(a.id, by: 1)
        XCTAssertEqual(space.pins, [b, a])
    }

    func testPersistence() throws {
        var config = Configuration(first: first)
        config.active.add(.file(URL(fileURLWithPath: "/Applications")))
        config.active.widgets = Widget.allCases
        config.edge = .right
        config.autoHide = true
        XCTAssertEqual(try Configuration.load(JSONEncoder().encode(config)), config)
    }

    func testOutOfRangeSettingsAreRepaired() throws {
        var config = Configuration(first: first)
        config.selected = UUID()
        config.active.size = 1000
        config.offset = -50
        let loaded = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertEqual(loaded.active.size, 68)
        XCTAssertEqual(loaded.offset, 0)
        XCTAssertEqual(loaded.selected, first.id)
    }

    func testRejectBrokenSettings() throws {
        var config = Configuration(first: first)
        config.spaces = []
        XCTAssertThrowsError(try Configuration.load(JSONEncoder().encode(config)))
        config.spaces = [first, first]
        XCTAssertThrowsError(try Configuration.load(JSONEncoder().encode(config)))
        config.spaces = [first]
        config.active.widgets = [.clock, .clock]
        XCTAssertThrowsError(try Configuration.load(JSONEncoder().encode(config)))
        config.active.widgets = []
        config.active.pins = [Pin(url: URL(string: "custom://test")!, title: "Test")]
        XCTAssertThrowsError(try Configuration.load(JSONEncoder().encode(config)))
    }

    func testTimerPausesAndResumesAcrossSleep() {
        var timer = FocusTimer()
        let start = Date(timeIntervalSince1970: 0)
        timer.toggle(at: start)
        timer.toggle(at: start + 30)
        XCTAssertEqual(timer.remaining(at: start + 200), 1470)
        timer.toggle(at: start + 200)
        XCTAssertEqual(timer.remaining(at: start + 210), 1460)
        XCTAssertEqual(timer.remaining(at: start + 1800), 0)
        timer.toggle(at: start + 1800)
        XCTAssertEqual(timer.remaining(at: start + 1800), 1500)
    }
}

final class DockLayoutTests: XCTestCase {
    func testMigratingOriginalPresets() throws {
        var config = Configuration(
            first: Space(
                name: "Mine", symbol: "sun.max.fill", theme: .dusk,
                pins: [Pin.file(.downloadsDirectory)], widgets: [.date, .clock]))
        config.generation = nil
        config.spaces.append(Space(name: "Custom", symbol: "heart.fill", theme: .dusk, widgets: [.clock]))
        let migrated = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertEqual(migrated.active.pins, config.active.pins)
        XCTAssertEqual(migrated.active.theme, .glass)
        XCTAssertTrue(migrated.active.widgets.contains(.music))
        XCTAssertEqual(migrated.spaces.last, config.spaces.last)
        XCTAssertEqual(migrated.generation, 2)
        XCTAssertEqual(try Configuration.load(JSONEncoder().encode(migrated)), migrated)
    }

    func testReorderAcrossAppsAndCards() throws {
        let a = try XCTUnwrap(Pin.web("https://example.com"))
        let b = try XCTUnwrap(Pin.web("https://example.org"))
        var item = Space(name: "Test", symbol: "star", theme: .studio, pins: [a, b], widgets: [.clock, .focus])
        item.place("clock", at: b.id.uuidString)
        XCTAssertEqual(item.keys, [a.id.uuidString, "clock", b.id.uuidString, "focus"])
        item.move(b.id, by: -1)
        XCTAssertEqual(item.keys, [b.id.uuidString, "clock", a.id.uuidString, "focus"])
        item.toggle(.clock)
        item.toggle(.music)
        item.remove(a.id.uuidString)
        item.place("music", at: b.id.uuidString)
        XCTAssertEqual(item.keys, ["music", b.id.uuidString, "focus"])
        let config = Configuration(first: item)
        XCTAssertEqual(try Configuration.load(JSONEncoder().encode(config)).active.keys, item.keys)
    }

    func testInvalidOrderDoesNotDuplicateOrHide() {
        var item = Space(name: "Test", symbol: "star", theme: .pixel, widgets: [.clock, .music])
        item.order = ["music", "missing", "music"]
        item.place("missing", at: "clock")
        XCTAssertEqual(item.keys, ["music", "clock"])
    }

    func testWeatherAndQueryEncoding() throws {
        XCTAssertNil(WeatherReading.cityURL(" "))
        let url = try XCTUnwrap(WeatherReading.cityURL("İzmir & Çeşme"))
        let parts = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.host, "geocoding-api.open-meteo.com")
        XCTAssertEqual(parts.queryItems?.first?.value, "İzmir & Çeşme")
        let data = Data(
            #"{"temperature_2m":12.4,"weather_code":0,"is_day":0,"wind_speed_10m":3.2,"relative_humidity_2m":83}"#.utf8)
        let conditions = try JSONDecoder().decode(WeatherReading.self, from: data)
        XCTAssertEqual(conditions.icon, "moon.stars.fill")
    }

    @MainActor func testLayoutCapsAndOverflow() {
        let model = Store(testConfiguration: .initial())
        model.running = (0..<9).map { Pin.file(URL(fileURLWithPath: "/Applications/Example\($0).app")) }
        let normal = Metrics(model, limit: 1280)
        XCTAssertLessThanOrEqual(normal.frame(limit: 1280).width, 1280)
        XCTAssertEqual(normal.extra.count, 4)
        XCTAssertEqual(normal.overflow.count, 5)
        model.config.active.widgets = Widget.allCases
        model.config.edge = .right
        let side = Metrics(model, limit: 570)
        XCTAssertTrue(side.vertical)
        XCTAssertEqual(side.frame(limit: 570).height, 570)
        XCTAssertGreaterThanOrEqual(side.size, 32)
        let preview = Metrics(model, limit: 900, preview: true)
        XCTAssertFalse(preview.vertical)
        XCTAssertEqual(preview.extra.count, 9)
        XCTAssertTrue(preview.overflow.isEmpty)
    }
}

final class TimeZoneTests: XCTestCase {
    func testDifferentCitiesAcrossMidnight() throws {
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-31T22:10:00Z"))
        let tokyo = WorldTime(instant, zone: "Asia/Tokyo")
        XCTAssertEqual(tokyo.day, 1)
        XCTAssertEqual(tokyo.text, "07:10")
        XCTAssertEqual(WorldTime(instant, zone: "Europe/Istanbul").text, "01:10")
        XCTAssertEqual(WorldTime(instant, zone: "America/New_York").text, "17:10")
        XCTAssertEqual(WorldTime(instant, zone: "Europe/London").text, "22:10")
    }
}

final class DesktopBehaviorTests: XCTestCase {
    func testZoomFollowsCursorWithoutJumpingAtIconBoundary() {
        let keys = ["a", "b", "c", "d"]
        let left = Lens(slots: keys, over: "b", fraction: 0.5, maximum: 1.3)
        let right = Lens(slots: keys, over: "c", fraction: -0.5, maximum: 1.3)
        for key in keys { XCTAssertEqual(left.scale(key), right.scale(key), accuracy: 0.0001) }
        let centered = Lens(slots: keys, over: "b", fraction: 0, maximum: 1.3)
        XCTAssertEqual(centered.scale("b"), 1.3, accuracy: 0.0001)
        XCTAssertGreaterThan(centered.scale("a"), 1)
        XCTAssertEqual(centered.scale("d"), 1)
        XCTAssertEqual(centered.scale("removed"), 1)
    }

    func testWindowsWithDuplicateTitlesAndMatchingBounds() {
        let a = CGRect(x: 0, y: 0, width: 420, height: 300)
        let b = a.offsetBy(dx: 460, dy: 50)
        let targets = [("Editor", a), ("Editor", b)]
        XCTAssertEqual(PeekPlacement.match(b, name: "Editor", in: targets), 1)
        XCTAssertNil(PeekPlacement.match(a, name: "Editor", in: [("Editor", a), ("Editor", a)]))
        XCTAssertNil(PeekPlacement.match(.zero, name: "", in: targets))
        XCTAssertEqual(PeekPlacement.match(b, name: "", in: targets), 1)
    }

    func testPreviewFitsDisplayWithNegativeOrigin() {
        let screen = CGRect(x: -1440, y: 90, width: 1440, height: 880)
        for edge in Edge.allCases {
            let dock = CGRect(x: -1320, y: 100, width: 65, height: 65)
            let frame = PanelPlacement(
                tile: CGRect(x: -1439, y: 100, width: 36, height: 36), dock: dock, screen: screen,
                size: CGSize(width: 450, height: 180), edge: edge, style: .liquid).frame
            XCTAssertTrue(screen.contains(frame))
        }
    }

    func testDodgeConvertsWindowCoordinates() {
        let dock = CGRect(x: 140, y: 10, width: 800, height: 66)
        let window = CGRect(x: 500, y: 80, width: 500, height: 680)
        XCTAssertTrue(Obstruction.intersects(window, dock: dock, primaryHeight: 800))
        XCTAssertFalse(Obstruction.intersects(window.offsetBy(dx: 0, dy: -50), dock: dock, primaryHeight: 800))
        XCTAssertTrue(
            Obstruction.intersects(
                window.offsetBy(dx: -1280, dy: -900),
                dock: dock.offsetBy(dx: -1280, dy: 900), primaryHeight: 800))
    }

    func testRevealOnlyAtEdgeWhenHidden() {
        let screen = CGRect(x: 0, y: 0, width: 1100, height: 800)
        let dock = CGRect(x: 200, y: 10, width: 700, height: 66)
        let zone = Obstruction.zone(for: dock, within: screen, edge: .bottom, hidden: true)
        XCTAssertTrue(zone.contains(CGPoint(x: 500, y: 2)))
        XCTAssertFalse(zone.contains(CGPoint(x: 500, y: 40)))
        XCTAssertFalse(zone.contains(CGPoint(x: 150, y: 2)))
        let right = Obstruction.zone(for: dock, within: screen, edge: .right, hidden: true)
        XCTAssertTrue(right.contains(CGPoint(x: 1098, y: 35)))
        XCTAssertFalse(right.contains(CGPoint(x: 1080, y: 35)))
    }

    func testLegacyVisibilityAndNewPreferences() throws {
        var config = Configuration(first: Space(name: "Test", symbol: "star", theme: .aurora))
        config.autoHide = true
        XCTAssertEqual(config.visibility, .automatic)
        config.visibility = .overlap
        config.windowPreviews = false
        config.themeMotion = false
        let roundTrip = try Configuration.load(JSONEncoder().encode(config))
        XCTAssertEqual(roundTrip.visibility, .overlap)
        XCTAssertEqual(roundTrip.windowPreviews, false)
        XCTAssertEqual(roundTrip.themeMotion, false)
        config.visibility = .always
        XCTAssertFalse(config.autoHide)
        XCTAssertEqual(config.visibility, .always)
    }
}

final class DragRemovalTests: XCTestCase {
    func testOnlyUnpinsItemsInSameWorkspace() {
        let pin = Pin.file(.downloadsDirectory)
        var space = Space(name: "Work", symbol: "leaf", theme: .blossom, pins: [pin], widgets: [.music, .clock])
        let prefix = "dockdock:" + space.id.uuidString + ":"
        XCTAssertFalse(space.unpinDrop("dockdock:" + UUID().uuidString + ":music"))
        XCTAssertFalse(space.unpinDrop(pin.url.absoluteString))
        XCTAssertFalse(space.unpinDrop(prefix + "missing"))
        XCTAssertEqual(space.keys.count, 3)
        XCTAssertTrue(space.unpinDrop(prefix + pin.id.uuidString))
        XCTAssertTrue(space.unpinDrop(prefix + "clock"))
        XCTAssertEqual(space.keys, ["music"])
    }
}
