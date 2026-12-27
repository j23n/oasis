import OasisCore
import SwiftUI

/// The sun, or the moon at night.
nonisolated struct SunShape: Shape {
    let isMoon: Bool

    func path(in rect: CGRect) -> Path {
        let disc = Path(ellipseIn: rect)
        guard isMoon else { return disc }
        // A crescent that is open to the upper right.
        let bite = rect.offsetBy(dx: rect.width * 0.2, dy: -rect.height * 0.107)
        return disc.subtracting(Path(ellipseIn: bite))
    }
}

/// Five short lines of light on the water.
nonisolated struct Ripples: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, line) in [(-58.0, 58.0), (-44, 56), (-50, 26), (-38, 38), (-18, 12)].enumerated() {
            path.addRect(CGRect(
                x: rect.midX + line.0, y: rect.minY + 6 + Double(index) * 8, width: line.1 - line.0, height: 1.5))
        }
        return path
    }
}

/// One tree. It stands in the middle of the bottom edge.
struct TreeView: View {
    let tree: Tree
    let visits: Int
    let scale: CGFloat
    let theme: Theme

    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height)
            context.scaleBy(x: scale, y: scale)
            for layer in tree.layers(visits: visits) {
                let path = Path(layer.segments), color = GraphicsContext.Shading.color(theme.color(layer.tone))
                if let width = layer.lineWidth {
                    context.stroke(path, with: color, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                } else {
                    context.fill(path, with: color)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

nonisolated extension Path {
    init(_ segments: [Segment]) {
        self.init()
        func at(_ point: OasisCore.Point) -> CGPoint { CGPoint(x: point.x, y: point.y) }
        for segment in segments {
            switch segment {
            case .move(let point): move(to: at(point))
            case .line(let point): addLine(to: at(point))
            case .quad(let point, let control): addQuadCurve(to: at(point), control: at(control))
            case .curve(let point, let first, let second): addCurve(to: at(point), control1: at(first), control2: at(second))
            case .close: closeSubpath()
            }
        }
    }
}

/// The sun over the water: the sky, the horizon and the light under it. `height` is how high the
/// sun's middle is, from the horizon.
struct Sky<Trees: View>: View {
    @Environment(\.theme) private var theme
    let x: CGFloat
    let height: CGFloat
    let radius: CGFloat
    var isMoon = false
    var water: CGFloat = 48
    var animation: Animation?
    @ViewBuilder var trees: Trees

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                SunShape(isMoon: isMoon)
                    .fill(theme.sun)
                    .frame(width: radius * 2, height: radius * 2)
                    .offset(x: x - radius, y: radius - height)
                    .animation(animation, value: x)
                    .animation(animation, value: height)
                trees
            }
            .clipShape(AboveHorizon())
            Rule(isHorizon: true)
            Ripples()
                .fill(theme.sun)
                .frame(width: 130, height: water)
                .offset(x: x - 65)
                .animation(animation, value: x)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityHidden(true)
    }
}

/// Hides only what is under the horizon, so that a tall tree or the sun can reach up into the text.
private nonisolated struct AboveHorizon: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY - 1000, width: rect.width, height: rect.height + 1000))
    }
}

/// The four trees at the edge of the water.
struct OasisScene: View {
    static let columns: [CGFloat] = [70, 153, 237, 320]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let time: TimeOfDay
    let visits: [TimeOfDay: Int]

    var body: some View {
        GeometryReader { space in
            let theme = Theme(time), side = space.size.width / 390
            let scale = max(0.4, min(side, (space.size.height - 49) / 322))
            Sky(
                x: Self.columns[time.index] * side, height: theme.sunHeight * scale, radius: theme.sunRadius * scale,
                isMoon: theme.isMoon, animation: reduceMotion ? nil : .smooth(duration: 0.9)
            ) {
                ForEach(TimeOfDay.allCases) { time in
                    let count = visits[time] ?? 0, width = 170 * side
                    TreeView(tree: time.tree, visits: count, scale: scale * (count > 0 ? 0.92 : 1.25), theme: theme)
                        .frame(width: width)
                        .offset(x: Self.columns[time.index] * side - width / 2)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        visits.values.allSatisfy { $0 == 0 }
            ? "Your oasis on day one: four seedlings at the edge of the water"
            : "Your oasis: an almond tree, a palm, a pomegranate and a cedar at the edge of the water"
    }
}
