import Foundation

/// The Lock Screen box: the next interview, far off or on the day. Nothing when there is none.
public struct LockLine: Equatable, Sendable {
    public var head: String          // "Interview", "Interview today"
    public var big: String           // "14 days", "1 hr 42 min"
    public var foot: String          // "Kitepaper · Tue 11:30 AM", "Kitepaper · 11:30 AM"
    public var at: Date
    public var isToday: Bool
    public var place: Place

    /// It drops out once the interview has started: a countdown past zero says nothing true.
    public static func of(_ iv: Interview?, now: Date, _ cal: Calendar = .current) -> LockLine? {
        guard let iv, iv.at > now else { return nil }
        let d = Words.days(from: now, to: iv.at, cal), today = d == 0
        return LockLine(head: today ? "Interview today" : "Interview",
                        big: today ? left(iv.at, now: now) : d == 1 ? "1 day" : "\(d) days",
                        foot: iv.company + " · " + (today ? Words.clock(iv.at, cal) : Words.when(iv.at, now: now, cal)),
                        at: iv.at, isToday: today, place: .company(Company.key(iv.company)))
    }
    /// "1 hr 42 min", "2 hr", "12 min". Rounded up, so it never says 0 before it starts.
    public static func left(_ at: Date, now: Date) -> String {
        let m = max(1, Int((at.timeIntervalSince(now) / 60).rounded(.up)))
        return m < 60 ? "\(m) min" : m % 60 == 0 ? "\(m / 60) hr" : "\(m / 60) hr \(m % 60) min"
    }
    /// When the box has to change by itself, with no word from the Mac: each midnight up to the day,
    /// then every minute on the day, then the start, when it goes. At most `limit` of them.
    public static func changes(_ iv: Interview?, from now: Date, limit: Int = 300, _ cal: Calendar = .current) -> [Date] {
        guard let iv, iv.at > now else { return [now] }
        var out = [now], day = cal.startOfDay(for: now)
        while let next = cal.date(byAdding: .day, value: 1, to: day), next <= iv.at, out.count < limit - 1 { out.append(next); day = next }
        let from = max(now, cal.startOfDay(for: iv.at)).timeIntervalSince1970
        var m = Date(timeIntervalSince1970: (from / 60).rounded(.down) * 60 + 60)      // the next whole minute
        while m < iv.at, out.count < limit - 1 { out.append(m); m = m.addingTimeInterval(60) }
        out.append(iv.at)                                                            // the start always: that's when it goes
        return Array(Set(out)).sorted()
    }
}

/// The scan card on the Lock Screen and in the Dynamic Island. Only what the Mac said: no made-up progress.
public struct ScanCard: Codable, Hashable, Sendable {
    public var done: Bool
    public var board: String?
    public var n: Int
    public var of: Int
    public var found: Int
    public init(done: Bool, board: String?, n: Int, of: Int, found: Int) { self.done = done; self.board = board; self.n = n; self.of = of; self.found = found }

    public var title: String { done ? "Scan done" : "Job scan" }
    public var line: String {
        if done { return found > 0 ? "New jobs are on Today" : "No new jobs this time" }
        return board.map { "Looking at " + $0 } ?? "Starting"
    }
    public var count: String { "\(n) of \(of)" }
    public var share: Double { done ? 1 : of > 0 ? min(1, Double(n) / Double(of)) : 0 }
}

extension Scan {
    /// What the card shows now. Nil when there is nothing to show: no scan, or one that stopped or failed.
    public var card: ScanCard? {
        switch status {
        case .scanning: return ScanCard(done: false, board: step, n: steps.count, of: max(of, steps.count), found: found)
        case .done: return ScanCard(done: true, board: nil, n: steps.count, of: max(of, steps.count), found: found)
        default: return nil
        }
    }
}
