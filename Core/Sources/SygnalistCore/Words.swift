import Foundation

/// Times and facts, said short.
public enum Words {
    /// "$75,000 to $90,000" -> "$75-90K". Anything it can't read stays as the posting said it.
    public static func pay(_ text: String?) -> String {
        guard let text = text.nonEmpty, text.lowercased().hasPrefix("no pay") == false else { return "No pay posted" }
        let number = #"\$\s?([\d,]{5,})"#
        guard let re = try? NSRegularExpression(pattern: number + #"(?:\.\d+)?(?:\s*(?:to|-|–)\s*\$?\s?([\d,]{5,}))?"#),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return text }
        func k(_ i: Int) -> Int? {
            Range(m.range(at: i), in: text).flatMap { Double(text[$0].replacingOccurrences(of: ",", with: "")) }.map { Int(($0 / 1000).rounded()) }
        }
        guard let low = k(1) else { return text }
        return k(2).map { "$\(low)-\($0)K" } ?? "$\(low)K"
    }

    /// "Remote, Canada" -> "Remote", "Springfield (hybrid, 2 days)" -> "Springfield".
    public static func place(_ text: String?) -> String? {
        guard let text = text?.replacingOccurrences(of: #"\s*\(.*?\)"#, with: "", options: .regularExpression).trimmed else { return nil }
        return text.range(of: #"^remote,?\s*canada$"#, options: [.regularExpression, .caseInsensitive]) != nil ? "Remote" : text
    }

    /// How he would get in, the best clue there is.
    public enum Way: Equatable, Sendable { case easy, slow, site
        public var word: String { self == .easy ? "Easy Apply" : self == .slow ? "Needs an account" : "On their site" }
    }
    public static func way(_ how: String?) -> Way? {
        guard let h = how?.trimmed?.lowercased(), h != "none" else { return nil }
        return h.contains("easy apply") ? .easy : h.contains("workday") || h.contains("account") ? .slow : .site
    }

    /// "2d" -> "2d ago". Anything else as it is.
    public static func posted(_ text: String?) -> String? {
        guard let text = text.nonEmpty else { return nil }
        return text.range(of: #"^\d+[hdw]$"#, options: .regularExpression) != nil ? text + " ago" : text
    }

    public static func first(_ name: String) -> String { name.split(separator: " ").first.map(String.init) ?? name }
    public static func initials(_ name: String) -> String { name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined() }

    // MARK: Days, by the phone's own calendar

    public static func days(from a: Date, to b: Date, _ cal: Calendar = .current) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }

    /// "today", "yesterday", "5 days", "3 weeks", "2 months"
    public static func ago(_ at: Date, now: Date, _ cal: Calendar = .current) -> String {
        let d = days(from: at, to: now, cal)
        if d <= 0 { return "today" }
        if d == 1 { return "yesterday" }
        return d < 14 ? "\(d) days" : d < 60 ? "\(d / 7) weeks" : "\(d / 30) months"
    }
    /// "4 min ago", "3 h ago", then days
    public static func minutes(_ at: Date, now: Date, _ cal: Calendar = .current) -> String {
        let m = max(0, Int(now.timeIntervalSince(at) / 60))
        return m < 1 ? "just now" : m < 60 ? "\(m) min ago" : m < 1440 ? "\(m / 60) h ago" : since(at, now: now, cal)
    }
    /// "5 days ago"
    public static func since(_ at: Date, now: Date, _ cal: Calendar = .current) -> String {
        ago(at, now: now, cal) + (days(from: at, to: now, cal) < 2 ? "" : " ago")
    }

    /// "Today 2 PM", "Tue 10:30 AM"
    public static func when(_ at: Date, now: Date, _ cal: Calendar = .current) -> String {
        (days(from: now, to: at, cal) == 0 ? "Today" : said("EEE", at, cal)) + " " + clock(at, cal)
    }
    public static func clock(_ at: Date, _ cal: Calendar = .current) -> String {
        said(cal.component(.minute, from: at) == 0 ? "h a" : "h:mm a", at, cal)
    }
    /// "Tuesday, Dec 23", a heading over that day's times.
    public static func longDay(_ at: Date, _ cal: Calendar = .current) -> String { said("EEEE, MMM d", at, cal) }
    /// "Tuesday"
    public static func weekday(_ at: Date, _ cal: Calendar = .current) -> String { said("EEEE", at, cal) }
    /// "Dec 4"
    public static func day(_ at: Date, _ cal: Calendar = .current) -> String { said("MMM d", at, cal) }

    private static func said(_ format: String, _ at: Date, _ cal: Calendar) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.dateFormat = format
        return f.string(from: at)
    }

    /// How far off the interview is, for the board: "3 DAYS", "1H 42M", "12 MIN", "NOW".
    public static func countdown(to at: Date, now: Date, _ cal: Calendar = .current) -> String {
        guard at > now else { return "NOW" }
        let d = days(from: now, to: at, cal)
        if d > 0 { return d == 1 ? "1 DAY" : "\(d) DAYS" }
        let minutes = Int((at.timeIntervalSince(now) / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60)H \(minutes % 60)M" : "\(minutes) MIN"
    }

    /// The same, for VoiceOver: "1 hour 42 minutes".
    public static func spoken(_ board: String) -> String {
        guard let re = try? NSRegularExpression(pattern: #"^(\d+)H (\d+)M$"#),
              let m = re.firstMatch(in: board, range: NSRange(board.startIndex..., in: board)),
              let h = Range(m.range(at: 1), in: board), let n = Range(m.range(at: 2), in: board) else {
            return board.lowercased().replacingOccurrences(of: "min", with: "minutes")
        }
        return "\(board[h]) hours \(board[n]) minutes"
    }

    /// "2:05" since it began.
    public static func timer(_ from: Date, now: Date) -> String {
        let s = max(0, Int(now.timeIntervalSince(from)))
        return "\(s / 60):" + (s % 60 < 10 ? "0" : "") + "\(s % 60)"
    }
}
