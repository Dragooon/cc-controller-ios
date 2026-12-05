import CCKit
import SwiftUI

struct AssistantReplyView: View {
    let text: String

    var body: some View {
        MarkdownView(markdown: text)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MarkdownView: View {
    let markdown: String

    private var document: MarkdownDocument {
        MarkdownDocumentCache.shared.document(for: markdown)
    }

    var body: some View {
        #if CC_PERF
        let _ = PerfCounters.shared.hit(.markdownView)
        #endif
        VStack(alignment: .leading, spacing: CCMetrics.readingBlockSpacing) {
            ForEach(Array(document.blocks.enumerated()), id: \.offset) { _, block in
                MarkdownBlockView(block: block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MarkdownBlockView: View {
    let block: MarkdownBlock
    let listDepth: Int

    init(block: MarkdownBlock, listDepth: Int = 0) {
        self.block = block
        self.listDepth = listDepth
    }

    var body: some View {
        switch block {
        case .paragraph(let text):
            InlineMarkdownText(text: text)
        case .heading(let level, let text):
            InlineMarkdownText(text: text, headingLevel: max(1, level))
        case .list(let ordered, let items):
            MarkdownListView(ordered: ordered, items: items, depth: listDepth)
        case .code(_, let code):
            CodeBlockView(code: code)
        case .quote(let blocks):
            HStack(alignment: .top, spacing: 12) {
                Rectangle()
                    .fill(.ccSeparator)
                    .frame(width: 3)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        MarkdownBlockView(block: block, listDepth: listDepth)
                    }
                }
            }
        case .rule:
            Rectangle()
                .fill(.ccSeparator)
                .frame(height: 1)
        case .table(let header, let rows):
            MarkdownTableView(header: header, rows: rows)
        }
    }
}

private struct MarkdownListView: View {
    let ordered: Bool
    let items: [MarkdownListItem]
    let depth: Int

    var body: some View {
        VStack(alignment: .leading, spacing: CCMetrics.readingListItemSpacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(marker(for: item, index: index))
                        .font(.body)
                        .foregroundStyle(.ccAccent)
                        .frame(minWidth: 18, alignment: .trailing)
                    VStack(alignment: .leading, spacing: CCMetrics.readingListItemSpacing) {
                        if !item.text.characters.isEmpty {
                            InlineMarkdownText(text: item.text)
                        }
                        ForEach(Array(item.blocks.enumerated()), id: \.offset) { _, block in
                            MarkdownBlockView(block: block, listDepth: depth + 1)
                        }
                    }
                }
                .padding(.leading, CGFloat(depth) * 16)
            }
        }
    }

    private func marker(for item: MarkdownListItem, index: Int) -> String {
        guard ordered else { return "•" }
        return "\(item.ordinal ?? index + 1)."
    }
}


/// A reply as plain, selectable text, for picking out part of it. The reply's long-press menu opens it (Select text)
/// when that menu has taken the long press that would select a paragraph in the transcript.
struct SelectTextSheet: View {
    let markdown: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SelectableTextView(text: selectableText(fromMarkdown: markdown))
                .background(.ccBackground)
                .navigationTitle("Select text")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Done", role: .close) { dismiss() }
                    }
                }
        }
    }
}

/// The reply's words without inline markdown marks (bold, code, links), keeping its lines.
func selectableText(fromMarkdown markdown: String) -> String {
    let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
    guard let parsed = try? AttributedString(markdown: markdown, options: options) else { return markdown }
    return String(parsed.characters)
}

/// A read-only text view: unlike SwiftUI's Text, it selects any range, with the system's handles and edit menu.
private struct SelectableTextView: UIViewRepresentable {
    let text: String

    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.backgroundColor = .clear
        textView.font = UIFont.preferredFont(forTextStyle: .body)
        textView.adjustsFontForContentSizeCategory = true
        textView.textColor = .label
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 16, bottom: 32, right: 16)
        textView.alwaysBounceVertical = true
        textView.dataDetectorTypes = [.link]
        textView.accessibilityIdentifier = "select-text-view"
        return textView
    }

    func updateUIView(_ textView: UITextView, context: Context) {
        if textView.text != text { textView.text = text }
    }
}
