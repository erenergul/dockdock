import XCTest

@testable import DockDock

final class TileRefreshTests: XCTestCase {
    private var space: Space { Space(name: "Demo", symbol: "star", theme: .glass, widgets: []) }

    func testOnlyVisibleSecondsNeedSecondTicks() {
        var config = Configuration(first: space)
        func schedule(_ widget: Widget, vertical: Bool = false, running: Bool = false) -> TileRefresh {
            .schedule(for: widget, config: config, focusRunning: running, vertical: vertical)
        }
        XCTAssertEqual(schedule(.clock), .minute)
        config.clockSeconds = true
        XCTAssertEqual(schedule(.clock), .periodic(1))
        XCTAssertEqual(schedule(.clock, vertical: true), .minute)
        XCTAssertEqual(schedule(.date), .minute)
        XCTAssertEqual(schedule(.focus), .onChange)
        XCTAssertEqual(schedule(.focus, running: true), .periodic(1))
        for widget in [Widget.music, .weather, .audio, .note, .reminders, .network, .cpu, .rings] {
            XCTAssertEqual(schedule(widget, running: true), .onChange)
        }
        for widget in [Widget.codex, .antigravity, .claude] {
            XCTAssertEqual(schedule(widget), .periodic(30))
        }
    }

    func testPersonalCardsUseTheirOwnClock() throws {
        var config = Configuration(first: space)
        for kind in PersonalWidget.Kind.allCases {
            var item = PersonalWidget(kind: kind, name: "Demo")
            if kind == .group { item.add(try XCTUnwrap(Pin.web("https://swift.org"))) }
            config.active.save(item)
            XCTAssertNotNil(config.active.creation(item.key))
            let cadence = TileRefresh.schedule(
                for: item.key, config: config, focusRunning: false, vertical: false)
            switch kind {
            case .clock: XCTAssertEqual(cadence, .minute)
            case .countdown: XCTAssertEqual(cadence, .periodic(1))
            case .group, .status, .system: XCTAssertEqual(cadence, .onChange)
            }
        }
    }

    func testDirectStatusReadsRespectSamplingInterval() {
        var config = Configuration(first: space)
        config.sampleSeconds = 5
        config.active.widgets = [.battery, .disk]
        XCTAssertFalse(config.active.needsMetrics)
        XCTAssertFalse(config.active.needsNetworkRates)
        for widget in [Widget.battery, .disk, .memory] {
            XCTAssertEqual(
                TileRefresh.schedule(for: widget, config: config, focusRunning: false, vertical: true),
                .periodic(5))
        }
    }

    func testOnlyVisibleTrafficConsumersRequestNetworkSamples() {
        var current = space
        for widget in [Widget.cpu, .memory, .network, .rings] {
            current.widgets = [widget]
            XCTAssertTrue(current.needsMetrics)
            XCTAssertEqual(current.needsNetworkRates, widget == .network || widget == .rings)
        }
        current.widgets = []
        var item = PersonalWidget(kind: .system, name: "Computer")
        current.save(item)
        XCTAssertTrue(current.needsMetrics)
        XCTAssertFalse(current.needsNetworkRates)
        for direction in [PersonalWidget.Metric.up, .down] {
            item.metrics = [.cpu, .ram, direction]
            current.save(item)
            XCTAssertTrue(current.needsNetworkRates)
        }
        current.toggle(item.key)
        XCTAssertFalse(current.needsMetrics)
        XCTAssertFalse(current.needsNetworkRates)
    }

    @MainActor func testResumingNetworkSamplingWaitsForBaseline() throws {
        XCTAssertTrue(try XCTUnwrap(SystemSample.read(includeNetwork: false)).adapters.isEmpty)
        let metrics = SystemMetrics()
        metrics.sample(includeNetwork: false)
        metrics.sample(includeNetwork: true)
        XCTAssertFalse(metrics.history.isEmpty)
        XCTAssertEqual(metrics.down, "—")
        XCTAssertEqual(metrics.up, "—")
    }
}
