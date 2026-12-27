import AVFoundation
import OasisCore
import os

/// Plays the stream, the rain and the bell, and reads aloud with a voice from the phone.
final class SoundPlayer {
    private var loop: AVAudioPlayer?
    private var bell: AVAudioPlayer?
    private var playing: Ambience = .silent
    private let speech = AVSpeechSynthesizer()
    private let isSilent: Bool
    private let log = Logger(subsystem: "com.j23n.oasis", category: "sound")

    init(isSilent: Bool = false) { self.isSilent = isSilent }

    var isPlaying: Bool { loop?.isPlaying ?? false }

    /// Other sounds, such as someone's own music, go on.
    private func open() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, options: .mixWithOthers)
            try session.setActive(true)
        } catch {
            log.error("The sound can't start.")
        }
    }

    private func player(_ name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return nil }
        return try? AVAudioPlayer(contentsOf: url)
    }

    func play(_ ambience: Ambience) {
        guard !isSilent else { return }
        if ambience == playing, isPlaying { return }
        loop?.stop()
        loop = nil
        playing = ambience
        guard ambience != .silent else { return }
        open()
        loop = player(ambience.rawValue)
        loop?.numberOfLoops = -1
        loop?.volume = 0
        loop?.play()
        loop?.setVolume(0.6, fadeDuration: 2)
    }

    func fadeOut() {
        guard let old = loop else { return }
        loop = nil
        playing = .silent
        old.setVolume(0, fadeDuration: 2)
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            old.stop()
        }
    }

    func ring() {
        guard !isSilent else { return }
        open()
        bell = player("bell")
        bell?.play()
    }

    /// Reads slowly, in the best voice that the phone has.
    func say(_ text: String) {
        guard !isSilent else { return }
        open()
        speech.stopSpeaking(at: .word)
        // A voice may spell the name out when it is in capitals.
        let utterance = AVSpeechUtterance(string: text.replacingOccurrences(of: "LORD", with: "Lord"))
        utterance.voice = Self.voice
        utterance.rate = 0.42
        utterance.pitchMultiplier = 0.95
        utterance.volume = 0.9
        utterance.preUtteranceDelay = 0.3
        speech.speak(utterance)
    }

    func stopTalking() { speech.stopSpeaking(at: .word) }

    func stop() {
        stopTalking()
        fadeOut()
    }

    static var voice: AVSpeechSynthesisVoice? {
        let region = AVSpeechSynthesisVoice.currentLanguageCode()
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.hasPrefix("en") && !$0.voiceTraits.contains(.isNoveltyVoice)
        }
        return voices.max { a, b in
            (a.quality.rawValue, a.language == region ? 1 : 0) < (b.quality.rawValue, b.language == region ? 1 : 0)
        } ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    /// The person can download a better voice in iOS's settings.
    static var hasGoodVoice: Bool { (voice?.quality ?? .default) != .default }
}
