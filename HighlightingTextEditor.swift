import SwiftUI
import AppKit

/// Native `NSTextView` wrapped as a SwiftUI view, with the ability to highlight
/// a set of line indices (0-based) with a background color. Used in the env tab
/// to mark duplicate KEYs. Keeps native undo/redo, find (⌘F), copy/paste.
struct HighlightingTextEditor: NSViewRepresentable {

    @Binding var text: String
    var highlightedLines: Set<Int> = []
    var searchRanges: [NSRange] = []
    var currentMatchRange: NSRange? = nil
    var highlightColor: NSColor = NSColor.systemOrange.withAlphaComponent(0.30)
    var searchColor: NSColor = NSColor.systemYellow.withAlphaComponent(0.40)
    var currentMatchColor: NSColor = NSColor.systemOrange.withAlphaComponent(0.65)
    var font: NSFont = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.delegate = context.coordinator
        textView.font = font
        textView.textColor = .textColor
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.smartInsertDeleteEnabled = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.textContainerInset = NSSize(width: 8, height: 6)
        textView.backgroundColor = .textBackgroundColor
        textView.drawsBackground = true

        // Seed initial text
        if textView.string != text {
            textView.string = text
            context.coordinator.lastSeen = text
        }
        applyHighlights(to: textView)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }

        // Keep coordinator's parent reference fresh so its closures see latest binding.
        context.coordinator.parent = self

        // Sync text only if it changed externally (not from our own typing).
        if textView.string != text {
            let savedSelection = textView.selectedRange()
            let nsLen = (text as NSString).length
            textView.string = text
            textView.font = font
            textView.textColor = .textColor
            if NSMaxRange(savedSelection) <= nsLen {
                textView.setSelectedRange(savedSelection)
            }
            context.coordinator.lastSeen = text
        }

        applyHighlights(to: textView)

        // Navigate to the current search match (scroll + select), but only when
        // it actually changes — otherwise we'd hijack the cursor on every redraw.
        if let target = currentMatchRange,
           target != context.coordinator.lastNavigatedRange {
            let storageLen = textView.textStorage?.length ?? 0
            if target.location >= 0,
               target.length >= 0,
               NSMaxRange(target) <= storageLen {
                textView.scrollRangeToVisible(target)
                textView.setSelectedRange(target)
            }
            context.coordinator.lastNavigatedRange = target
        } else if currentMatchRange == nil {
            context.coordinator.lastNavigatedRange = nil
        }
    }

    private func applyHighlights(to textView: NSTextView) {
        guard let storage = textView.textStorage else { return }
        let fullRange = NSRange(location: 0, length: storage.length)

        storage.beginEditing()
        storage.removeAttribute(.backgroundColor, range: fullRange)

        if !highlightedLines.isEmpty && storage.length > 0 {
            let allLines = textView.string.components(separatedBy: "\n")
            var loc = 0
            for (idx, line) in allLines.enumerated() {
                let len = (line as NSString).length
                if highlightedLines.contains(idx) {
                    let lineRange = NSRange(location: loc, length: len)
                    storage.addAttribute(.backgroundColor, value: highlightColor, range: lineRange)
                }
                loc += len + 1  // +1 for the newline character we stripped via components(separatedBy:)
            }
        }

        // Search matches: layered ON TOP of line highlights, so yellow wins for the matched span.
        if !searchRanges.isEmpty && storage.length > 0 {
            for range in searchRanges {
                let end = range.location + range.length
                guard range.location >= 0, end <= storage.length, range.length > 0 else { continue }
                storage.addAttribute(.backgroundColor, value: searchColor, range: range)
            }
        }

        // Current match wins over all other backgrounds: darker tint so the user
        // sees which one they're on, even when the native selection isn't focused.
        if let current = currentMatchRange,
           current.length > 0,
           current.location >= 0,
           NSMaxRange(current) <= storage.length {
            storage.addAttribute(.backgroundColor, value: currentMatchColor, range: current)
        }

        // Make sure typing attributes don't carry over the highlight to new text.
        textView.typingAttributes = [
            .font: font,
            .foregroundColor: NSColor.textColor,
        ]

        storage.endEditing()
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: HighlightingTextEditor
        var lastSeen: String
        var lastNavigatedRange: NSRange? = nil

        init(_ parent: HighlightingTextEditor) {
            self.parent = parent
            self.lastSeen = parent.text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            let newValue = textView.string
            guard newValue != lastSeen else { return }
            lastSeen = newValue
            parent.text = newValue
        }
    }
}
