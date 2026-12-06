import Foundation
import Testing
@testable import LexCore
#if canImport(PDFKit)
import PDFKit
#endif

@Suite struct IngestChunkTests {
    @Test func clauseNumberingIsDetectedAndLocatorsMatch() {
        let text = """
        1. Introduction
        This clause introduces the agreement between the parties.

        1.1 Definitions
        "Agreement" means this document and its schedules.

        2. Term
        This agreement continues until terminated by either party.
        """
        let passages = Ingest.chunk(text, sourceId: "src", style: nil)
        #expect(passages.map(\.locator) == ["cl 1", "cl 1.1", "cl 2"])
        #expect(passages.map(\.id) == ["src#cl-1", "src#cl-1-1", "src#cl-2"])
        #expect(passages[0].text.contains("introduces the agreement"))
    }

    @Test func sectionNumberingIsDetectedOverClauses() {
        let text = """
        s 3(1) An organisation must appoint a data protection officer.

        s 3(2) The organisation must make available the contact information.

        s 4 Nothing in this Act shall be construed as imposing a positive obligation.
        """
        let passages = Ingest.chunk(text, sourceId: "pdpa", style: nil)
        #expect(passages.map(\.locator) == ["s 3(1)", "s 3(2)", "s 4"])
        #expect(passages.map(\.id) == ["pdpa#s-3-1", "pdpa#s-3-2", "pdpa#s-4"])
    }

    @Test func explicitStyleOverridesDetection() {
        let text = "1. First\nBody one.\n\n2. Second\nBody two."
        let passages = Ingest.chunk(text, sourceId: "src", style: .paragraphs)
        #expect(passages.allSatisfy { $0.locator.hasPrefix("¶") })
    }

    @Test func plainTextFallsBackToWordCountedParagraphs() {
        let paragraph = Array(repeating: "word", count: 90).joined(separator: " ")
        let text = [paragraph, paragraph, paragraph].joined(separator: "\n\n")   // 270 words, no numbering
        let passages = Ingest.chunk(text, sourceId: "src", style: nil)
        #expect(passages.count == 2)   // ~180-word groups: paragraphs 1+2, then 3
        #expect(passages.map(\.locator) == ["¶ 1", "¶ 2"])
    }

    @Test func textBeforeTheFirstHeadingIsKeptAsPreamble() {
        let text = """
        MASTER SERVICES AGREEMENT
        This agreement is made between the Supplier and the Customer.

        1. Services
        The Supplier provides the services.

        2. Fees
        The Customer pays the fees.
        """
        let passages = Ingest.chunk(text, sourceId: "msa", style: nil)
        #expect(passages.map(\.locator) == ["preamble", "cl 1", "cl 2"])
        #expect(passages[0].id == "msa#preamble")
        #expect(passages[0].text.contains("made between the Supplier"))
    }

    @Test func restartingClauseNumbersGetUniqueIds() {
        let text = """
        1. Services
        The Supplier provides the services.

        2. Fees
        The Customer pays the fees.

        SCHEDULE 1

        1. Service levels
        Uptime is guaranteed each month.

        2. Credits
        Credits are the sole remedy.
        """
        let passages = Ingest.chunk(text, sourceId: "msa", style: nil)
        #expect(passages.map(\.id) == ["msa#cl-1", "msa#cl-2", "msa#cl-1-2", "msa#cl-2-2"])
        #expect(Set(passages.map(\.id)).count == passages.count)
        #expect(passages[2].text.contains("Uptime"))
    }
}

@Suite struct IngestPagedPackTests {
    @Test func printedPageLinesBecomePagedPassages() throws {
        let jsonl = """
        {"id":"a1","printed_page":12,"text":"First OCR'd page of the textbook."}
        {"id":"a2","printed_page":13,"text":"Second OCR'd page, continuing the chapter."}
        """
        let url = try write(jsonl, extension: "jsonl")
        defer { try? FileManager.default.removeItem(at: url) }

        let passages = try Ingest.pagedPack(from: url, sourceId: "book")
        #expect(passages.map(\.locator) == ["p 12", "p 13"])
        #expect(passages.map(\.id) == ["book#p-12", "book#p-13"])
        #expect(passages[0].text == "First OCR'd page of the textbook.")
    }

    @Test func duplicatePrintedPagesGetUniqueIds() throws {
        let jsonl = """
        {"printed_page":5,"text":"Page five."}
        {"printed_page":5,"text":"Page five, second scan."}
        """
        let url = try write(jsonl, extension: "jsonl")
        defer { try? FileManager.default.removeItem(at: url) }

        let passages = try Ingest.pagedPack(from: url, sourceId: "book")
        #expect(passages.map(\.id) == ["book#p-5", "book#p-5-2"])
    }

    @Test func blankAndUnparsableLinesAreSkipped() throws {
        let jsonl = "\n{\"printed_page\":1,\"text\":\"ok\"}\nnot json\n"
        let url = try write(jsonl, extension: "jsonl")
        defer { try? FileManager.default.removeItem(at: url) }

        let passages = try Ingest.pagedPack(from: url, sourceId: "book")
        #expect(passages.count == 1)
        #expect(passages[0].locator == "p 1")
    }
}

@Suite struct IngestTextTests {
    @Test func plainTextAndMarkdownAreReadVerbatim() throws {
        let url = try write("Clause text goes here.\nSecond line.", extension: "txt")
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try Ingest.text(from: url) == "Clause text goes here.\nSecond line.")
    }

    @Test func unsupportedExtensionThrows() throws {
        let url = try write("whatever", extension: "xyz")
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(throws: IngestError.unsupportedType) { try Ingest.text(from: url) }
    }

    @Test func docxDocumentXmlIsExtractedAsText() throws {
        let url = try makeDocxFixture(paragraphs: [
            "This Limitation of Liability clause is drafted for the Supplier.",
            "The aggregate liability cap is agreed between the parties.",
        ])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let text = try Ingest.text(from: url)
        #expect(text.contains("Limitation of Liability clause is drafted"))
        #expect(text.contains("aggregate liability cap is agreed"))
    }

    #if canImport(PDFKit)
    @Test func scannedPdfWithNoTextLayerThrows() throws {
        let doc = PDFDocument()
        doc.insert(PDFPage(), at: 0)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("blank-\(UUID().uuidString).pdf")
        _ = doc.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(throws: IngestError.scannedPDF) { try Ingest.text(from: url) }
    }
    #endif
}

// MARK: - Fixture helpers

private func write(_ content: String, extension ext: String) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("ingest-\(UUID().uuidString).\(ext)")
    try content.write(to: url, atomically: true, encoding: .utf8)
    return url
}

/// Builds a tiny, valid `.docx` by zipping a hand-written `word/document.xml` with the platform `zip`
/// tool (ZIPFoundation isn't a test-target dependency; Ingest's own use of it is exercised via the
/// resulting file). Returns the `.docx` file inside a fresh temp directory the caller removes.
private func makeDocxFixture(paragraphs: [String]) throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("docx-fixture-\(UUID().uuidString)")
    let wordDir = root.appendingPathComponent("word")
    try FileManager.default.createDirectory(at: wordDir, withIntermediateDirectories: true)

    let body = paragraphs.map { "<w:p><w:r><w:t>\($0)</w:t></w:r></w:p>" }.joined()
    let xml = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>\(body)</w:body></w:document>
    """
    try xml.write(to: wordDir.appendingPathComponent("document.xml"), atomically: true, encoding: .utf8)

    let docxURL = root.appendingPathComponent("fixture.docx")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
    process.currentDirectoryURL = root
    process.arguments = ["-q", "-r", docxURL.lastPathComponent, "word"]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    process.waitUntilExit()
    #expect(process.terminationStatus == 0)
    return docxURL
}
