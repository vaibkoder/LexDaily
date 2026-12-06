import Foundation

extension AIPrompt {
    /// Debriefer.followUps: up to two short questions that draw out practice knowhow.
    enum FollowUp {
        static let version = "debrief-followup-1"
        static let maxTokens = 300

        static let system = register + """


        Task: the user is debriefing a matter, known only by its codename. Placeholders such as [CLIENT A] \
        or [AMOUNT] stand for redacted details: keep them as they are and never guess what they hide.
        Ask at most 2 short follow-up questions (each under 25 words) that draw out reusable knowhow: the \
        other side's opening position, what landed, the wording that worked, and why. Do not give legal \
        advice or state any law.
        """

        static let schema = OutputSchema(name: "debrief_followup", schema: object([
            "questions": array(string),
        ]))

        struct Output: Codable { var questions: [String] }

        static func user(codename: String, turns: [DebriefTurn]) -> RedactedText {
            .trusted(transcript(codename: codename, turns: turns) + "\nAsk your follow-up questions.")
        }
    }

    /// The debrief transcript as both debrief prompts send it. Turns are already redacted.
    static func transcript(codename: String, turns: [DebriefTurn]) -> String {
        var s = "<matter codename=\"\(attr(codename))\">\n"
        for t in turns { s += "<turn role=\"\(t.role.rawValue)\">\(t.text.value)</turn>\n" }
        return s + "</matter>"
    }
}
