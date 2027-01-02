import AVFoundation
import AppKit
import Speech

/// Tests Turkish recognition with one fixed synthetic phrase, without a microphone,
/// a network fallback, or permission prompts. Does not execute the parsed action.
@MainActor final class DokiSelfTest {
    private var recognizer: SFSpeechRecognizer?
    private var index = 0
    private let samples = [
        "Hey Doki, yirmi beş dakika odak başlat.", "[[slnc 750]] Hey Doki yirmi beş dakika odak başlat.",
        "[[slnc 750]] Hey Doki, yirmi beş dakika odak başlat.",
    ]
    private var passed = 0
    private var task: SFSpeechRecognitionTask?
    private var folder: URL?
    private func finish(_ message: String, _ code: Int32) -> Never {
        if let folder { try? FileManager.default.removeItem(at: folder) }
        print(message)
        exit(code)
    }
    func run() {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized,
            let engine = SFSpeechRecognizer(locale: Locale(identifier: "tr-TR")),
            engine.supportsOnDeviceRecognition
        else {
            finish("Offline speech or permission unavailable", 2)
        }
        recognizer = engine
        DispatchQueue.main.asyncAfter(deadline: .now() + 40) { self.finish("Speech test timed out", 2) }
        testNext(engine)
    }
    private func testNext(_ engine: SFSpeechRecognizer) {
        guard index < samples.count else {
            finish("Wake and command · \(passed)/\(samples.count)", passed == samples.count ? 0 : 1)
        }
        let sample = samples[index]
        let cycle = index
        Task { [self] in
            do {
                let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(
                    at: path, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                folder = path
                let file = path.appendingPathComponent("test.aiff")
                _ = try await LocalUtility.output(
                    "/usr/bin/say",
                    ["-v", "Yelda", "-o", file.path, sample])
                let audio = try AVAudioFile(forReading: file)
                let request = DictationSession.recognitionStream(
                    format: audio.processingFormat, waitingForWake: true)
                engine.queue = .main
                task = engine.recognitionTask(with: request) { [weak self] response, error in
                    guard let self, self.index == cycle else { return }
                    if let response, response.isFinal {
                        let words = response.bestTranscription.formattedString
                        let config = Configuration(first: Space(name: "Test", symbol: "star", theme: .glass))
                        let result = DokiPhrase.command(words).flatMap {
                            VoiceCommand.parse($0, config: config)
                        }
                        print("Offline sample · " + words + " · " + String(describing: result))
                        if result == .focus(25) { self.passed += 1 }
                        self.index += 1
                        if let folder = self.folder { try? FileManager.default.removeItem(at: folder) }
                        self.folder = nil
                        DispatchQueue.main.async { self.testNext(engine) }
                        return
                    }
                    if let error { self.finish(error.localizedDescription, 2) }
                }
                while audio.framePosition < audio.length {
                    guard
                        let buffer = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 2048)
                    else { throw UtilityError.unavailable }
                    try audio.read(into: buffer)
                    if buffer.frameLength == 0 { break }
                    request.append(buffer)
                }
                request.endAudio()
            } catch { finish(error.localizedDescription, 2) }
        }
    }
}
