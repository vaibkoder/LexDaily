import Foundation

public extension String {
    /// Whitespace-separated words, like Python's `len(s.split())` in check_questions.py.
    var wordCount: Int {
        split(whereSeparator: { $0.isWhitespace }).count
    }

    /// Sentences as Foundation's linguistic sentence enumeration sees them.
    var sentenceCount: Int {
        var n = 0
        enumerateSubstrings(in: startIndex..<endIndex, options: [.bySentences, .substringNotRequired]) { _, range, _, _ in
            if self[range].contains(where: { $0.isLetter || $0.isNumber }) { n += 1 }
        }
        return n
    }
}
