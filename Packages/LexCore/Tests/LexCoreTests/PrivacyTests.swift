import Foundation
import Testing
@testable import LexCore

@Suite struct PrivacyRedactorTests {
    @Test func hardPIIPatternsAreAllRedacted() {
        let text = "NRIC S1234567D, call +65 9123 4567, email a@b.com, deal worth S$1.2m."
        let result = Redactor.redact(text, aliases: [], extraTerms: [], keepOriginal: [])
        let redacted = result.redacted.value
        #expect(!redacted.contains("S1234567D"))
        #expect(!redacted.contains("9123 4567"))
        #expect(!redacted.contains("a@b.com"))
        #expect(!redacted.contains("S$1.2m"))
        #expect(redacted.contains("[NRIC]"))
        #expect(redacted.contains("[PHONE]"))
        #expect(redacted.contains("[EMAIL]"))
        #expect(redacted.contains("[AMOUNT]"))
        #expect(Set(result.replacements.map(\.kind)) == [.nric, .phone, .email, .money])
    }

    @Test func aliasIsReplacedConsistentlyEveryTime() {
        let alias = AliasEntry(realName: "Acme Holdings", placeholder: "[PARTY A]")
        let text = "Acme Holdings will sell the shares. Acme Holdings retains the IP."
        let result = Redactor.redact(text, aliases: [alias], extraTerms: [], keepOriginal: [])
        let redacted = result.redacted.value
        #expect(!redacted.contains("Acme Holdings"))
        #expect(redacted == "[PARTY A] will sell the shares. [PARTY A] retains the IP.")
        #expect(result.replacements.filter { $0.kind == .alias }.count == 2)
    }

    @Test func extraTermsGetGeneratedPartyPlaceholders() {
        let text = "Contoso will pay Fabrikam. Fabrikam confirms receipt."
        let result = Redactor.redact(text, aliases: [], extraTerms: ["Contoso", "Fabrikam"], keepOriginal: [])
        let redacted = result.redacted.value
        #expect(redacted.contains("[PARTY A]"))
        #expect(redacted.contains("[PARTY B]"))
        // Fabrikam appears twice and must map to the same placeholder both times.
        #expect(redacted.components(separatedBy: "[PARTY B]").count - 1 == 2)
    }

    @Test func keepOriginalLeavesAMatchUntouched() {
        let text = "Contact a@b.com or S1234567D for details."
        let result = Redactor.redact(text, aliases: [], extraTerms: [], keepOriginal: ["a@b.com"])
        let redacted = result.redacted.value
        #expect(redacted.contains("a@b.com"))
        #expect(!redacted.contains("S1234567D"))
        #expect(!result.replacements.contains { $0.original == "a@b.com" })
    }

    // W1FIX #5: the money regex keeps the following space (and a trailing comma) in the text.
    @Test func moneyRedactionKeepsTrailingSpaceAndComma() {
        let result = Redactor.redact("Pay $1 and $10,000, or S$2 million now.", aliases: [], extraTerms: [], keepOriginal: [])
        #expect(result.redacted.value == "Pay [AMOUNT] and [AMOUNT], or [AMOUNT] now.")
    }

    @Test func isHighRiskFlagsOnlyTheFourKinds() {
        #expect(RedactionKind.nric.isHighRisk && RedactionKind.uen.isHighRisk)
        #expect(RedactionKind.email.isHighRisk && RedactionKind.phone.isHighRisk)
        #expect(!RedactionKind.alias.isHighRisk && !RedactionKind.term.isHighRisk)
        #expect(!RedactionKind.money.isHighRisk && !RedactionKind.date.isHighRisk && !RedactionKind.sector.isHighRisk)
    }
}

@Suite struct PrivacyAnonymiserTests {
    @Test func amountsToRangesBucketsInsteadOfRedacting() {
        let text = "The deal is worth S$1.2m in total."
        let result = Anonymiser.apply(text, options: AnonymisationOptions(amountsToRanges: true), aliases: [])
        let out = result.redacted.value
        #expect(out.contains("S$1–5m"))
        #expect(!out.contains("[AMOUNT]"))
        #expect(!out.contains("S$1.2m"))
        #expect(result.replacements.contains { $0.kind == .money && $0.placeholder == "S$1–5m" })
    }

    @Test func amountBucketsCoverAllFiveRanges() {
        let cases: [(String, String)] = [
            ("S$50,000", "<S$100k"),
            ("S$500k", "S$100k–1m"),
            ("S$2m", "S$1–5m"),
            ("S$10m", "S$5–20m"),
            ("S$50m", ">S$20m"),
        ]
        for (amount, expected) in cases {
            let result = Anonymiser.apply("Value: \(amount).", options: AnonymisationOptions(amountsToRanges: true), aliases: [])
            #expect(result.redacted.value.contains(expected), "\(amount) -> expected \(expected), got \(result.redacted.value)")
        }
    }

    @Test func amountsToRangesOffFallsBackToPlainRedaction() {
        let result = Anonymiser.apply("Worth S$1.2m.", options: AnonymisationOptions(amountsToRanges: false), aliases: [])
        #expect(result.redacted.value.contains("[AMOUNT]"))
    }

    @Test func aliasConsistentlyReplacedTwice() {
        let alias = AliasEntry(realName: "Acme Holdings", placeholder: "[PARTY A]")
        let text = "Acme Holdings is the buyer. Acme Holdings will complete by Friday."
        let result = Anonymiser.apply(text, options: AnonymisationOptions(), aliases: [alias])
        #expect(result.redacted.value.components(separatedBy: "[PARTY A]").count - 1 == 2)
        #expect(!result.redacted.value.contains("Acme Holdings"))
    }

    // W1FIX #1 (invariant 5): the alias list is always applied, even with namesToPlaceholders off.
    @Test func aliasesApplyEvenWithNamesToPlaceholdersOff() {
        let alias = AliasEntry(realName: "Acme Holdings", placeholder: "[PARTY A]")
        let result = Anonymiser.apply("Acme Holdings signs today.",
                                      options: AnonymisationOptions(namesToPlaceholders: false), aliases: [alias])
        #expect(!result.redacted.value.contains("Acme Holdings"))
        #expect(result.redacted.value == "[PARTY A] signs today.")
    }

    // W1FIX #2: bucketing replaces by match range, so "$1" doesn't clobber the start of "$10,000".
    @Test func overlappingAmountsBucketWithoutLeakingDigits() {
        let result = Anonymiser.apply("Fees of $1 and $10,000, then S$2m.",
                                      options: AnonymisationOptions(amountsToRanges: true), aliases: [])
        let out = result.redacted.value
        #expect(out == "Fees of <S$100k and <S$100k, then S$1–5m.")
        #expect(!out.contains("10,000") && !out.contains("0,000"))
    }

    // W1FIX #6: SG day-first numeric dates and abbreviated months also become "Month YYYY".
    @Test func dayFirstAndAbbreviatedDatesBecomeMonthYear() {
        let result = Anonymiser.apply("Signed 24/09/2026, closing 3 Oct 2026, long-stop Sept. 30, 2026.",
                                      options: AnonymisationOptions(datesToMonths: true), aliases: [])
        #expect(result.redacted.value == "Signed September 2026, closing October 2026, long-stop September 2026.")
    }

    @Test func dateToMonthConversion() {
        let result = Anonymiser.apply("Completion is set for 24 September 2026.",
                                      options: AnonymisationOptions(datesToMonths: true), aliases: [])
        #expect(result.redacted.value.contains("September 2026"))
        #expect(!result.redacted.value.contains("24 September 2026"))
        #expect(result.replacements.contains { $0.kind == .date })
    }

    @Test func datesToMonthsOffLeavesDateAlone() {
        let result = Anonymiser.apply("Completion is set for 24 September 2026.",
                                      options: AnonymisationOptions(datesToMonths: false), aliases: [])
        #expect(result.redacted.value.contains("24 September 2026"))
    }

    @Test func hideSectorRedactsSectorWords() {
        let result = Anonymiser.apply("The client runs a hotel and a bank.",
                                      options: AnonymisationOptions(hideSector: true), aliases: [])
        #expect(result.redacted.value.contains("[SECTOR]"))
        #expect(!result.redacted.value.contains("hotel"))
        #expect(!result.redacted.value.contains("bank"))
        #expect(result.replacements.contains { $0.kind == .sector })
    }

    @Test func hideSectorOffLeavesSectorWords() {
        let result = Anonymiser.apply("The client runs a bank.",
                                      options: AnonymisationOptions(hideSector: false), aliases: [])
        #expect(result.redacted.value.contains("bank"))
    }
}
