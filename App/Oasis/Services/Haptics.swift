import UIKit

/// What a pause feels like with closed eyes.
enum Haptics {
    static func start() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func end() { UINotificationFeedbackGenerator().notificationOccurred(.success) }

    /// A breath in is a little stronger than one out.
    static func breath(isIn: Bool) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: isIn ? 0.9 : 0.55)
    }
}
