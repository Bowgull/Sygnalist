import Foundation

/// An alert the phone sets for itself ahead of time, so it rings with the app closed and the Mac asleep.
public struct Reminder: Equatable, Identifiable, Sendable {
    public var id: String
    public var at: Date
    public var title: String
    public var text: String
    public var company: String      // its key, for the tap
}

extension MacState {
    /// The day before and the hour before every interview with a time. Ones already past are left out.
    public func reminders(now: Date, _ cal: Calendar = .current) -> [Reminder] {
        var out: [Reminder] = []
        for c in companies(at: now) {
            for r in c.rounds where !r.went {
                guard let at = r.at, at > now else { continue }
                let time = Words.clock(at, cal) + (r.who.map { ", with " + $0 } ?? ""), stamp = Int(at.timeIntervalSince1970)
                // The same clock time the day before, also when the clocks change that night.
                if let day = cal.date(byAdding: .day, value: -1, to: at) { out.append(.init(id: "interview-\(c.key)-\(stamp)-day", at: day, title: c.name + " tomorrow", text: time, company: c.key)) }
                out.append(.init(id: "interview-\(c.key)-\(stamp)-hour", at: at - 3600, title: c.name + " in 1 hour", text: time, company: c.key))
            }
        }
        return out.filter { $0.at > now }.sorted { $0.at < $1.at }
    }
}
