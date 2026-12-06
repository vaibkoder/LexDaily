import Foundation

/// Named LexClock because Swift's standard library already has a `Clock` protocol.
/// `calendar`: Asia/Singapore, firstWeekday = 2 (Monday).
public protocol LexClock: Sendable {
    var now: Date { get }
    var calendar: Calendar { get }
}

private func singaporeCalendar() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Singapore")!
    cal.firstWeekday = 2
    cal.locale = Locale(identifier: "en_SG")
    return cal
}

public struct SystemClock: LexClock {
    public init() {}
    public var now: Date { Date() }
    public var calendar: Calendar { singaporeCalendar() }
}

public struct FixedClock: LexClock, Hashable {
    public let now: Date

    public init(_ now: Date) { self.now = now }
    public var calendar: Calendar { singaporeCalendar() }
}
