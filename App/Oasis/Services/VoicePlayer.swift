import AVFoundation
import OasisCore
import Observation
import os

/// Plays the journal's recordings, one at a time. Without a folder it only pretends, for made-up data.
@Observable
final class VoicePlayer {
    /// The recording that plays or waits in the middle.
    private(set) var file: String?
    private(set) var isPlaying = false
    private(set) var seconds = 0.0

    @ObservationIgnored private let folder: RecordingFolder?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var playing: Task<Void, Never>?
    @ObservationIgnored private let log = Logger(subsystem: "com.j23n.oasis", category: "recordings")

    init(folder: RecordingFolder?) { self.folder = folder }

    func url(of recording: Recording) -> URL? { folder?.url(of: recording) }
    func canPlay(_ recording: Recording) -> Bool { folder?.exists(recording) ?? true }
    func isPlaying(_ recording: Recording) -> Bool { isPlaying && file == recording.file }

    /// How much of it was heard, from 0 to 1.
    func progress(of recording: Recording) -> Double {
        file == recording.file ? min(1, seconds / Double(max(1, recording.seconds))) : 0
    }

    /// The time it is at, or its length while it waits at the start.
    func time(of recording: Recording) -> String {
        file == recording.file && seconds > 0 ? Recording(file: "", seconds: Int(seconds)).length : recording.length
    }

    func toggle(_ recording: Recording) {
        if isPlaying(recording) { return pause() }
        if file != recording.file { stop() }
        if let folder, player == nil {
            do {
                player = try AVAudioPlayer(contentsOf: folder.url(of: recording))
            } catch {
                log.error("The recording can't be played: \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
                return
            }
        }
        if player != nil {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .spokenAudio)
            try? session.setActive(true)
            player?.play()
        }
        file = recording.file
        isPlaying = true
        follow(recording)
    }

    private func follow(_ recording: Recording) {
        playing?.cancel()
        playing = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                if let player {
                    // It goes back to the start at its end, and keeps its place when a call comes in.
                    seconds = player.currentTime
                    if player.isPlaying { continue }
                    if seconds > 0 { return pause() }
                } else {
                    seconds += 0.1
                    if seconds < Double(recording.seconds) { continue }
                }
                return stop()
            }
        }
    }

    private func pause() {
        playing?.cancel()
        player?.pause()
        isPlaying = false
    }

    func stop() {
        guard file != nil else { return }
        playing?.cancel()
        player?.stop()
        if player != nil { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        player = nil
        file = nil
        isPlaying = false
        seconds = 0
    }
}

/// How loud each part of a recording is, for its picture.
nonisolated enum Loudness {
    @concurrent static func bars(of url: URL, count: Int) async -> [Float]? {
        guard let file = try? AVAudioFile(forReading: url), file.length > 0 else { return nil }
        let size = AVAudioFrameCount(max(1, file.length / Int64(count)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: size) else { return nil }
        var bars: [Float] = []
        while bars.count < count, !Task.isCancelled, (try? file.read(into: buffer, frameCount: size)) != nil,
              buffer.frameLength > 0, let samples = buffer.floatChannelData?[0] {
            var sum: Float = 0
            for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
            bars.append((sum / Float(buffer.frameLength)).squareRoot())
        }
        guard let loudest = bars.max(), loudest > 0 else { return nil }
        return bars.map { $0 / loudest }
    }
}
