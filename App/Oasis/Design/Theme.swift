import OasisCore
import SwiftUI

/// Every color, font and distance. The screen is white, and the time of day brings one color.
nonisolated struct Theme: Equatable {
    /// The sun or the moon, and the button.
    let sun: Color
    /// Text and icons on that color.
    let onSun: Color
    /// Fruit, and small marks on white.
    let accent: Color
    let leaf: Color
    let lightLeaf: Color
    /// The sun on the home screen, in the units of the mockup: its size, and how high it is.
    let sunRadius: Double
    let sunHeight: Double
    let isMoon: Bool

    init(_ time: TimeOfDay) {
        switch time {
        case .morning:
            (sun, onSun, accent) = (Color(0xFFA5A3), .ink, Color(0xE8716F))
            (sunRadius, sunHeight) = (84, 12)
        case .midday:
            (sun, onSun, accent) = (Color(0xFFC53D), .ink, Color(0xEB9500))
            (sunRadius, sunHeight) = (94, 210)
        case .evening:
            (sun, onSun, accent) = (Color(0xF0784F), .ink, Color(0xCE4A26))
            (sunRadius, sunHeight) = (74, 44)
        case .night:
            (sun, onSun, accent) = (Color(0x34508C), .white, Color(0x34508C))
            (sunRadius, sunHeight) = (42, 278)
        }
        isMoon = time == .night
        leaf = isMoon ? Color(0x1D4A52) : Color(0x1F5A4A)
        lightLeaf = isMoon ? Color(0x6C93A6) : Color(0x5B9A7F)
    }

    func color(_ tone: Tone) -> Color {
        switch tone {
        case .leaf: leaf
        case .lightLeaf: lightLeaf
        case .fruit: accent
        case .blossom: sun
        }
    }

    static let margin: CGFloat = 28
    static let touch: CGFloat = 44
}

private nonisolated struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme(.midday)
}

nonisolated extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

nonisolated extension Color {
    init(_ hex: UInt32) {
        self.init(
            .sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let ink = Color(0x17313A)
    static let rule = Color(0x17313A).opacity(0.22)
}

extension Highlight {
    var color: Color {
        switch self {
        case .joy: Color(0xFFE08F)
        case .peace: Color(0xC2E4F1)
        case .growth: Color(0xD0EBC4)
        case .love: Color(0xFFD0C5)
        }
    }
}

enum FontStyle { case regular, medium, semibold }

extension Font {
    /// Large words, such as a screen's title.
    static func display(_ size: CGFloat) -> Font { .custom("OasisDisplay-Regular", size: size, relativeTo: size > 36 ? .largeTitle : .title2) }
    /// Words to read, such as the Bible's.
    static func reading(_ size: CGFloat) -> Font { .custom("OasisText-Regular", size: size, relativeTo: .body) }
    /// Everything else.
    static func plain(_ size: CGFloat, _ style: FontStyle = .regular) -> Font {
        let name = switch style {
        case .regular: "OasisSans-Regular"
        case .medium: "OasisSansMedium-Regular"
        case .semibold: "OasisSansSemiBold-Regular"
        }
        return .custom(name, size: size, relativeTo: size < 16 ? .subheadline : .body)
    }
}

/// A screen's title or question.
struct Title: View {
    let text: String
    let size: CGFloat

    init(_ text: String, size: CGFloat = 44) {
        self.text = text
        self.size = size
    }

    var body: some View {
        Text(text)
            .font(.display(size))
            .tracking(-0.022 * size)
            .lineSpacing(0.04 * size)
            .minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
