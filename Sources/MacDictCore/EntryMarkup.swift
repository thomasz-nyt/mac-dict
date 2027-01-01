import Foundation

/// A minimal XML tree. XMLDocument drops the whitespace between two elements, which joins words.
final class MarkupElement {
    enum Node {
        case text(String)
        case element(MarkupElement)
    }

    let attributes: [String: String]
    fileprivate(set) var nodes: [Node] = []

    fileprivate init(attributes: [String: String]) {
        self.attributes = attributes
    }

    static func dictionaryEntry(in markup: String) -> MarkupElement? {
        let builder = MarkupTreeBuilder()
        let parser = XMLParser(data: Data(markup.utf8))
        parser.delegate = builder
        guard parser.parse() else { return nil }
        return builder.root.descendants(withClass: "entry").first
    }

    var classNames: [Substring] {
        attributes["class"]?.split(separator: " ") ?? []
    }

    var elementChildren: [MarkupElement] {
        nodes.compactMap { node in
            guard case .element(let element) = node else { return nil }
            return element
        }
    }

    func children(withClass name: Substring) -> [MarkupElement] {
        elementChildren.filter { $0.classNames.contains(name) }
    }

    /// Matches in document order, without looking inside a match.
    func descendants(withClass name: Substring) -> [MarkupElement] {
        elementChildren.flatMap { child in
            child.classNames.contains(name) ? [child] : child.descendants(withClass: name)
        }
    }

    func text(excluding excluded: Substring? = nil) -> String {
        rawText(excluding: excluded)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private func rawText(excluding excluded: Substring?) -> String {
        nodes.map { node in
            switch node {
            case .text(let text):
                return text
            case .element(let element):
                if let excluded, element.classNames.contains(excluded) { return "" }
                return element.rawText(excluding: excluded)
            }
        }
        .joined()
    }

    func americanPronunciation() -> String? {
        let candidates = descendants(withClass: "ph")
        let preferred = candidates.first { $0.attributes["dialect"] == "AmE" }
        return (preferred ?? candidates.first)?.text(excluding: "tg_ph").nilIfBlank
    }
}

private final class MarkupTreeBuilder: NSObject, XMLParserDelegate {
    let root = MarkupElement(attributes: [:])
    private lazy var open = [root]

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes: [String: String]
    ) {
        let element = MarkupElement(attributes: attributes)
        open.last?.nodes.append(.element(element))
        open.append(element)
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?
    ) {
        open.removeLast()
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        open.last?.nodes.append(.text(string))
    }
}

extension String {
    var containsIdeographs: Bool {
        unicodeScalars.contains { $0.properties.isIdeographic }
    }

    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
