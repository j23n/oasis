import OasisCore
import SwiftUI
import WatchKit

/// A title in the size for a 46 mm watch. It is smaller on a smaller watch, and when there is little room.
struct WatchTitle: View {
    /// How much smaller than the 46 mm watch this one is.
    static let scale = min(1, max(0.8, WKInterfaceDevice.current().screenBounds.width / 208))

    let text: String
    let size: CGFloat

    init(_ text: String, size: CGFloat) {
        self.text = text
        self.size = size * Self.scale
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            Title(text, size: size)
            Title(text, size: size * 0.85)
            Title(text, size: size * 0.7)
        }
        .layoutPriority(1)
    }
}

/// The one filled button of a screen.
struct WatchButton: View {
    enum Look { case filled, quiet, glass }

    let title: String
    var icon: String?
    var look = Look.filled
    /// On dark screens.
    var isCalm = false
    let action: () -> Void

    var body: some View {
        Button(action: action) { WatchButtonLabel(title: title, icon: icon, look: look, isCalm: isCalm) }.buttonStyle(.plain)
    }
}

/// How a `WatchButton` looks, also for what the system opens, such as dictation.
struct WatchButtonLabel: View {
    let title: String
    var icon: String?
    var look = WatchButton.Look.filled
    var isCalm = false

    var body: some View {
        HStack(spacing: 7) {
            if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
            Text(title).font(.plain(17, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(paper, in: Capsule(style: .circular))
        .contentShape(.capsule)
    }

    private var ink: Color {
        switch look {
        case .filled: isCalm ? .forest : .cream
        case .quiet: .forest
        case .glass: .cream
        }
    }

    private var paper: Color {
        switch look {
        case .filled: isCalm ? .blush : .forest
        case .quiet: Color(0xE4E6D9)
        case .glass: .forest.opacity(0.35)
        }
    }
}

/// A round button with an icon.
struct WatchRound: View {
    enum Look { case glass, lit, quiet, card, filled }

    let icon: String
    let label: String
    let look: Look
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: size * 0.4, weight: .medium))
                .foregroundStyle(ink)
                .frame(width: size, height: size)
                .background(paper, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var ink: Color {
        switch look {
        case .glass, .filled: .cream
        case .lit, .quiet: .forest
        case .card: .sageDeep
        }
    }

    private var paper: Color {
        switch look {
        case .glass: .white.opacity(0.16)
        case .lit: .blush
        case .quiet: Color(0xE4E6D9)
        case .card: .white
        case .filled: .forest
        }
    }
}

extension View {
    /// The system's clock is white, which can't be read on paper. Only a navigation stack can change it.
    func clock(isOnDark: Bool) -> some View { toolbarColorScheme(isOnDark ? .dark : .light, for: .navigationBar) }

    /// The words start under the clock, and the buttons sit in the round corners.
    func watchMargins() -> some View {
        padding(.horizontal, 9).padding(.bottom, 9).ignoresSafeArea(.container, edges: .bottom)
    }
}

/// The tree of one pause, large, with its sky.
struct WatchScene: View {
    let time: TimeOfDay
    let visits: Int
    /// Where the tree and the sun are, as a part of the width.
    var place: CGFloat = 0.72
    /// A button at the bottom covers the water.
    var showsWater = false

    var body: some View {
        GeometryReader { space in
            let theme = Theme(time), width = space.size.width, side = width / 208, ground: CGFloat = 60
            let room = space.size.height - ground, height = room * 0.58
            let scale = min(visits > 0 ? 0.62 : 1.1, height / time.tree.height(visits: visits))
            Landscape(
                theme: theme, x: width * (theme.isMoon ? 0.42 : place), height: room * (theme.isMoon ? 0.18 : 0.4),
                radius: (theme.isMoon ? 14 : 31) * side, ground: ground, showsWater: showsWater
            ) {
                TreeView(tree: time.tree, visits: visits, scale: scale, theme: theme).offset(x: width * (place - 0.5))
            }
        }
        .ignoresSafeArea()
    }
}
