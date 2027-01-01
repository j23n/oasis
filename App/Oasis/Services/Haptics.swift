import CoreHaptics
import UIKit
import os

/// What a pause feels like with closed eyes.
@MainActor
enum Haptics {
    private static var engine: CHHapticEngine?
    private static var player: CHHapticPatternPlayer?
    private static let log = Logger(subsystem: "com.j23n.oasis", category: "haptics")

    static func start() {
        stop()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func end() {
        stop()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func stop() {
        player = nil
        engine?.stop()
        engine = nil
    }

    /// A rising, sharper pattern breathes in. A longer, falling pattern breathes out.
    static func breath(isIn: Bool) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            fallback(isIn: isIn)
            return
        }
        do {
            if engine == nil { engine = try CHHapticEngine() }
            guard let engine else { return }
            // It may have gone to sleep since the last breath. Starting it twice does no harm.
            try engine.start()
            let duration = isIn ? 0.72 : 0.96
            let levels: [Float] = isIn ? [0.65, 0.85, 1.0] : [0.9, 0.65, 0.4]
            let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: levels[0])
            let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: isIn ? 0.55 : 0.25)
            let event = CHHapticEvent(
                eventType: .hapticContinuous, parameters: [intensity, sharpness], relativeTime: 0, duration: duration)
            let changes = levels.indices.map {
                CHHapticDynamicParameter(
                    parameterID: .hapticIntensityControl, value: levels[$0], relativeTime: duration * Double($0) / 2)
            }
            let patternPlayer = try engine.makePlayer(with: CHHapticPattern(events: [event], parameters: changes))
            player = patternPlayer
            try patternPlayer.start(atTime: 0)
        } catch {
            engine = nil
            player = nil
            log.error("The breath pattern couldn't play.")
            fallback(isIn: isIn)
        }
    }

    private static func fallback(isIn: Bool) {
        UIImpactFeedbackGenerator(style: isIn ? .medium : .light).impactOccurred(intensity: isIn ? 0.9 : 0.6)
    }
}
