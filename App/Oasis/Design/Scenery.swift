import OasisCore
import SwiftUI

/// The sun, or the moon at night.
nonisolated struct SunShape: Shape {
    let isMoon: Bool

    func path(in rect: CGRect) -> Path {
        let disc = Path(ellipseIn: rect)
        guard isMoon else { return disc }
        // A crescent that is open to the upper right.
        let bite = rect.offsetBy(dx: rect.width * 0.24, dy: -rect.height * 0.16)
        return disc.subtracting(Path(ellipseIn: bite))
    }
}

/// The sand at the edge of the water, which is a little higher on the left.
private nonisolated struct Dune: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let side = rect.width / 358
        path.move(to: CGPoint(x: 0, y: rect.minY + 8))
        path.addQuadCurve(to: CGPoint(x: 179 * side, y: rect.minY + 6), control: CGPoint(x: 90 * side, y: rect.minY - 4))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + 7), control: CGPoint(x: 268 * side, y: rect.minY + 16))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: 0, y: rect.maxY))
        path.closeSubpath()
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

/// Sky, sun, sand and water. `height` is how high the sun's middle is above the ground.
struct Landscape<Trees: View>: View {
    let theme: Theme
    let x: CGFloat
    let height: CGFloat
    let radius: CGFloat
    /// How much of it is ground.
    var ground: CGFloat = 32
    var showsWater = true
    @ViewBuilder var trees: Trees

    var body: some View {
        GeometryReader { space in
            let base = space.size.height - ground
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: theme.sky, startPoint: .top, endPoint: .bottom)
                SunShape(isMoon: theme.isMoon)
                    .fill(theme.sun)
                    .frame(width: radius * 2, height: radius * 2)
                    .offset(x: x - radius, y: base - height - radius)
                Dune()
                    .fill(theme.sand)
                    .frame(height: ground + 14)
                    .offset(y: base - 14)
                trees
                    .frame(width: space.size.width, height: base - 6)
                if showsWater { water(width: space.size.width).offset(y: base + ground * 0.28) }
            }
        }
        .accessibilityHidden(true)
    }

    private func water(width: CGFloat) -> some View {
        ZStack {
            Ellipse().fill(theme.water).frame(width: width * 0.58, height: ground * 0.6)
            Ellipse().fill(theme.lightWater).frame(width: width * 0.4, height: ground * 0.33).offset(x: -6, y: -1)
        }
        .frame(width: width)
    }
}

/// The four trees at the edge of the water.
struct OasisScene: View {
    static let columns: [CGFloat] = [47.5, 135, 222.5, 310]

    let time: TimeOfDay
    let visits: [TimeOfDay: Int]

    var body: some View {
        GeometryReader { space in
            let theme = Theme(time), side = space.size.width / 358, ground: CGFloat = 32
            // The palm at its tallest just fits.
            let scale = min(0.6 * side, (space.size.height - ground - 8) / 312), sun = space.size.height / 206
            // The sun and the moon stay whole in a lower picture.
            let height = min(theme.sunHeight * sun, space.size.height - ground - theme.sunRadius * sun - 6)
            Landscape(
                theme: theme, x: Self.columns[time.index] * side, height: height, radius: theme.sunRadius * sun, ground: ground
            ) {
                ZStack(alignment: .bottomLeading) {
                    ForEach(TimeOfDay.allCases) { time in
                        let count = visits[time] ?? 0, width = 170 * side
                        TreeView(tree: time.tree, visits: count, scale: scale * (count > 0 ? 1 : 1.9), theme: theme)
                            .frame(width: width)
                            .offset(x: Self.columns[time.index] * side - width / 2)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        visits.values.allSatisfy { $0 == 0 }
            ? "Your oasis on day one: four seedlings by the water"
            : "Your oasis: an almond tree, a palm, a pomegranate and a cedar by the water"
    }
}

/// The large sun of the calm steps, over a line of water. `height` is how high its middle is, in the
/// units of the mockup.
struct CalmSun: View {
    let height: Double
    var water: CGFloat = 70
    /// Written in the sun.
    var name = ""

    var body: some View {
        GeometryReader { space in
            let base = max(0, space.size.height - water), scale = max(0.35, min(1, base / 230)), radius = 90 * scale
            ZStack(alignment: .topLeading) {
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [Color.blush.opacity(0.34), Color.blush.opacity(0)], center: .center,
                            startRadius: 0, endRadius: radius * 1.6))
                        .frame(width: radius * 3.2, height: radius * 3.2)
                    Circle().fill(Color.blush).frame(width: radius * 2, height: radius * 2)
                    if !name.isEmpty { SunName(name: name, radius: radius) }
                }
                .position(x: space.size.width / 2, y: base - height * scale)
                .frame(width: space.size.width, height: base)
                .clipped()
                Color.cream.opacity(0.55).frame(height: 1).offset(y: base)
                Ripples()
                    .stroke(Color.blush.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .frame(width: 130, height: 36)
                    .offset(x: space.size.width / 2 - 65, y: base + 10)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A name that fits in the sun.
struct SunName: View {
    let name: String
    let radius: CGFloat
    var size: CGFloat = 46

    var body: some View {
        Text(name)
            .font(.display(size))
            .tracking(-0.015 * size)
            .lineLimit(name.contains(" ") ? 2 : 1)
            .minimumScaleFactor(0.3)
            .multilineTextAlignment(.center)
            .foregroundStyle(Color.forest)
            .frame(width: radius * 1.6, height: radius * 1.1)
    }
}

/// A golden sun over the water, for a prayer that was answered.
struct ThanksScene: View {
    let name: String

    var body: some View {
        GeometryReader { space in
            let theme = Theme(.midday), base = space.size.height * 0.78, radius = space.size.height * 0.3
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: theme.sky, startPoint: .top, endPoint: .bottom)
                ZStack {
                    Circle().fill(theme.sun.opacity(0.24)).frame(width: radius * 2.4, height: radius * 2.4)
                    Circle().fill(theme.sun).frame(width: radius * 2, height: radius * 2)
                    SunName(name: name, radius: radius)
                }
                .position(x: space.size.width / 2, y: base - radius * 0.78)
                theme.water.frame(height: space.size.height - base).offset(y: base)
                Ripples()
                    .stroke(.white.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .frame(width: 130, height: 36)
                    .offset(x: space.size.width / 2 - 65, y: base + 10)
            }
        }
        .clipShape(.rect(cornerRadius: Theme.corner))
        .accessibilityHidden(true)
    }
}

/// Four short lines of light on the water.
nonisolated struct Ripples: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, line) in [(-60.0, 60.0), (-45, 53), (-53, 21), (-29, 17)].enumerated() {
            path.move(to: CGPoint(x: rect.midX + line.0, y: rect.minY + Double(index) * 9))
            path.addLine(to: CGPoint(x: rect.midX + line.1, y: rect.minY + Double(index) * 9))
        }
        return path
    }
}
