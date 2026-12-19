import Foundation
import Markdown
import SwiftSoup

public nonisolated final class TextExtractor {
    private var imageSources: [String] = []

    public init() {}

    public func extract(
        html: String,
        baseURL: String = "",
        excludeAside: Bool = true,
        includeImages: Bool = true
    ) throws -> (markdown: String, imageSources: [String]) {
        let document = try SwiftSoup.parse(html, baseURL)
        let markdown = try markdownFromMainContent(
            document: document,
            excludeAside: excludeAside,
            includeImages: includeImages
        )
        return (markdown, imageSources)
    }

    /// Converts a copy of the HTML DOM, leaving the caller's document unchanged.
    func markdownFromMainContent(document: SwiftSoup.Document, excludeAside: Bool = true, includeImages: Bool = true) throws -> String {
        imageSources.removeAll()
        let cleaned = try SwiftSoup.parse(document.outerHtml(), document.getBaseUri())
        // Keep article headers: they often contain the title and introduction.
        var removalSelector = """
            nav, script, style, noscript, template, form, button, \
            [role=navigation], [role=banner], [role=contentinfo], \
            [hidden], [aria-hidden=true], .breadcrumb, .breadcrumbs, \
            body > header, body > footer
            """
        if excludeAside {
            removalSelector += ", aside, [role=complementary]"
        }
        if !includeImages {
            removalSelector += ", img, picture"
        }
        try cleaned.select(removalSelector).remove()

        let root = try cleaned.select("main, [role=main]").first()
            ?? cleaned.select("article").first()
            ?? cleaned.body()
        guard let root else { return "" }
        return try Markdown.Document(htmlBlocks(in: root)).format()
    }

    private func htmlBlocks(in element: SwiftSoup.Element, includeSelf: Bool = false) throws -> [any BlockMarkup] {
        let children = includeSelf ? [element] : element.children().array()
        var blocks: [any BlockMarkup] = []

        for child in children {
            let tag = child.tagName().lowercased()
            switch tag {
            case "h1", "h2", "h3", "h4", "h5", "h6":
                blocks.append(Markdown.Heading(level: Int(tag.dropFirst()) ?? 1,
                                               try child.getChildNodes().flatMap { try htmlInline($0) }))
            case "pre":
                blocks.append(Markdown.CodeBlock(rawHTMLText(child)))
            case "ul", "ol":
                let items = try child.children().array().filter { $0.tagName() == "li" }.map {
                    Markdown.ListItem(try htmlListItemBlocks(in: $0))
                }
                if tag == "ol" {
                    var list = Markdown.OrderedList(items)
                    list.startIndex = UInt(try child.attr("start")) ?? 1
                    blocks.append(list)
                } else {
                    blocks.append(Markdown.UnorderedList(items))
                }
            case "dt":
                blocks.append(Markdown.Paragraph(try htmlInline(child)))
            case "dd":
                blocks.append(contentsOf: try htmlListItemBlocks(in: child))
            case "table":
                blocks.append(contentsOf: try htmlTable(child))
            case "hr":
                blocks.append(Markdown.ThematicBreak())
            case "div" where try child.attr("data-paragraph") == "true",
                 "p":
                blocks.append(Markdown.Paragraph(try htmlInline(child)))
            case "img":
                blocks.append(Markdown.Paragraph(try htmlInline(child)))
            case "a":
                blocks.append(Markdown.Paragraph(try htmlInline(child)))
            default:
                // Traverse wrappers without importing their unselected text.
                blocks.append(contentsOf: try htmlBlocks(in: child))
            }
        }
        return blocks
    }

    private func htmlListItemBlocks(in item: SwiftSoup.Element) throws -> [any BlockMarkup] {
        var blocks: [any BlockMarkup] = []
        var inline: [any InlineMarkup] = []

        func flushInline() {
            if inline.contains(where: {
                guard let text = $0 as? Markdown.Text else { return true }
                return !text.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }) {
                blocks.append(Markdown.Paragraph(inline))
            }
            inline.removeAll()
        }

        func appendNodes(in container: SwiftSoup.Element) throws {
            for node in container.getChildNodes() {
                guard let child = node as? SwiftSoup.Element else {
                    inline.append(contentsOf: try htmlInline(node))
                    continue
                }
                switch child.tagName().lowercased() {
                case "p", "h1", "h2", "h3", "h4", "h5", "h6", "pre", "ul", "ol", "table", "hr", "img":
                    // Keep the item's text before and after each nested block.
                    flushInline()
                    blocks.append(contentsOf: try htmlBlocks(in: child, includeSelf: true))
                case "a":
                    inline.append(contentsOf: try htmlInline(child))
                default:
                    if child.tag().isBlock() {
                        flushInline()
                        try appendNodes(in: child)
                        flushInline()
                    } else {
                        inline.append(contentsOf: try htmlInline(child))
                    }
                }
            }
        }

        try appendNodes(in: item)
        flushInline()
        return blocks
    }

    private func htmlTable(_ table: SwiftSoup.Element) throws -> [any BlockMarkup] {
        var blocks: [any BlockMarkup] = []
        var rows: [SwiftSoup.Element] = []
        for child in table.children().array() {
            switch child.tagName().lowercased() {
            case "caption":
                // Captions, like list items, may contain text without paragraph tags.
                blocks.append(contentsOf: try htmlListItemBlocks(in: child))
            case "tr":
                rows.append(child)
            case "thead", "tbody", "tfoot":
                rows.append(contentsOf: child.children().array().filter { $0.tagName() == "tr" })
            default:
                break
            }
        }

        let cellRows = rows.map { row in
            row.children().array().filter { ["th", "td"].contains($0.tagName()) }
        }.filter { !$0.isEmpty }
        guard let firstRow = cellRows.first else { return blocks }
        let hasHeader = firstRow.allSatisfy { $0.tagName() == "th" }
            || firstRow.first?.parent()?.parent()?.tagName() == "thead"
        let converted = try cellRows.map { cells in
            try cells.map { cell in
                Markdown.Table.Cell(try cell.getChildNodes().flatMap {
                    try htmlInline($0, inTableCell: true)
                })
            }
        }
        // Markdown requires a header; keep headerless HTML rows in the body.
        let header = hasHeader ? converted[0] : Array(
            repeating: Markdown.Table.Cell([Markdown.Text("")]),
            count: cellRows.map(\.count).max() ?? 0
        )
        let body = (hasHeader ? Array(converted.dropFirst()) : converted).map {
            Markdown.Table.Row($0)
        }
        blocks.append(Markdown.Table(header: Markdown.Table.Head(header),
                                     body: Markdown.Table.Body(body)))
        return blocks
    }

    private func htmlInline(_ node: SwiftSoup.Node, inTableCell: Bool = false) throws -> [any InlineMarkup] {
        if let text = node as? SwiftSoup.TextNode {
            // Collapse HTML whitespace while retaining spaces around inline formatting.
            let content = inTableCell
                ? text.getWholeText().replacingOccurrences(of: "|", with: "\\|")
                : text.getWholeText()
            guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
            return [Markdown.Text(content.replacingOccurrences(
                of: "[\\t\\n\\r ]+", with: " ", options: .regularExpression
            ))]
        }
        guard let element = node as? SwiftSoup.Element else { return [] }
        let tag = element.tagName().lowercased()
        if tag == "br" {
            return inTableCell ? [Markdown.Text(" ")] : [Markdown.LineBreak()]
        }
        if tag == "code" {
            let content = rawHTMLText(element)
            return [Markdown.InlineCode(inTableCell
                ? content.replacingOccurrences(of: "|", with: "\\|")
                    .replacingOccurrences(of: "\n", with: " ")
                : content)]
        }
        if tag == "img" {
            let source = try htmlDestination(element, attribute: "src")
            guard !source.isEmpty else { return [] }
            imageSources.append(source)
            return [Markdown.Image(source: source, title: try element.attr("title"),
                                   Markdown.Text(try element.attr("alt")))]
        }
        var children = try element.getChildNodes().flatMap { try htmlInline($0, inTableCell: inTableCell) }
        if inTableCell && element.tag().isBlock() {
            children.insert(Markdown.Text(" "), at: 0)
            children.append(Markdown.Text(" "))
        }
        // Paragraphs inside links are flattened into inline content. Keep their
        // sentence boundaries so card titles and descriptions remain readable.
        if tag == "p" {
            let text = try element.text().trimmingCharacters(in: .whitespacesAndNewlines)
            if let last = text.last {
                let separator = ".!?…:;".contains(last) ? " " : ". "
                children.append(Markdown.Text(separator))
            }
        }
        switch tag {
        case "strong", "b", "dt":
            // Markdown emphasis delimiters must touch non-whitespace characters.
            var leadingSpace = ""
            var trailingSpace = ""
            if let first = children.first as? Markdown.Text {
                leadingSpace = String(first.string.prefix(while: { $0.isWhitespace }))
                children[0] = Markdown.Text(String(first.string.dropFirst(leadingSpace.count)))
            }
            if let last = children.last as? Markdown.Text {
                trailingSpace = String(last.string.reversed().prefix(while: { $0.isWhitespace }).reversed())
                children[children.count - 1] = Markdown.Text(String(last.string.dropLast(trailingSpace.count)))
            }
            return [Markdown.Text(leadingSpace), Markdown.Strong(children), Markdown.Text(trailingSpace)]
        case "em", "i":
            return [Markdown.Emphasis(children)]
        case "s", "del":
            return [Markdown.Strikethrough(children)]
        case "a":
            let destination = try htmlDestination(element, attribute: "href")
            guard !destination.isEmpty else { return children }
            let title = try element.attr("title")
            let images = children.compactMap { $0 as? Markdown.Image }
            imageSources.append(contentsOf: images.compactMap(\.source))
            let linkChildren = children.compactMap { $0 as? any RecurringInlineMarkup }
            let imageLines = images.flatMap { image -> [any InlineMarkup] in
                [Markdown.LineBreak(), image]
            }
            return [Markdown.Link(destination: destination, title: title, linkChildren)] + imageLines
        default:
            return children
        }
    }

    private func htmlDestination(_ element: SwiftSoup.Element, attribute: String) throws -> String {
        let absolute = try element.absUrl(attribute)
        return try absolute.isEmpty ? element.attr(attribute) : absolute
    }

    private func rawHTMLText(_ node: SwiftSoup.Node) -> String {
        if let text = node as? SwiftSoup.TextNode { return text.getWholeText() }
        if let element = node as? SwiftSoup.Element, element.tagName() == "br" { return "\n" }
        return node.getChildNodes().map { rawHTMLText($0) }.joined()
    }
}
