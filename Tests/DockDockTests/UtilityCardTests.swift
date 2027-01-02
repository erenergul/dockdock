import AppKit
import CoreAudio
import XCTest

@testable import DockDock

final class UtilityCardTests: XCTestCase {
    private func calc(_ keys: [String]) -> String {
        var state = Calculator()
        for k in keys { state.key(k) }
        return state.screen
    }
    func testRelativePercentAndRepeatedEquals() {
        XCTAssertEqual(calc(["2", "0", "0", "+", "1", "0", "%", "="]), "220")
        XCTAssertEqual(calc(["1", "0", "0", "−", "1", "5", "%", "="]), "85")
        XCTAssertEqual(calc(["1", "0", "0", "×", "1", "5", "%", "="]), "15")
        XCTAssertEqual(calc(["5", "+", "2", "=", "="]), "9")
        XCTAssertEqual(calc(["5", "+", "2", "=", "3", "="]), "3")
    }
    func testCalculatorRecoversFromError() {
        XCTAssertEqual(calc(["3", "÷", "0", "="]), "—")
        XCTAssertEqual(calc(["3", "÷", "0", "=", "2", "×", "3", "="]), "6")
        XCTAssertEqual(calc(["5", "×", "−", "2", "="]), "3")
        XCTAssertEqual(calc(["1", "4", "⌫", ".", "2", "5", "±"]), "-1.25")
    }
    func testConnectionMedianAndInvalidValues() {
        XCTAssertTrue(
            LocalUtility.connectionSummary(["200 · 735 ms", "200 · 101 ms", "200 · 145 ms"])?.hasSuffix(
                "145 ms") == true)
        XCTAssertNil(LocalUtility.connectionSummary(["connection failed"]))
        XCTAssertNil(LocalUtility.connectionSummary([]))
        XCTAssertNil(LocalUtility.website("host name/path"))
    }
    func testReadOnlyTerminalCommands() async throws {
        for i in LocalUtility.commands.indices {
            let data = try await LocalUtility.output(LocalUtility.commands[i], LocalUtility.arguments[i])
            XCTAssertFalse(data.isEmpty)
        }
    }
    func testBluetoothCaseAndBothSides() throws {
        let data = Data(
            #"{"SPBluetoothDataType":[{"device_connected":[{"Demo":{"device_batteryLevelLeft":"91%","device_batteryLevelCase":"60%","device_batteryLevelRight":"72%"}}]}]}"#
                .utf8)
        let result = try XCTUnwrap(LocalUtility.bluetooth(data).first)
        XCTAssertTrue(result.contains("L 91%"))
        XCTAssertTrue(result.contains("R 72%"))
        XCTAssertTrue(result.contains("▢ 60%"))
        XCTAssertThrowsError(try LocalUtility.bluetooth(Data("{}".utf8)))
    }
    func testInputDeviceEnumeration() throws {
        guard ProcessInfo.processInfo.environment["DOCKDOCK_TEST_AUDIO_READ"] == "1" else {
            throw XCTSkip("Optional input device check")
        }
        let inputs = SoundHardware.outputs(input: true)
        if let current = SoundHardware.read(SoundHardware.system, kAudioHardwarePropertyDefaultInputDevice),
            current != 0
        {
            XCTAssertTrue(inputs.contains { $0.id == current && !$0.name.isEmpty })
        }
    }
    @MainActor func testCompositorAndCleanup() throws {
        guard ProcessInfo.processInfo.environment["DOCKDOCK_TEST_PANELS"] == "1" else {
            throw XCTSkip("Panel checks disabled")
        }
        _ = NSApplication.shared
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 60),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let water = KelpScene.Water(frame: panel.frame)
        panel.contentView = water
        water.layoutSubtreeIfNeeded()
        let base = try XCTUnwrap(water.layer?.sublayers?.first)
        let layers = try XCTUnwrap(base.sublayers)
        XCTAssertTrue(layers.contains { $0.animation(forKey: "wave") != nil })
        XCTAssertTrue(layers.contains { $0.animation(forKey: "bubble") != nil })
        water.needsLayout = true
        water.layoutSubtreeIfNeeded()
        XCTAssertTrue(layers.first === base.sublayers?.first)
        let indicator = ActivityMotion.Indicator(frame: panel.frame)
        panel.contentView = indicator
        XCTAssertTrue(base.sublayers?.isEmpty ?? true)
        for kind in [ActivityMotion.Kind.ring, .sweep(0.68)] {
            for reduced in [false, true] {
                indicator.apply(kind: kind, color: .cyan, reduced: reduced)
                indicator.layoutSubtreeIfNeeded()
                let gradient = try XCTUnwrap(indicator.layer?.sublayers?.first?.sublayers?.first)
                XCTAssertEqual(gradient.animation(forKey: "loop") == nil, reduced)
            }
        }
        panel.contentView = nil
        panel.orderOut(nil)
    }
}
