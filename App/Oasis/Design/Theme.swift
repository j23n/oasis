import OasisCore
import SwiftUI

/// Every color, font and distance. Cream paper, white cards and forest green stay the same all day.
/// The time of day only changes the sky over the oasis.
nonisolated struct Theme: Equatable {
    let sky: [Color]
    /// The sun or the moon.
    let sun: Color
    let fruit: Color
    let leaf: Color
    let lightLeaf: Color
    let sand: Color
    let water: Color
    let lightWater: Color
    /// The sun over the oasis, in the units of the mockup: its size, and how high it is.
    let sunRadius: Double
    let sunHeight: Double
    let isMoon: Bool

    init(_ time: TimeOfDay) {
        switch time {
        case .morning:
            (sky, sun, fruit) = ([Color(0xFDF6EA), Color(0xF8E0D0)], Color(0xEFA98F), Color(0xC9705A))
            (sunRadius, sunHeight) = (48, 25)
        case .midday:
            (sky, sun, fruit) = ([Color(0xFDFAF0), Color(0xF6EBCB)], Color(0xEFC45F), Color(0xB07A1E))
            (sunRadius, sunHeight) = (46, 107)
        case .evening:
            (sky, sun, fruit) = ([Color(0xFCF1E2), Color(0xF2CFB2)], Color(0xDE8A5E), Color(0xB4553A))
            (sunRadius, sunHeight) = (44, 35)
        case .night:
            (sky, sun, fruit) = ([.forest, Color(0x465A45)], Color(0xF2E6CF), Color(0xF0C98B))
            (sunRadius, sunHeight) = (22, 134)
        }
        isMoon = time == .night
        leaf = isMoon ? Color(0x93AD83) : .sageDeep
        lightLeaf = isMoon ? Color(0xC0D0B0) : Color(0x86A074)
        sand = isMoon ? Color(0x56674C) : Color(0xE2D2AE)
        water = isMoon ? Color(0x7FA6A6) : Color(0x8FB6B2)
        lightWater = isMoon ? Color(0xA3C4C2) : Color(0xB4D4CF)
    }

    func color(_ tone: Tone) -> Color {
        switch tone {
        case .leaf: leaf
        case .lightLeaf: lightLeaf
        case .fruit: fruit
        case .blossom: sun
        }
    }

    static let margin: CGFloat = 16
    static let touch: CGFloat = 44
    static let corner: CGFloat = 24
}

nonisolated extension Color {
    init(_ hex: UInt32) {
        self.init(
            .sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let cream = Color(0xF8F4EC)
    static let sand = Color(0xEFE7D9)
    static let sage = Color(0x6E8560)
    static let sageDeep = Color(0x465A3C)
    static let forest = Color(0x2E3D2B)
    static let ink = Color(0x29271F)
    /// Text that matters less.
    static let soft = Color(0x5D5745)
    static let gold = Color(0x9A7434)
    /// The gold that is dark enough for text.
    static let goldText = Color(0x75561F)
    /// The sun of the calm steps, and the button there.
    static let blush = Color(0xEBDCCB)
    static let rule = Color(0x3B3A33).opacity(0.12)
    /// Behind a chosen thing.
    static let tint = Color(0x6E8560).opacity(0.17)
    /// Text on forest green that matters less.
    static let onForest = Color(0xD5DDCC)
}

/// The sun and the sky of a mood, from very unpleasant to very pleasant.
nonisolated enum MoodColor {
    static let suns = ([0x7C7F9A, 0x8C93A8, 0x9FAFAE, 0xB4C29E, 0xDFCB87, 0xEFC45F, 0xF0B254] as [UInt32]).map { Color($0) }
    static let skies = ([0xE4E5EA, 0xE8EAEB, 0xEDF0E9, 0xF3F3E6, 0xFAF3DE, 0xFCF1D3, 0xFDEBC8] as [UInt32]).map { Color($0) }
}

extension BookmarkColor {
    var color: Color {
        switch self {
        case .joy: Color(0xFBE3A0)
        case .peace: Color(0xCBE0DE)
        case .growth: Color(0xD5E2C6)
        case .love: Color(0xF5D3C6)
        }
    }
}

extension Practice {
    var icon: String {
        switch self {
        case .breathe: "wind"
        case .scripture: "book.closed"
        case .silence: "leaf"
        case .gratitude: "heart"
        case .journaling: "pencil.line"
        case .prayer: "hands.sparkles"
        case .learn: "circle.circle"
        case .guided: "waveform"
        }
    }

    var color: Color {
        switch self {
        case .breathe, .guided: Color(0x41625F)
        case .scripture: .goldText
        case .silence: Color(0x4A6340)
        case .gratitude: Color(0x864B40)
        case .journaling: Color(0x74502F)
        case .prayer: Color(0x844C3B)
        case .learn: .sageDeep
        }
    }
}

extension TimeOfDay {
    var icon: String {
        switch self {
        case .morning: "sunrise"
        case .midday: "sun.max"
        case .evening: "sunset"
        case .night: "moon"
        }
    }
}

extension DayFact.Kind {
    var icon: String {
        switch self {
        case .movement: "figure.walk"
        case .daylight: "sun.max"
        case .sleep: "moon"
        case .mood: "face.smiling"
        case .mindful: "leaf"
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

    init(_ text: String, size: CGFloat = 36) {
        self.text = text
        self.size = size
    }

    var body: some View {
        Text(text)
            .font(.display(size))
            .tracking(-0.015 * size)
            .lineSpacing(0.04 * size)
            .minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
