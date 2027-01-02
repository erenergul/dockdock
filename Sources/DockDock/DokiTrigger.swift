import AppKit

struct OptionGesture {
    private var pressed: TimeInterval?
    private var first: TimeInterval?
    private var held = false
    private var input: UInt32 = 0
    mutating func sample(option: Bool, other: Bool, inputCount: UInt32, at now: TimeInterval) -> Bool {
        let interrupted = other || inputCount != input
        input = inputCount
        defer { held = option }
        if interrupted {
            pressed = nil
            first = nil
        }
        if let first, now - first > 0.55 { self.first = nil }
        guard option != held, !other else { return false }
        if option {
            pressed = now
            return false
        }
        defer { pressed = nil }
        guard let pressed, (0...0.32).contains(now - pressed) else {
            first = nil
            return false
        }
        if let first, now - first <= 0.55 {
            self.first = nil
            return true
        }
        first = now
        return false
    }
}

/// Inspect only modifier state and aggregate input counters. No key codes,
/// key presses, event taps or Accessibility permission required.
@MainActor final class OptionWatcher {
    private var timer: Timer?
    private var gesture = OptionGesture()
    private var lastChange: UInt32?
    private var lastFlags: CGEventFlags?
    var tapped: (() -> Void)?
    func enable(_ enabled: Bool) {
        guard (timer != nil) != enabled else { return }
        timer?.invalidate()
        timer = nil
        gesture = OptionGesture()
        lastChange = nil
        lastFlags = nil
        guard enabled else { return }
        poll()
        let timer = Timer(timeInterval: 0.032, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = 0.006
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
    private func poll() {
        let source = CGEventSourceStateID.combinedSessionState
        let change = CGEventSource.counterForEventType(source, eventType: .flagsChanged)
        let flags = CGEventSource.flagsState(source)
        guard lastFlags != flags || lastChange != change else { return }
        if let lastChange, change &- lastChange > 1 { gesture = OptionGesture() }
        lastChange = change
        lastFlags = flags
        let count =
            CGEventSource.counterForEventType(source, eventType: .keyDown)
            &+ CGEventSource.counterForEventType(source, eventType: .leftMouseDown)
            &+ CGEventSource.counterForEventType(source, eventType: .rightMouseDown)
        let other = !flags.intersection([.maskCommand, .maskControl, .maskShift, .maskSecondaryFn]).isEmpty
        if gesture.sample(
            option: flags.contains(.maskAlternate), other: other, inputCount: count,
            at: ProcessInfo.processInfo.systemUptime)
        {
            tapped?()
        }
    }
}

enum DokiPhrase {
    /// A nil result means there has been no wake-up. An empty string means
    /// the phrase was heard but the user hasn't finished their request yet.
    private static let phrase = try? NSRegularExpression(
        pattern: #"(?i)(?<![\p{L}\p{N}])hey[\s,!.:-]+(?:doki|dokı|dokİ|dokey|dokki|dockey)(?![\p{L}\p{N}])"#)
    static func command(_ words: String) -> String? {
        let all = NSRange(words.startIndex..., in: words)
        guard let match = phrase?.matches(in: words, range: all).last,
            let range = Range(match.range, in: words)
        else { return nil }
        return String(words[range.upperBound...]).trimmingCharacters(
            in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
    }
    static func cleaned(_ words: String) -> String {
        words.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct SpeechBoundary {
    var lastWord: TimeInterval?
    var lastSound: TimeInterval?
    var floor = 0.05
    mutating func sound(_ level: Double, at time: TimeInterval) {
        if level > max(0.155, floor * 1.65) { lastSound = time }
        floor = 0.965 * floor + 0.035 * min(0.5, level)
    }
    func finished(at now: TimeInterval) -> Bool {
        guard let lastWord, now - lastWord >= 1.25 else { return false }
        return now - (lastSound ?? lastWord) >= 0.85 || now - lastWord >= 3.5
    }
}
