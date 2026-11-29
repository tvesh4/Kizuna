import Foundation
import SwiftUI
import UIKit

enum JournalLinks {
    static func isHTTPURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return (scheme == "http" || scheme == "https")
            && url.host?.isEmpty == false
    }

    static func attributed(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        for match in linkMatches(in: text) {
            guard let url = match.url,
                  isHTTPURL(url),
                  let range = Range(match.range, in: text),
                  let lower = AttributedString.Index(range.lowerBound, within: result),
                  let upper = AttributedString.Index(range.upperBound, within: result) else {
                continue
            }
            result[lower..<upper].link = url
        }
        return result
    }

    static func markdownLinks(in text: String) -> String {
        var result = text
        for match in linkMatches(in: text).reversed() {
            guard let url = match.url,
                  isHTTPURL(url),
                  let range = Range(match.range, in: result) else {
                continue
            }
            let label = String(result[range])
                .replacingOccurrences(of: "[", with: "\\[")
                .replacingOccurrences(of: "]", with: "\\]")
            let destination = url.absoluteString
                .replacingOccurrences(of: "(", with: "\\(")
                .replacingOccurrences(of: ")", with: "\\)")
            result.replaceSubrange(
                range,
                with: "[\(label)](\(destination))"
            )
        }
        return result
    }

    static func applyLinks(to textView: UITextView) {
        let text = textView.text ?? ""
        let selection = textView.selectedRange
        let storage = textView.textStorage
        let fullRange = NSRange(location: 0, length: storage.length)

        storage.beginEditing()
        storage.removeAttribute(.link, range: fullRange)
        for match in linkMatches(in: text) {
            guard let url = match.url, isHTTPURL(url) else { continue }
            storage.addAttribute(.link, value: url, range: match.range)
        }
        storage.endEditing()
        textView.selectedRange = selection
    }

    static func linkMatches(in text: String) -> [NSTextCheckingResult] {
        guard let detector = try? NSDataDetector(
            types: NSTextCheckingResult.CheckingType.link.rawValue
        ) else {
            return []
        }
        return detector.matches(
            in: text,
            range: NSRange(text.startIndex..., in: text)
        )
    }
}

struct LinkAwareTextEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        textView.delegate = context.coordinator
        textView.font = UIFont.preferredFont(forTextStyle: .body)
        textView.adjustsFontForContentSizeCategory = true
        textView.backgroundColor = .clear
        textView.isEditable = true
        textView.isSelectable = true
        textView.dataDetectorTypes = []
        textView.linkTextAttributes = [
            .foregroundColor: UIColor.link,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        textView.textContainerInset = UIEdgeInsets(
            top: 8,
            left: 4,
            bottom: 8,
            right: 4
        )
        textView.text = text
        context.coordinator.openURL = openURL
        JournalLinks.applyLinks(to: textView)
        if isFocused {
            textView.becomeFirstResponder()
        }
        return textView
    }

    func updateUIView(_ textView: UITextView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.openURL = openURL
        if isFocused, !textView.isFirstResponder {
            textView.becomeFirstResponder()
        } else if !isFocused, textView.isFirstResponder {
            textView.resignFirstResponder()
        }
        if textView.text != text {
            let selection = textView.selectedRange
            textView.text = text
            JournalLinks.applyLinks(to: textView)
            textView.selectedRange = selection
        }
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: UITextView,
        context: Context
    ) -> CGSize? {
        let width = proposal.width ?? 320
        let measured = uiView.sizeThatFits(
            CGSize(width: width, height: .greatestFiniteMagnitude)
        )
        return CGSize(width: width, height: max(180, measured.height))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: LinkAwareTextEditor
        var openURL: OpenURLAction

        init(_ parent: LinkAwareTextEditor) {
            self.parent = parent
            self.openURL = OpenURLAction { _ in .discarded }
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            JournalLinks.applyLinks(to: textView)
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.isFocused = true
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            parent.isFocused = false
        }

        func textView(
            _ textView: UITextView,
            primaryActionFor textItem: UITextItem,
            defaultAction: UIAction
        ) -> UIAction? {
            guard case .link(let url) = textItem.content,
                  JournalLinks.isHTTPURL(url) else {
                return UIAction { _ in }
            }
            return UIAction { [weak self] _ in
                self?.openURL(url)
            }
        }
    }
}
