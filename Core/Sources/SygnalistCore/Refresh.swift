import Foundation

/// When the widget asks the Mac again, and when the app should tell the widget to redraw.
/// iOS gives a widget about 40 to 70 asks a day, so they go where something is moving.
public enum Refresh {
    public static let busy: TimeInterval = 5 * 60, normal: TimeInterval = 20 * 60, night: TimeInterval = 30 * 60

    /// How long until the next ask. A scan running: 5 min, even at night. 23:00 to 07:00: 30 min.
    /// On an interview's day, up to an hour after it starts: 5 min. Otherwise 20.
    public static func wait(_ state: MacState?, now: Date, _ cal: Calendar = .current) -> TimeInterval {
        guard let s = state else { return normal }
        if s.scan.isRunning { return busy }
        let h = cal.component(.hour, from: now)
        if h >= 23 || h < 7 { return night }
        let day = ([s.interview(now: now)].compactMap { $0 } + s.laterInterviews(now: now)).contains { $0.isToday(now: now, cal) && now < $0.at + 3600 }
        return day ? busy : normal
    }
}

extension MacState {
    /// The same news as `other`: everything but the time the Mac answered. Nil is never the same.
    public func sameNews(as other: MacState?) -> Bool {
        guard var o = other else { return false }
        o.at = at
        return o == self
    }
}
