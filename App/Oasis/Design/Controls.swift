import SwiftUI

/// The one filled button of a screen.
struct PillButton: View {
    @Environment(\.theme) private var theme
    let title: String
    var fills = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.plain(17, .medium))
                .foregroundStyle(theme.onSun)
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .frame(maxWidth: fills ? .infinity : nil, minHeight: 56)
                .background(theme.sun, in: Capsule(style: .circular))
                .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
    }
}

/// A quieter button with an outline.
struct OutlineButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.plain(17, .medium))
                .padding(.horizontal, 24)
                .frame(minHeight: 48)
                .overlay { Capsule(style: .circular).strokeBorder(Color.ink) }
                .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
    }
}

/// Underlined words that do something.
struct LinkButton: View {
    let title: String
    var isOn = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.plain(17, isOn ? .medium : .regular))
                .padding(.vertical, 4)
                .overlay(alignment: .bottom) { if isOn { Color.ink.frame(height: 1) } }
                .frame(minWidth: Theme.touch, minHeight: Theme.touch)
                .contentShape(.rect)
        }
        .buttonStyle(Pressed())
    }
}

/// One of a few choices, with a line under the chosen one.
struct Choices<Value: Hashable & Identifiable>: View {
    let label: String
    let values: [Value]
    let title: (Value) -> String
    @Binding var choice: Value

    var body: some View {
        HStack(spacing: 20) {
            ForEach(values) { value in
                LinkButton(title: title(value), isOn: value == choice) { choice = value }
                    .accessibilityAddTraits(value == choice ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct IconButton: View {
    let icon: String
    let label: String
    var size: CGFloat = 19
    let action: () -> Void

    var body: some View {
        Button(action: action) { Icon(name: icon, size: size) }
            .buttonStyle(Pressed())
            .accessibilityLabel(label)
    }
}

struct Icon: View {
    let name: String
    var size: CGFloat = 19

    var body: some View {
        Image(systemName: name)
            .font(.system(size: size, weight: .light))
            .frame(width: Theme.touch, height: Theme.touch)
            .contentShape(.rect)
    }
}

struct Pressed: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.55 : 1)
    }
}

/// A thin line. The dark one is the horizon.
struct Rule: View {
    var isHorizon = false

    var body: some View {
        (isHorizon ? Color.ink : .rule).frame(height: 1).accessibilityHidden(true)
    }
}

/// A small heading above a list.
struct SmallHeading: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.plain(15, .medium)).accessibilityAddTraits(.isHeader)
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

/// Dark mode isn't designed yet, so sheets stay white as well.
extension View {
    func page() -> some View {
        foregroundStyle(Color.ink)
            .tint(.ink)
            .background(Color.white.ignoresSafeArea())
            .preferredColorScheme(.light)
    }
}
