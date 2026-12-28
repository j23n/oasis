import Foundation

/// The trees as shapes, so that they can be drawn at any size and any age. A tree stands on the
/// origin, and up is negative. A grown palm is about 300 points high.
public struct Point: Equatable, Sendable {
    public var x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

public enum Segment: Equatable, Sendable {
    case move(Point)
    case line(Point)
    case quad(Point, control: Point)
    case curve(Point, control1: Point, control2: Point)
    case close
}

/// What a shape is painted with. The app has a color for each, by the time of day.
public enum Tone: Sendable, CaseIterable { case leaf, lightLeaf, fruit, blossom }

public struct TreeLayer: Equatable, Sendable {
    public let segments: [Segment]
    public let tone: Tone
    /// None for a filled shape.
    public let lineWidth: Double?
}

public enum Growth {
    /// How many finished check-ins it takes until a tree is grown.
    public static let full = 60

    /// From 0, a young tree, to 1. The first visits show the most. None is a seedling.
    public static func age(visits: Int) -> Double? {
        visits <= 0 ? nil : 0.12 + 0.88 * min(1, (Double(visits - 1) / Double(full - 1)).squareRoot())
    }
}

extension Tree {
    public func layers(visits: Int) -> [TreeLayer] {
        guard let age = Growth.age(visits: visits) else { return seedling() }
        return switch self {
        case .almond: Self.almond(age)
        case .palm: Self.palm(age)
        case .pomegranate: Self.pomegranate(age)
        case .cedar: Self.cedar(age)
        }
    }

    /// How tall it is, in the same units as its layers.
    public func height(visits: Int) -> Double {
        layers(visits: visits).flatMap(\.segments).reduce(0) { top, segment in
            switch segment {
            case .move(let point), .line(let point), .quad(let point, _), .curve(let point, _, _): max(top, -point.y)
            case .close: top
            }
        }
    }

    private func seedling() -> [TreeLayer] {
        var stem = Pen(), right = Pen(), left = Pen()
        let height: Double = switch self { case .almond: 26; case .palm: 21; case .pomegranate: 24; case .cedar: 19 }
        stem.move(0, 0)
        stem.line(0, -height)
        right.sprout(at: Point(0, -height), size: 15)
        left.sprout(at: Point(0, -height), size: -12)
        return [stem.stroked(.leaf, 2.2), right.filled(.leaf), left.filled(.lightLeaf)]
    }

    private static func almond(_ t: Double) -> [TreeLayer] {
        let height = 62 + 128 * t, r = (18 + 30 * t) * 0.98, y = -height + r, w = 2 + 1.6 * t
        var trunk = Pen(), crown = Pen(), branches = Pen(), blossoms = Pen()
        trunk.box(from: Point(-w, 0), to: Point(w, y))
        crown.disc(0, y, r)
        branches.move(0, y + r)
        branches.line(0, y - r * 0.55)
        for (rise, reach) in [(0.5, 0.5), (0.12, 0.52), (-0.22, 0.36)] {
            branches.move(-r * reach, y + r * (rise - reach))
            branches.line(0, y + r * rise)
            branches.line(r * reach, y + r * (rise - reach))
        }
        if t > 0.3 {
            for (dx, dy) in [(-0.5, 0.0), (0.5, 0), (-0.52, -0.4), (0.52, -0.4), (-0.36, -0.58), (0.36, -0.58), (0, -0.6)] {
                blossoms.disc(dx * r, y + dy * r, 3.9)
            }
        }
        return [trunk.filled(.leaf), crown.filled(.lightLeaf), branches.stroked(.leaf, 1.8 + 0.6 * t), blossoms.filled(.blossom)]
    }

    private static func palm(_ t: Double) -> [TreeLayer] {
        let height = 34 + 220 * t, w = 3 + 2.5 * t, r = 17 + 15 * t, up = -Double.pi / 2
        let rings = max(2, Int((height / 17).rounded())), ring = height / Double(rings)
        var trunk = Pen(), outer = Pen(), inner = Pen(), middle = Pen(), sides = Pen(), dates = Pen()
        for index in 0..<rings {
            let base = -Double(index) * ring, top = base - ring + 2
            trunk.move(-w * 0.7, base)
            trunk.line(w * 0.7, base)
            trunk.line(w, top)
            trunk.line(-w, top)
            trunk.close()
        }
        for side in [-1.0, 1] {
            outer.frond(from: Point(0, -height), reach: side * r * 2.16)
            if t > 0.3 { inner.frond(from: Point(0, -height + 1), reach: side * r * 1.44) }
        }
        middle.lens(from: Point(0, -height), angle: up, length: r * 1.75, width: r * 0.2)
        for turn in [-32.0, 32] {
            sides.lens(from: Point(0, -height), angle: up + turn * .pi / 180, length: r * 1.7, width: r * 0.17)
        }
        if t > 0.5 {
            for (dx, dy) in [(-6.0, 9.0), (6, 9), (0, 17)] { dates.disc(dx, -height + dy, 4.6) }
        }
        return [
            trunk.filled(.leaf), outer.filled(.lightLeaf), inner.filled(.leaf), middle.filled(.leaf),
            sides.filled(.lightLeaf), dates.filled(.fruit),
        ]
    }

    private static func pomegranate(_ t: Double) -> [TreeLayer] {
        let height = 52 + 88 * t, r = (19 + 29 * t) * 0.98, y = -height + r, w = 2 + 1.8 * t
        var trunk = Pen(), dark = Pen(), light = Pen(), fruit = Pen()
        trunk.box(from: Point(-w, 0), to: Point(w, y))
        dark.halfDisc(0, y, r, side: -1)
        light.halfDisc(0, y, r, side: 1)
        if t > 0.3 {
            for (dx, dy) in [(-0.45, -0.35), (0.4, -0.45), (-0.42, 0.32), (0.46, 0.22), (0, -0.04)] {
                fruit.pomegranate(dx * r, y + dy * r, 5)
            }
        }
        return [trunk.filled(.leaf), dark.filled(.leaf), light.filled(.lightLeaf), fruit.filled(.fruit)]
    }

    private static func cedar(_ t: Double) -> [TreeLayer] {
        let height = 62 + 150 * t, reach = 21 + 27 * t, w = 2 + 1.8 * t
        // Where each level is: across, up, and how wide. A cedar of Lebanon is flat on top.
        let all = [(0.0, 0.97, 0.62), (-0.42, 0.8, 0.62), (0.46, 0.74, 0.6), (-0.3, 0.6, 0.7), (0.36, 0.53, 0.66), (-0.5, 0.42, 0.42)]
        let levels = all.prefix(2 + Int((4 * t).rounded())).reversed()
            .map { (x: $0.0 * reach, y: -height * $0.1, width: reach * $0.2) }
        var trunk = Pen(), arms = Pen(), cones = Pen(), pads: [TreeLayer] = []
        trunk.move(-w, 0)
        trunk.line(w, 0)
        trunk.line(1.2, -height * 0.95)
        trunk.line(-1.2, -height * 0.95)
        trunk.close()
        for (index, level) in levels.enumerated() {
            arms.move(0, min(-height * 0.22, level.y + height * 0.2))
            arms.quad(level.x, level.y, control: Point(level.x * 0.3, level.y + height * 0.06))
            var pad = Pen()
            pad.dome(level.x, level.y, level.width, level.width * 0.52)
            pads.append(pad.filled(index.isMultiple(of: 2) ? .leaf : .lightLeaf))
            if t > 0.3, index > 1 { cones.disc(level.x, level.y - level.width * 0.52 - 4, 3.4) }
        }
        return [trunk.filled(.leaf), arms.stroked(.leaf, 2)] + pads + [cones.filled(.fruit)]
    }
}

private struct Pen {
    /// How far a curve's control points are along its tangents to make a quarter of a circle.
    static let round = 0.5523
    var segments: [Segment] = []

    func filled(_ tone: Tone) -> TreeLayer { TreeLayer(segments: segments, tone: tone, lineWidth: nil) }
    func stroked(_ tone: Tone, _ width: Double) -> TreeLayer { TreeLayer(segments: segments, tone: tone, lineWidth: width) }

    mutating func move(_ x: Double, _ y: Double) { segments.append(.move(Point(x, y))) }
    mutating func line(_ x: Double, _ y: Double) { segments.append(.line(Point(x, y))) }
    mutating func quad(_ x: Double, _ y: Double, control: Point) { segments.append(.quad(Point(x, y), control: control)) }
    mutating func curve(_ x: Double, _ y: Double, _ a: Point, _ b: Point) {
        segments.append(.curve(Point(x, y), control1: a, control2: b))
    }
    mutating func close() { segments.append(.close) }

    mutating func box(from a: Point, to b: Point) {
        move(a.x, a.y)
        line(b.x, a.y)
        line(b.x, b.y)
        line(a.x, b.y)
        close()
    }

    /// The upper half of an ellipse on a flat base, from left to right.
    private mutating func arch(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) {
        let kx = rx * Self.round, ky = ry * Self.round
        curve(x, y - ry, Point(x - rx, y - ky), Point(x - kx, y - ry))
        curve(x + rx, y, Point(x + kx, y - ry), Point(x + rx, y - ky))
    }

    mutating func dome(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) {
        move(x - rx, y)
        arch(x, y, rx, ry)
        close()
    }

    mutating func disc(_ x: Double, _ y: Double, _ r: Double) {
        let k = r * Self.round
        move(x - r, y)
        arch(x, y, r, r)
        curve(x, y + r, Point(x + r, y + k), Point(x + k, y + r))
        curve(x - r, y, Point(x - k, y + r), Point(x - r, y + k))
        close()
    }

    /// The left or the right half of a circle.
    mutating func halfDisc(_ x: Double, _ y: Double, _ r: Double, side: Double) {
        let k = r * Self.round
        move(x, y - r)
        curve(x + side * r, y, Point(x + side * k, y - r), Point(x + side * r, y - k))
        curve(x, y + r, Point(x + side * r, y + k), Point(x + side * k, y + r))
        close()
    }

    /// A pointed leaf.
    mutating func lens(from start: Point, angle: Double, length: Double, width: Double) {
        let c = cos(angle), s = sin(angle)
        func at(_ u: Double, _ v: Double) -> Point { Point(start.x + u * c - v * s, start.y + u * s + v * c) }
        let end = at(length, 0)
        move(start.x, start.y)
        quad(end.x, end.y, control: at(length / 2, -width * 2))
        quad(start.x, start.y, control: at(length / 2, width * 2))
        close()
    }

    /// A palm's hanging leaf: a crescent from the trunk to `reach`, left when it is negative.
    mutating func frond(from start: Point, reach: Double) {
        let r = reach / 2, high = abs(r), low = abs(r) * 0.59, k = Self.round, x = start.x + r
        move(start.x, start.y)
        curve(x, start.y - high, Point(start.x, start.y - high * k), Point(x - r * k, start.y - high))
        curve(start.x + reach, start.y, Point(x + r * k, start.y - high), Point(start.x + reach, start.y - high * k))
        curve(x, start.y - low, Point(start.x + reach, start.y - low * k), Point(x + r * k, start.y - low))
        curve(start.x, start.y, Point(x - r * k, start.y - low), Point(start.x, start.y - low * k))
        close()
    }

    /// A seedling's leaf, between two quarter circles.
    mutating func sprout(at p: Point, size: Double) {
        let h = abs(size), k = Self.round
        move(p.x, p.y)
        curve(p.x + size, p.y - h, Point(p.x, p.y - h * k), Point(p.x + size * (1 - k), p.y - h))
        curve(p.x, p.y, Point(p.x + size, p.y - h * (1 - k)), Point(p.x + size * k, p.y))
        close()
    }

    mutating func pomegranate(_ x: Double, _ y: Double, _ r: Double) {
        disc(x, y, r)
        move(x - r * 0.5, y + r * 0.7)
        for (dx, dy) in [(-0.6, 1.6), (-0.15, 1.25), (0, 1.7), (0.15, 1.25), (0.6, 1.6), (0.5, 0.7)] {
            line(x + r * dx, y + r * dy)
        }
        close()
    }
}
