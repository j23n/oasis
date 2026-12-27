import SwiftUI
import UIKit

/// Room to write on ruled lines, which scroll with the words.
struct LinedEditor: UIViewRepresentable {
    @Binding var text: String
    let label: String
    var isFocused: Binding<Bool>?

    static let pitch: CGFloat = 40

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> LinedTextView {
        let view = LinedTextView()
        view.delegate = context.coordinator
        view.accessibilityLabel = label
        view.style()
        view.text = text
        return view
    }

    func updateUIView(_ view: LinedTextView, context: Context) {
        context.coordinator.editor = self
        view.style()
        if view.text != text { view.text = text }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var editor: LinedEditor

        init(_ editor: LinedEditor) { self.editor = editor }

        func textViewDidChange(_ view: UITextView) { editor.text = view.text }
        func textViewDidBeginEditing(_ view: UITextView) { editor.isFocused?.wrappedValue = true }
        func textViewDidEndEditing(_ view: UITextView) { editor.isFocused?.wrappedValue = false }
    }
}

final class LinedTextView: UITextView {
    private let lines = UIView()
    private var pitch: CGFloat = 0

    convenience init() {
        self.init(frame: .zero, textContainer: nil)
        backgroundColor = .clear
        textColor = UIColor(Color.ink)
        tintColor = UIColor(Color.ink)
        textContainerInset = .zero
        textContainer.lineFragmentPadding = 0
        keyboardDismissMode = .interactive
        alwaysBounceVertical = true
        lines.isUserInteractionEnabled = false
        insertSubview(lines, at: 0)
    }

    /// Sets the font and the lines for the text size that the person chose.
    func style() {
        let metrics = UIFontMetrics(forTextStyle: .body)
        let next = metrics.scaledValue(for: LinedEditor.pitch, compatibleWith: traitCollection).rounded()
        guard next != pitch, let base = UIFont(name: "OasisText-Regular", size: 23) else { return }
        pitch = next
        let font = metrics.scaledFont(for: base, compatibleWith: traitCollection)
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = pitch
        paragraph.maximumLineHeight = pitch
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .paragraphStyle: paragraph, .foregroundColor: UIColor(Color.ink),
            .baselineOffset: (pitch - font.lineHeight) / 4,
        ]
        attributedText = NSAttributedString(string: text ?? "", attributes: attributes)
        typingAttributes = attributes
        let size = CGSize(width: 8, height: pitch)
        lines.backgroundColor = UIColor(patternImage: UIGraphicsImageRenderer(size: size).image { context in
            UIColor(Color.rule).setFill()
            context.fill(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1))
        })
        setNeedsLayout()
    }

    override var text: String! {
        get { super.text }
        set {
            let attributes = typingAttributes
            attributedText = NSAttributedString(string: newValue ?? "", attributes: attributes)
            typingAttributes = attributes
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard pitch > 0 else { return }
        let count = (max(contentSize.height, bounds.height) / pitch).rounded(.up)
        lines.frame = CGRect(x: 0, y: 0, width: bounds.width, height: count * pitch)
        sendSubviewToBack(lines)
    }
}
