import OasisCore
import SwiftUI

/// The one filled button of a screen.
struct WatchButton: View {
    enum Look { case filled, quiet }

    let title: String
    var icon: String?
    var look = Look.filled
    /// On dark screens.
    var isCalm = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
                Text(title).font(.plain(17, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(look == .quiet || isCalm ? Color.forest : .cream)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(look == .quiet ? Color(0xE4E6D9) : isCalm ? .blush : .forest, in: Capsule(style: .circular))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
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

    var body: some View {
        GeometryReader { space in
            let theme = Theme(time), width = space.size.width, side = width / 208, ground = space.size.height * 0.24
            let room = space.size.height - ground, height = room * 0.58
            let scale = min(visits > 0 ? 0.62 : 1.1, height / time.tree.height(visits: visits))
            Landscape(
                theme: theme, x: width * (theme.isMoon ? 0.42 : place), height: room * (theme.isMoon ? 0.38 : 0.4),
                radius: (theme.isMoon ? 14 : 31) * side, ground: ground
            ) {
                TreeView(tree: time.tree, visits: visits, scale: scale, theme: theme).offset(x: width * (place - 0.5))
            }
        }
        .ignoresSafeArea()
    }
}
