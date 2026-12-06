import Foundation
import ZIPFoundation
#if canImport(PDFKit)
import PDFKit
#endif

public enum LocatorStyle: String, Codable, Sendable, Hashable, CaseIterable { case pages, clauses, sections, paragraphs }

public enum IngestError: Error, Sendable, Hashable { case scannedPDF, unsupportedType, unreadable }

/// File → passages. PDFKit use stays behind `#if canImport(PDFKit)` so `swift test` runs on macOS too
/// (PDFKit exists on both Apple platforms, so this is normally always true — the guard is what keeps this
/// file portable if that ever changes).
public enum Ingest {
    /// pdf (PDFKit), docx, txt, md; throws `IngestError.scannedPDF` when there's no text layer.
    public static func text(from url: URL) throws -> String {
        switch url.pathExtension.lowercased() {
        case "pdf": return try pdfText(from: url)
        case "docx": return try docxText(from: url)
        case "txt", "md": return try plainText(from: url)
        default: throw IngestError.unsupportedType
        }
    }

    /// A `{"id","printed_page","text"}`-per-line pack (a scanned book run through OCR page by page).
    /// Each line becomes one `Passage` with locator `"p <printed_page>"`.
    public static func pagedPack(from url: URL, sourceId: String) throws -> [Passage] {
        let content = try plainText(from: url)
        let decoder = JSONCoding.decoder
        var passages: [Passage] = []
        for rawLine in content.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, let data = line.data(using: .utf8) else { continue }
            guard let dto = try? decoder.decode(PagedLineDTO.self, from: data) else { continue }
            let locator = "p \(dto.printedPage)"
            passages.append(Passage(id: "\(sourceId)#\(slug(locator))", sourceId: sourceId,
                                    locator: locator, text: dto.text))
        }
        guard !passages.isEmpty else { throw IngestError.unreadable }
        return uniquingIds(passages)
    }

    /// `text` → passages, auto-detecting clause numbering (`14.2`, `(a)`), section numbering (`s 3(2)`)
    /// or paragraph numbering; falling back to ~180-word paragraphs when nothing is detected.
    /// `style` overrides detection when given.
    /// Passage ids are unique within the result: a repeated locator (e.g. clause numbers restarting in a
    /// schedule) gets `-2`, `-3`, … on its id. Text before the first numbered heading is kept as `preamble`.
    public static func chunk(_ text: String, sourceId: String, style: LocatorStyle?) -> [Passage] {
        let passages: [Passage] = switch style ?? detectStyle(text) {
        case .sections: chunkNumbered(text, sourceId: sourceId, heading: sectionHeadingRegex, prefix: "s")
        case .clauses: chunkNumbered(text, sourceId: sourceId, heading: clauseHeadingRegex, prefix: "cl")
        case .pages: chunkPages(text, sourceId: sourceId)
        case .paragraphs: chunkParagraphs(text, sourceId: sourceId)
        }
        return uniquingIds(passages)
    }

    /// Second and later passages with an id already seen get `-2`, `-3`, … appended (skipping any
    /// suffix that is itself already taken). Locators are left as printed.
    static func uniquingIds(_ passages: [Passage]) -> [Passage] {
        var seen = Set<String>()
        return passages.map { p in
            var out = p
            if seen.contains(p.id) {
                var n = 2
                while seen.contains("\(p.id)-\(n)") { n += 1 }
                out.id = "\(p.id)-\(n)"
            }
            seen.insert(out.id)
            return out
        }
    }

    // MARK: - PDF

    private static func pdfText(from url: URL) throws -> String {
        #if canImport(PDFKit)
        guard let doc = PDFDocument(url: url) else { throw IngestError.unreadable }
        var pages: [String] = []
        for i in 0..<doc.pageCount {
            pages.append(doc.page(at: i)?.string ?? "")
        }
        let joined = pages.joined(separator: "\n\n")
        guard !joined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw IngestError.scannedPDF }
        return joined
        #else
        throw IngestError.unsupportedType
        #endif
    }

    // MARK: - DOCX (ZIPFoundation → word/document.xml → XMLParser)

    private static func docxText(from url: URL) throws -> String {
        guard let archive = try? Archive(url: url, accessMode: .read, pathEncoding: nil) else { throw IngestError.unreadable }
        guard let entry = archive[docxDocumentPath] else { throw IngestError.unreadable }
        var data = Data()
        _ = try? archive.extract(entry) { data.append($0) }
        guard !data.isEmpty else { throw IngestError.unreadable }
        let delegate = DocxXMLDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { throw IngestError.unreadable }
        let joined = delegate.paragraphs.joined(separator: "\n\n")
        guard !joined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw IngestError.unreadable }
        return joined
    }

    private static let docxDocumentPath = "word/document.xml"

    private final class DocxXMLDelegate: NSObject, XMLParserDelegate {
        private(set) var paragraphs: [String] = []
        private var current = ""
        private var inText = false

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                   qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            switch elementName {
            case "w:p": current = ""
            case "w:t": inText = true
            case "w:tab": if inText { current += "\t" }
            case "w:br": if inText { current += "\n" }
            default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if inText { current += string }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                   qualifiedName qName: String?) {
            switch elementName {
            case "w:t": inText = false
            case "w:p": paragraphs.append(current)
            default: break
            }
        }
    }

    // MARK: - txt / md / jsonl (read as-is)

    private static func plainText(from url: URL) throws -> String {
        guard let data = try? Data(contentsOf: url), let s = String(data: data, encoding: .utf8) else {
            throw IngestError.unreadable
        }
        return s
    }

    // MARK: - Paged-pack line DTO

    private struct PagedLineDTO: Decodable {
        var printedPage: Int
        var text: String
    }

    // MARK: - Chunking: auto-detection

    /// A line starting "s 3", "s 3(2)" or "section 3(2)".
    private static let sectionHeadingRegex = try! NSRegularExpression(
        pattern: #"^(?:s|sec|section)\.?\s*(\d+(?:\(\d+\))*)\.?\s*(.*)$"#, options: [.caseInsensitive])
    /// A line starting "14.", "14.2", "14.2." — plain clause numbering. `(a)` sub-items don't start a new
    /// chunk; they stay in the body of the clause that introduces them.
    private static let clauseHeadingRegex = try! NSRegularExpression(
        pattern: #"^(\d+(?:\.\d+)*)\.?\s+(.*)$"#)

    private static func detectStyle(_ text: String) -> LocatorStyle {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        func hits(_ regex: NSRegularExpression) -> Int {
            lines.filter { line in
                !line.isEmpty && regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
            }.count
        }
        if hits(sectionHeadingRegex) >= 2 { return .sections }
        if hits(clauseHeadingRegex) >= 2 { return .clauses }
        return .paragraphs
    }

    // MARK: - Chunking: numbered headings (clauses / sections)

    private static func chunkNumbered(_ text: String, sourceId: String, heading: NSRegularExpression,
                                      prefix: String) -> [Passage] {
        var passages: [Passage] = []
        var currentNumber: String?
        var buffer: [String] = []
        var preamble: [String] = []
        func flushPreamble() {
            let body = preamble.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            preamble = []
            guard !body.isEmpty else { return }
            passages.append(Passage(id: "\(sourceId)#preamble", sourceId: sourceId, locator: "preamble", text: body))
        }

        func flush() {
            guard let number = currentNumber else { return }
            let body = buffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty else { return }
            let locator = "\(prefix) \(number)"
            passages.append(Passage(id: "\(sourceId)#\(slug(locator))", sourceId: sourceId, locator: locator, text: body))
        }

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { if currentNumber != nil { buffer.append("") }; continue }
            if let m = heading.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
               let numberRange = Range(m.range(at: 1), in: line) {
                if currentNumber == nil { flushPreamble() }
                flush()
                currentNumber = String(line[numberRange])
                let rest = Range(m.range(at: 2), in: line).map { String(line[$0]) } ?? ""
                buffer = rest.isEmpty ? [] : [rest]
            } else if currentNumber != nil {
                buffer.append(line)
            } else {
                preamble.append(line)   // title block / recitals before the first heading
            }
        }
        if currentNumber == nil { flushPreamble() }
        flush()
        return passages
    }

    // MARK: - Chunking: fallback ~180-word paragraphs

    private static func chunkParagraphs(_ text: String, sourceId: String) -> [Passage] {
        let blocks = text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var passages: [Passage] = []
        var buffer: [String] = []
        var wordCount = 0
        var index = 0

        func flush() {
            guard !buffer.isEmpty else { return }
            index += 1
            let locator = "¶ \(index)"
            let body = buffer.joined(separator: "\n\n")
            passages.append(Passage(id: "\(sourceId)#\(slug(locator))", sourceId: sourceId, locator: locator, text: body))
            buffer = []
            wordCount = 0
        }

        for block in blocks {
            buffer.append(block)
            wordCount += block.wordCount
            if wordCount >= 180 { flush() }
        }
        flush()
        if passages.isEmpty, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            passages.append(Passage(id: "\(sourceId)#\(slug("¶ 1"))", sourceId: sourceId, locator: "¶ 1", text: text))
        }
        return passages
    }

    private static func chunkPages(_ text: String, sourceId: String) -> [Passage] {
        let pages = text.components(separatedBy: "\u{000C}").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !pages.isEmpty else { return [] }
        return pages.enumerated().map { i, page in
            let locator = "p \(i + 1)"
            return Passage(id: "\(sourceId)#\(slug(locator))", sourceId: sourceId, locator: locator, text: page)
        }
    }

    // MARK: - Passage id slugs ("<sourceId>#<locator-slug>", §5.1)

    private static func slug(_ locator: String) -> String {
        var s = locator.lowercased()
        s = s.replacingOccurrences(of: "¶", with: "para")
        s = s.replacingOccurrences(of: "(", with: "-")
        s = s.replacingOccurrences(of: ")", with: "")
        s = s.replacingOccurrences(of: ".", with: "-")
        s = s.replacingOccurrences(of: " ", with: "-")
        while s.contains("--") { s = s.replacingOccurrences(of: "--", with: "-") }
        return s.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }
}
