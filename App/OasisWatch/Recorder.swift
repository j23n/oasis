import AVFoundation
import Observation
import os

/// Records what someone says for the journal.
@Observable
final class Recorder {
    enum State { case ready, recording, denied }

    /// The longest recording.
    static let limit: TimeInterval = 10 * 60

    private(set) var state = State.ready
    private(set) var seconds: TimeInterval = 0
    /// How loud the last moments were, each from 0 to 1.
    private(set) var levels: [Double] = Array(repeating: 0, count: 19)

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private let isDemo: Bool
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "recorder")

    init(isDemo: Bool = false) { self.isDemo = isDemo }

    func start() async {
        guard state != .recording else { return }
        if isDemo {
            state = .recording
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .denied
            return
        }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record)
            try audio.setActive(true)
            // Clear speech, in about a quarter of a megabyte a minute.
            let recorder = try AVAudioRecorder(
                url: .temporaryDirectory.appending(path: "\(UUID().uuidString).m4a"),
                settings: [
                    AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 24_000, AVNumberOfChannelsKey: 1,
                    AVEncoderBitRateKey: 32_000,
                ])
            recorder.isMeteringEnabled = true
            guard recorder.record(forDuration: Self.limit) else { throw CocoaError(.fileWriteUnknown) }
            self.recorder = recorder
            seconds = 0
            state = .recording
        } catch {
            log.error("The recording can't start.")
            drop()
        }
    }

    /// Called a few times a second.
    func look() {
        guard let recorder, recorder.isRecording else { return }
        seconds = recorder.currentTime
        recorder.updateMeters()
        levels.removeFirst()
        levels.append(Double(max(0, min(1, (recorder.averagePower(forChannel: 0) + 50) / 50))))
    }

    /// Ends the recording, and hands over its file.
    func finish() -> (sound: URL, seconds: Int)? {
        guard let recorder else {
            state = .ready
            return nil
        }
        look()
        let length = seconds
        recorder.stop()
        close()
        // A tap by mistake.
        guard length >= 1 else {
            try? FileManager.default.removeItem(at: recorder.url)
            return nil
        }
        return (recorder.url, Int(length.rounded()))
    }

    func drop() {
        guard state == .recording || recorder != nil else {
            state = .ready
            return
        }
        recorder?.stop()
        if let url = recorder?.url { try? FileManager.default.removeItem(at: url) }
        close()
    }

    private func close() {
        recorder = nil
        seconds = 0
        levels = levels.map { _ in 0 }
        state = .ready
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
