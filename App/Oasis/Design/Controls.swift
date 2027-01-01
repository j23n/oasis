import SwiftUI

/// The one filled button of a screen.
struct MainButton: View {
    let title: String
    /// On the dark screens of the calm steps.
    var isCalm = false
    var fills = true
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.plain(17, .semibold))
                .foregroundStyle(!isEnabled ? Color.soft : isCalm ? .forest : .cream)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .frame(maxWidth: fills ? .infinity : nil, minHeight: 54)
                .background(!isEnabled ? Color.tint : isCalm ? .blush : .forest, in: Capsule(style: .circular))
                .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
    }
}

/// The other choice next to the filled button, or the only one on a page that can wait.
struct SoftButton: View {
    let title: String
    var isCalm = false
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.plain(16, .semibold))
                .lineLimit(textSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
                .foregroundStyle(isCalm ? Color.cream : .forest)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 54)
                // Darker than the green behind it, which is too light at the bottom of the screen for glass.
                .background(isCalm ? Color.forest.opacity(0.35) : .tint, in: Capsule(style: .circular))
                .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
    }
}

/// Words that do something.
struct LinkButton: View {
    let title: String
    var color = Color.sageDeep
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.plain(15, .semibold))
                .foregroundStyle(isEnabled ? color : .soft.opacity(0.6))
                .frame(minWidth: Theme.touch, minHeight: Theme.touch)
                .contentShape(.rect)
        }
        .buttonStyle(Pressed())
    }
}

/// A round button with an icon.
struct RoundButton: View {
    enum Look { case raised, flat, glass, lit }

    let icon: String
    let label: String
    var look = Look.raised
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17))
                .foregroundStyle(color)
                .frame(width: Theme.touch, height: Theme.touch)
                .background(fill, in: .circle)
                .shadow(color: .shade.opacity(look == .raised ? 0.1 : 0), radius: 7, y: 4)
                .contentShape(.circle)
        }
        .buttonStyle(Pressed())
        .accessibilityLabel(label)
    }

    private var fill: Color {
        switch look {
        case .raised: .white
        case .flat: .cream
        case .glass: .white.opacity(0.14)
        case .lit: .blush
        }
    }

    private var color: Color {
        switch look {
        case .raised, .flat: .soft
        case .glass: .cream
        case .lit: .forest
        }
    }
}

/// An icon to tap, without a background.
struct IconButton: View {
    let icon: String
    let label: String
    var size: CGFloat = 17
    let action: () -> Void

    var body: some View {
        Button(action: action) { Icon(name: icon, size: size) }
            .buttonStyle(Pressed())
            .accessibilityLabel(label)
    }
}

struct Icon: View {
    let name: String
    var size: CGFloat = 17

    var body: some View {
        Image(systemName: name)
            .font(.system(size: size))
            .frame(width: Theme.touch, height: Theme.touch)
            .contentShape(.rect)
    }
}

/// An icon on a tinted square, in front of a row.
struct Tile: View {
    let icon: String
    var color = Color.sageDeep
    var side: CGFloat = 36

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: side * 0.46))
            .foregroundStyle(color)
            .frame(width: side, height: side)
            .background(color.opacity(0.12), in: .rect(cornerRadius: side * 0.36))
            .accessibilityHidden(true)
    }
}

/// A white card with an icon and two lines, which opens something.
struct CardRow: View {
    let icon: String
    let title: String
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Tile(icon: icon, color: .goldText, side: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.plain(17, .semibold)).foregroundStyle(Color.forest)
                    Text(text).font(.plain(14)).foregroundStyle(Color.soft)
                }
                .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft)
            }
            .padding(14)
            .contentShape(.rect)
            .card()
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// One of a few choices below each other, of which one is on.
struct ChoiceCard: View {
    let title: String
    let text: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isOn ? Color.sageDeep : .soft)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.plain(17, .semibold)).foregroundStyle(Color.forest)
                    Text(text).font(.plain(15)).foregroundStyle(Color.soft)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(16)
            .contentShape(.rect)
            .card()
            .overlay { if isOn { RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(Color.sageDeep, lineWidth: 1.5) } }
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

/// One of a few choices, on one bar.
struct Segments<Value: Hashable & Identifiable>: View {
    let label: String
    let values: [Value]
    let title: (Value) -> String
    /// The chosen one is dark instead of white.
    var isDark = false
    @Binding var choice: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(values) { value in
                let isOn = value == choice
                Button { choice = value } label: {
                    Text(title(value))
                        .font(.plain(15, .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(isOn && isDark ? Color.white : .forest)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: Theme.touch)
                        .background { if isOn { Capsule(style: .circular).fill(isDark ? Color.sageDeep : .white) } }
                        .contentShape(.capsule)
                }
                .buttonStyle(Pressed())
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityShowsLargeContentViewer { Text(title(value)) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(5)
        .background(Color.tint, in: Capsule(style: .circular))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// A word that can be on or off.
struct Pill: View {
    let title: String
    var icon: String?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon { Image(systemName: icon).font(.system(size: 15)) }
                Text(title).font(.plain(16, .medium))
            }
            .foregroundStyle(isOn ? Color.white : .ink)
            .padding(.horizontal, 16)
            .frame(minHeight: Theme.touch)
            .background(isOn ? Color.sageDeep : .white, in: Capsule(style: .circular))
            .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A practice to tap, with its icon.
struct PracticePill: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 15))
                Text(title).font(.plain(15, .medium))
            }
            .foregroundStyle(color)
            .padding(.leading, 13)
            .padding(.trailing, 16)
            .frame(minHeight: Theme.touch)
            .background(.white, in: Capsule(style: .circular))
            .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
    }
}

/// A small label with a tinted background, such as an entry's mood.
struct Tag: View {
    let title: String
    var icon: String?
    var isMood = false

    var body: some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon).font(.system(size: 13)) }
            Text(title).font(.plain(14, .medium))
        }
        .foregroundStyle(isMood ? Color(0x6A4A2F) : .sageDeep)
        .padding(.horizontal, 12)
        .frame(minHeight: 28)
        .background(isMood ? Color(0xF1E6D6) : .tint, in: Capsule(style: .circular))
    }
}

struct Pressed: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.55 : 1)
    }
}

struct Rule: View {
    var body: some View {
        Color.rule.frame(height: 1).accessibilityHidden(true)
    }
}

/// A small heading above a list.
struct SmallHeading: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.plain(15, .semibold)).foregroundStyle(Color.forest).accessibilityAddTraits(.isHeader)
    }
}

struct Explanation: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.plain(16)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
    }
}

/// Room to write. It scrolls with the words.
struct Editor: View {
    let label: String
    var placeholder = "Write here"
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        TextEditor(text: $text)
            .font(.reading(21))
            .lineSpacing(7)
            .scrollContentBackground(.hidden)
            .focused(isFocused)
            .accessibilityLabel(label)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.reading(21))
                        .foregroundStyle(Color(0x6B6552))
                        .padding(.leading, 5)
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, -5)
    }
}

/// Puts views next to each other and starts a new line when one doesn't fit.
nonisolated struct Flow: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let places = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(
            width: places.map(\.maxX).max() ?? 0,
            height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, place) in zip(subviews, arrange(subviews, width: bounds.width)) {
            view.place(
                at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY), proposal: ProposedViewSize(place.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var places: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for view in subviews {
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width {
                x = 0
                y += line + lineSpacing
                line = 0
            }
            places.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            line = max(line, size.height)
        }
        return places
    }
}

extension Color {
    fileprivate static let shade = Color(0x3E4F41)
}

extension View {
    /// A white card with a soft shadow.
    func card(_ corner: CGFloat = Theme.corner) -> some View {
        background {
            RoundedRectangle(cornerRadius: corner).fill(.white).shadow(color: .shade.opacity(0.08), radius: 15, y: 10)
        }
    }

    /// The paper under everything. A dark look isn't designed yet, so sheets stay light as well.
    func page() -> some View {
        foregroundStyle(Color.ink)
            .tint(.sageDeep)
            .background {
                LinearGradient(colors: [.cream, Color(0xF3EFE4), .sand], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            }
    }
}
