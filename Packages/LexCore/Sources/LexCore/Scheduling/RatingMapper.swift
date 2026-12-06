import Foundation

/// §10's grading table: hit-ratio thresholds for free text, the MCQ branch, the clinic/explain-it cap,
/// and the "confidently wrong" definition (`sure` + `again`) used by `SessionPlanner`'s pool order.
public enum RatingMapper {
    /// A rubric point with no `concepts` counts toward every concept on the question — true for every
    /// seed question, which is single-concept. A point that does name concepts rates only those.
    public static func conceptRatings(question: Question, outcome: ItemOutcome) -> [String: ReviewRating] {
        let conceptIds = question.conceptIds ?? [question.id]

        // MCQ (distinguish, graded by option index): the rubric plays no part.
        if question.answerIndex != nil {
            let rating: ReviewRating = outcome.mcqCorrect == true
                ? (outcome.confidence == .sure ? .easy : .good)
                : .again
            return Dictionary(uniqueKeysWithValues: conceptIds.map { ($0, rating) })
        }

        // Free text: a per-concept hit ratio over the rubric points that name it.
        let cappedAtGood = question.format == .clauseClinic || question.format == .explainIt
        var ratings: [String: ReviewRating] = [:]
        for conceptId in conceptIds {
            let relevant = question.rubric.indices.filter { question.rubric[$0].concepts?.contains(conceptId) ?? true }
            guard !relevant.isEmpty else { ratings[conceptId] = .good; continue }
            let hits = relevant.filter { outcome.rubricHits.contains($0) }.count
            let ratio = Double(hits) / Double(relevant.count)

            var rating: ReviewRating
            if ratio < 0.5 { rating = .again }
            else if ratio < 0.8 { rating = .hard }
            else { rating = .good }
            if ratio == 1.0, outcome.confidence == .sure, !cappedAtGood { rating = .easy }

            ratings[conceptId] = rating
        }
        return ratings
    }

    /// §10: "confidently wrong" = a `sure` confidence rating paired with an `again` FSRS rating.
    public static func isConfidentlyWrong(confidence: Confidence?, rating: ReviewRating) -> Bool {
        confidence == .sure && rating == .again
    }
}
