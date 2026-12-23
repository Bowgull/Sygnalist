import Foundation

/// How long until an interview, on the widget's interview cards. The same rules as the strip's plate:
/// days until the day, a live clock on the day, NOW once it has begun.
public enum TimeLeft: Equatable, Sendable {
    case days(Int)
    case live(Date)          // counts down to this, every second, with no word from the Mac
    case now

    public static func to(_ at: Date, now: Date, _ cal: Calendar = .current) -> TimeLeft {
        if at <= now { return .now }
        let d = Words.days(from: now, to: at, cal)
        return d > 0 ? .days(d) : .live(at)
    }
    /// "DAY" for one, "DAYS" for more.
    public static func unit(_ days: Int) -> String { days == 1 ? "DAY" : "DAYS" }
    /// "13 DAYS", "NOW". Nil for the live clock: only the view can draw that.
    public var words: String? {
        switch self {
        case .days(let d): return "\(d) " + TimeLeft.unit(d)
        case .now: return "NOW"
        case .live: return nil
        }
    }
}

extension Interview {
    /// A story's title: what comes before its first colon. "110 schools: how none left" -> "110 schools".
    public static func title(ofStory story: String) -> String {
        String(story.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    /// The story to open with: the first one's title.
    public var lead: String? { stories.first.map(Interview.title(ofStory:)).flatMap { $0.isEmpty ? nil : $0 } }
    /// The titles of all its stories, empty ones left out.
    public var storyTitles: [String] { stories.map(Interview.title(ofStory:)).filter { !$0.isEmpty } }
    /// It is on this calendar day.
    public func isToday(now: Date, _ cal: Calendar = .current) -> Bool { Words.days(from: now, to: at, cal) == 0 }
    /// "11:30 AM", minutes always.
    public func time(_ cal: Calendar = .current) -> String { Interview.said("h:mm a", at, cal) }
    /// "Tue Jan 5 · 11:30 AM"
    public func dayAndTime(_ cal: Calendar = .current) -> String { Interview.said("EEE MMM d", at, cal) + " · " + time(cal) }

    private static func said(_ format: String, _ at: Date, _ cal: Calendar) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.dateFormat = format
        return f.string(from: at)
    }
}

extension MacState {
    /// The interviews after the next one that still count: up to an hour after each begins, soonest first.
    public func laterInterviews(now: Date = Date()) -> [Interview] { later.filter { $0.at + 3600 > now } }

    /// The company's logo, from its own row: an interview carries none.
    public func logo(of company: String, at now: Date = Date()) -> String? {
        let key = Company.key(company)
        return companies(at: now).first { $0.key == key }?.logo
    }

    /// When the widget's interview cards have to change by themselves, with no word from the Mac: each interview's
    /// midnight (it turns into "today"), its start (the clock turns to NOW) and an hour after (it goes). Only ones after `now`.
    public func interviewTurns(after now: Date, _ cal: Calendar = .current) -> [Date] {
        let all = [interview(now: now)].compactMap { $0 } + laterInterviews(now: now)
        let out = all.flatMap { [cal.startOfDay(for: $0.at), $0.at, $0.at + 3600] }.filter { $0 > now }
        return Array(Set(out)).sorted()
    }
}
