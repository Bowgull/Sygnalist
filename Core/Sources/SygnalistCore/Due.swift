import Foundation

/// Something with a date on it: a take-home, "reply by Friday", a test, a sign-in code. Soonest first.
public struct Due: Decodable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable { case take, reply, test, code, other }
    /// More than 3 days: plain. 1 to 3 days: gold-brown. Under a day: rust with a lit lantern. Under an hour: on top of Today.
    public enum Urgency: Int, Comparable, Sendable {
        case calm, soon, today, now
        public static func < (a: Urgency, b: Urgency) -> Bool { a.rawValue < b.rawValue }
    }
    public var id: String
    public var co: String
    public var name: String
    public var logo: String?
    public var kind: Kind
    public var what: String
    public var from: String?
    public var said: String?
    public var at: Date
    public var url: URL?
    public var code: String?

    enum Key: String, CodingKey { case id, co, name, logo, kind, what, from, said, at, url, code }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        guard let at = c.date(.at), !id.isEmpty else { throw DecodingError.dataCorruptedError(forKey: .at, in: c, debugDescription: "no date") }
        self.at = at
        co = c.soft(String.self, .co) ?? ""
        name = c.soft(String.self, .name).nonEmpty ?? co
        logo = c.soft(String.self, .logo)
        kind = Kind(rawValue: c.soft(String.self, .kind) ?? "") ?? .other
        what = c.soft(String.self, .what).nonEmpty ?? "Due"
        from = c.soft(String.self, .from).nonEmpty
        said = c.soft(String.self, .said).nonEmpty
        url = c.link(.url)
        code = c.soft(String.self, .code).nonEmpty
    }

    public func urgency(_ now: Date) -> Urgency {
        let s = at.timeIntervalSince(now)
        return s < 3600 ? .now : s < 86400 ? .today : s < 3 * 86400 ? .soon : .calm
    }
    /// "12 min", "5 hours", "3 days". Never less than a minute.
    public func left(_ now: Date) -> String {
        let s = at.timeIntervalSince(now)
        if s < 3600 { return "\(max(1, Int((s / 60).rounded(.up)))) min" }
        if s < 86400 { let h = Int((s / 3600).rounded()); return "\(h) " + (h == 1 ? "hour" : "hours") }
        let d = Int((s / 86400).rounded()); return "\(d) " + (d == 1 ? "day" : "days")
    }
    /// Still worth showing: a code only while it works, anything else until two days past.
    public func isLive(_ now: Date) -> Bool { kind == .code || code != nil ? at > now && code != nil : at.addingTimeInterval(2 * 86400) > now }
}

/// When a job was first posted, as far as anyone shows it, and whether it came back.
public struct JobAge: Codable, Equatable, Sendable {
    public var first: Double?
    public var from: String?
    public var reposts: Int?
}
public struct Repost: Codable, Equatable, Sendable {
    public var first: Double?
    public var n: Int?
}

extension Job {
    /// "Reposted, first posted 63 days ago". Nil unless it came back.
    public func repostLine(now: Date) -> String? {
        guard let r = repost else { return nil }
        guard let first = r.first ?? age?.first, first > 0 else { return "Reposted, first posted: unknown" }
        return "Reposted, first posted \(Words.days(from: Date(timeIntervalSince1970: first / 1000), to: now)) days ago"
    }
    /// The longer words on the open card: how old it really is, and how many times it came back.
    public func ageLine(now: Date) -> String? {
        guard let r = repost else { return nil }
        let n = r.n ?? age?.reposts ?? 1
        let again = "Posted again " + (n <= 1 ? "once" : n == 2 ? "twice" : "\(n) times") + " since."
        guard let first = r.first ?? age?.first, first > 0 else { return "First posted: unknown. " + again }
        return "First posted \(Words.days(from: Date(timeIntervalSince1970: first / 1000), to: now)) days ago. " + again
    }
    public func isOld(now: Date) -> Bool {
        guard let first = repost?.first ?? age?.first, first > 0 else { return false }
        return Words.days(from: Date(timeIntervalSince1970: first / 1000), to: now) > 30
    }
}

/// A cover letter, only on a job whose form asks for one.
public struct Cover: Codable, Equatable, Sendable {
    public var ok: Bool?
    public var text: String?
    public var file: Bool?
    public var isApproved: Bool { ok == true }
}

extension Tap {
    /// Done with it. It never comes back.
    public static func due(_ d: Due) -> Tap { Tap("due", ["id": .text(d.id)], title: d.what) }
    /// Yes to this exact cover letter.
    public static func coverOK(_ card: Card) -> Tap? {
        guard let c = card.cover, !c.isApproved, let text = c.text else { return nil }
        return Tap("cover", ["id": .text(card.id)], title: "Cover letter for " + card.title, saw: text)
    }
    /// An interview he knows about that no email told the Mac.
    public enum How: String, CaseIterable, Sendable { case video = "Video", phone = "Phone", inPerson = "In person" }
    public static func addInterview(company: String, who: String, at: Date, how: How, link: String, now: Date = Date()) -> Tap? {
        let co = company.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !co.isEmpty, at > now.addingTimeInterval(-3 * 86400), at < now.addingTimeInterval(180 * 86400) else { return nil }
        return Tap("addiv", ["co": .text(String(co.prefix(60))), "who": .text(String(who.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))),
                             "at": .number(Int(at.timeIntervalSince1970 * 1000)), "how": .text(how.rawValue),
                             "link": .text(how == .phone ? "" : String(link.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)))],
                   title: "Interview with " + co)
    }
}
