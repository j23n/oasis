import AVFoundation
import OasisCore
import Observation
import UIKit
import os

/// Records what someone says for the journal. Without a folder it only pretends, for made-up data.
@Observable
final class VoiceRecorder {
    private(set) var isRecording = false
    private(set) var seconds = 0.0
    /// How loud the last moments were, from 0 to 1. The newest is at the end.
    private(set) var levels = VoiceRecorder.quiet
    /// The person doesn't let Oasis use the microphone.
    var isDenied = false
    /// The recording couldn't start or couldn't be kept.
    var hasFailed = false

    static let bars = 30
    private static let quiet = [Float](repeating: 0, count: bars)

    @ObservationIgnored private let folder: RecordingFolder?
    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var keep: ((Recording) -> Void)?
    @ObservationIgnored private var listening: Task<Void, Never>?
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "recordings")

    init(folder: RecordingFolder?) { self.folder = folder }

    /// Asks for the microphone the first time. `keep` gets the recording when it stops.
    func start(_ keep: @escaping (Recording) -> Void) async {
        guard self.keep == nil else { return }
        self.keep = keep
        guard folder != nil else { return listen() }
        let isAllowed = await AVAudioApplication.requestRecordPermission()
        // The person may have left the page while iOS asked.
        guard self.keep != nil else { return }
        guard isAllowed else {
            self.keep = nil
            isDenied = true
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 24_000, AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ])
            recorder.isMeteringEnabled = true
            guard recorder.record() else { throw CocoaError(.fileWriteUnknown) }
            // It can still be written to when the phone locks, and not be opened again.
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: url.path)
            self.recorder = recorder
            listen()
        } catch {
            log.error("The recording can't start: \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
            self.keep = nil
            hasFailed = true
            close()
        }
    }

    private func listen() {
        isRecording = true
        seconds = 0
        levels = Self.quiet
        UIApplication.shared.isIdleTimerDisabled = true
        let start = ContinuousClock.now
        listening = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                guard let recorder else {
                    seconds = (ContinuousClock.now - start) / .seconds(1)
                    levels = levels.dropFirst() + [Float(0.5 + 0.4 * sin(seconds * 5))]
                    continue
                }
                // A call stops the recorder. What was said before it is kept.
                guard recorder.isRecording else { return stop() }
                recorder.updateMeters()
                seconds = recorder.currentTime
                levels = levels.dropFirst() + [max(0, min(1, (recorder.averagePower(forChannel: 0) + 50) / 45))]
            }
        }
    }

    /// Ends the recording and keeps it. Does nothing when there is none.
    func stop() {
        let keep = keep, source = recorder?.url, seconds = seconds
        guard isRecording, seconds >= 0.5 else { return discard() }
        recorder?.stop()
        close()
        let recording = Recording(file: source?.lastPathComponent ?? "demo.m4a", seconds: max(1, Int(seconds.rounded())))
        do {
            if let source, let folder { try folder.adopt(source, as: recording) }
            keep?(recording)
        } catch {
            log.error("The recording can't be kept: \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
            hasFailed = true
        }
    }

    /// Ends the recording and throws it away.
    func discard() {
        let recorder = recorder
        recorder?.stop()
        close()
        recorder?.deleteRecording()
    }

    private func close() {
        let wasOpen = recorder != nil
        listening?.cancel()
        listening = nil
        recorder = nil
        keep = nil
        guard isRecording || wasOpen else { return }
        isRecording = false
        UIApplication.shared.isIdleTimerDisabled = false
        // Someone's own music goes on.
        if wasOpen { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }
}
