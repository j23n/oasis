import OasisCore
import SwiftUI
import UIKit

/// A verse as it is set in print. SwiftUI's own text can't indent the rest of a long line of
/// poetry, so this is a label from UIKit.
struct VerseText: UIViewRepresentable {
    @Environment(\.dynamicTypeSize) private var typeSize
    let verse: Verse
    let size: CGFloat
    let mark: Highlight?
    let isPicked: Bool

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.isAccessibilityElement = false
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize))
        label.attributedText = text(traits)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: size.height.rounded(.up))
    }

    private func font(_ name: String, _ size: CGFloat, _ traits: UITraitCollection) -> UIFont {
        UIFontMetrics(forTextStyle: .body).scaledFont(
            for: UIFont(name: name, size: size) ?? .systemFont(ofSize: size), compatibleWith: traits)
    }

    private func text(_ traits: UITraitCollection) -> NSAttributedString {
        let reading = font("OasisText-Regular", size, traits), small = font("OasisSansMedium-Regular", 13, traits)
        let lines = verse.text.split(separator: "\n", omittingEmptySubsequences: false)
        let text = NSMutableAttributedString()
        for (index, line) in lines.enumerated() {
            let isIndented = line.hasPrefix("\t"), style = NSMutableParagraphStyle()
            style.lineSpacing = reading.pointSize * 0.32
            if lines.count > 1 {
                style.firstLineHeadIndent = isIndented ? reading.pointSize : 0
                style.headIndent = reading.pointSize * 2.4
            }
            var look: [NSAttributedString.Key: Any] = [.font: reading, .foregroundColor: UIColor(Color.ink), .paragraphStyle: style]
            if let mark { look[.backgroundColor] = UIColor(mark.color) }
            if index == 0, !verse.continues {
                var number = look
                number[.font] = small
                number[.baselineOffset] = reading.pointSize * 0.28
                text.append(NSAttributedString(string: "\(verse.number)\u{2009}", attributes: number))
            }
            if isPicked { look[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            text.append(NSAttributedString(string: String(isIndented ? line.dropFirst() : line), attributes: look))
            if index < lines.count - 1 { text.append(NSAttributedString(string: "\n", attributes: [.font: reading, .paragraphStyle: style])) }
        }
        return text
    }
}
