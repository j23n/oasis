import AVFoundation
import OasisCore
import Speech

/// Writes out what was said. It happens on the iPhone. iOS may fetch the model for a language first.
enum Transcriber {
    enum Problem: Error { case noFile, unknownLanguage }

    static func words(in url: URL?) async throws -> String {
        guard let url else { throw Problem.noFile }
        // The app is in English, so `Locale.current` doesn't say what someone speaks.
        let language = Locale(identifier: Locale.preferredLanguages.first ?? "en-US")
        if SpeechTranscriber.isAvailable, let locale = await SpeechTranscriber.supportedLocale(equivalentTo: language) {
            let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
            try await prepare(transcriber)
            async let words = transcriber.results.reduce("") { $0 + String($1.text.characters) }
            try await read(url, with: transcriber)
            return try await words
        }
        // Older iPhones only have the one that the keyboard uses.
        guard let locale = await DictationTranscriber.supportedLocale(equivalentTo: language) else { throw Problem.unknownLanguage }
        let transcriber = DictationTranscriber(locale: locale, preset: .longDictation)
        try await prepare(transcriber)
        async let words = transcriber.results.reduce("") { $0 + String($1.text.characters) }
        try await read(url, with: transcriber)
        return try await words
    }

    private static func prepare(_ module: any SpeechModule) async throws {
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
            try await request.downloadAndInstall()
        }
    }

    private static func read(_ url: URL, with module: any SpeechModule) async throws {
        let analyzer = SpeechAnalyzer(modules: [module])
        do {
            if let end = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: url)) {
                try await analyzer.finalizeAndFinish(through: end)
            } else {
                await analyzer.cancelAndFinishNow()
            }
        } catch {
            // Without this the results would never end.
            await analyzer.cancelAndFinishNow()
            throw error
        }
    }
}
