import OasisCore
import SwiftUI
import UIKit

extension Library {
    /// How large the Bible's words are.
    var bibleFontSize: CGFloat { [20, 25, 31][min(max(bibleTextSize, 0), 2)] }
}

/// A verse as it is set in print. SwiftUI's own text can't indent the rest of a long line of
/// poetry, so UIKit draws this one.
struct VerseText: UIViewRepresentable {
    @Environment(\.dynamicTypeSize) private var typeSize
    let verse: Verse
    let size: CGFloat
    let mark: BookmarkColor?
    let isPicked: Bool

    func makeUIView(context: Context) -> Page { Page() }

    func updateUIView(_ page: Page, context: Context) {
        page.text = text(UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize)))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Page, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return CGSize(width: width, height: uiView.height(width: width))
    }

    /// Draws every line. A UILabel leaves out the last one when it measures a little too low.
    final class Page: UIView {
        var text = NSAttributedString() { didSet { setNeedsDisplay() } }

        init() {
            super.init(frame: .zero)
            backgroundColor = .clear
            contentMode = .redraw
            isAccessibilityElement = false
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        func height(width: CGFloat) -> CGFloat {
            text.boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin, context: nil
            ).height.rounded(.up)
        }

        override func draw(_ rect: CGRect) {
            let room = CGRect(x: 0, y: 0, width: bounds.width, height: .greatestFiniteMagnitude)
            text.draw(with: room, options: .usesLineFragmentOrigin, context: nil)
        }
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
