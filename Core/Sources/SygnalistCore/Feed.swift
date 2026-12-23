import Foundation

/// Where a tap on a widget row lands in the app.
public enum Place: Equatable, Sendable {
    case card(String), questions(String), job(String), company(String), today
    public var url: URL {
        var c = URLComponents(); c.scheme = "sygnalist"
        switch self {
        case .card(let id): c.host = "card"; c.path = "/" + id
        case .questions(let id): c.host = "questions"; c.path = "/" + id
        case .job(let id): c.host = "job"; c.path = "/" + id
        case .company(let key): c.host = "company"; c.path = "/" + key
        case .today: c.host = "today"
        }
        return c.url!
    }
    public init?(_ url: URL) {
        guard url.scheme == "sygnalist" else { return nil }
        let id = String(url.path.dropFirst())
        switch url.host {
        case "card" where !id.isEmpty: self = .card(id)
        case "questions" where !id.isEmpty: self = .questions(id)
        case "job" where !id.isEmpty: self = .job(id)
        case "company" where !id.isEmpty: self = .company(id)
        case "today": self = .today
        default: return nil
        }
    }
}

extension Today {
    /// One line of the feed, for places too small for a card. Same list as Today, same order.
    public struct Line: Equatable, Identifiable, Sendable {
        public var id: String
        public var title: String
        public var line: String
        public var logo: String?
        public var place = Place.today
        public var acts: [Act] = []
    }
    /// A key beside a line.
    public struct Act: Equatable, Sendable {
        public enum Kind: Sendable { case open, approve, add, accept, apply, resume, pass, skip }
        public var kind: Kind
        public var tap: Tap
        public init(kind: Kind, tap: Tap) { self.kind = kind; self.tap = tap }
        public var word: String {
            switch kind {
            case .open: return "Open"
            case .approve: return "Approve"
            case .add: return "Add"
            case .accept: return "Accept"
            case .apply: return "Apply"
            case .resume: return "Resume"
            case .pass: return "Pass"
            case .skip: return "Skip"
            }
        }
        public var isNo: Bool { kind == .pass || kind == .skip }
    }
    /// The longest message a widget shows whole. He never says yes there to one he can't read to the end.
    public static let readable = 90

    /// - Parameter acting: a place with keys. Companies with people to add get a line each there, not one row of logos.
    public func feed(now: Date, acting: Bool = false) -> [Line] {
        let first = interview.map { [Line(id: "interview", title: $0.company, line: "Interview " + Words.when($0.at, now: now), logo: interviewLogo, place: .company(Company.key($0.company)))] } ?? []
        return first + sections(now: now).flatMap(\.items).flatMap { item -> [Line] in
            if acting, case .adders(let l) = item { return l.map { Item.card($0).line(now, acting: true) } }
            return [item.line(now, acting: acting)]
        }
    }
}

extension Today.Item {
    func line(_ now: Date, acting: Bool = false) -> Today.Line {
        func line(_ title: String, _ text: String, _ logo: String?, _ place: Place, _ acts: [(Today.Act.Kind, Tap?)] = []) -> Today.Line {
            .init(id: id, title: title, line: text, logo: logo, place: place, acts: acting ? acts.compactMap { k, t in t.map { .init(kind: k, tap: $0) } } : [])
        }
        switch self {
        case .reading(let m): return line(m.person, "Reading it", m.logo, .today)
        case .due(let d): return line(d.name, d.what + ", " + (d.code != nil ? "works " + d.left(now) : d.left(now) + " left"), d.logo, .company(d.co))
        case .making(let m): return line(m.title, m.hasFailed ? m.problem : m.isMaking ? m.doing : "In line", m.logo, .company(Company.key(m.company)))
        case .line(let l): let h = l.head(wait: nil, linkedin: nil); return line(h.title, h.line, (l.running ?? l.waiting.first)?.logo, .today)
        case .landed(let c): return line(c.title, "Applied", c.logo, .company(c.companyKey))
        case .sending(let c): return line(c.title, "Applying", c.logo, .company(c.companyKey))
        case .after(let c): return line(c.name, "How did it go?", c.logo, .company(c.key))
        case .adders(let l): return line("People to add", l.map(\.companyName).joined(separator: ", "), l.first?.logo, .today)
        case .job(let j), .foldedJob(let j): return line(j.role ?? j.company, j.company, j.logo, .job(j.id), [(.resume, .apply(j)), (.skip, .skip(j))])
        case .card(let c), .folded(let c):
            switch c.kind {
            case .resume:
                let toAnswer = c.questionsWord != nil && c.ok?.answers != true
                return line(c.title, c.isReady ? "Ready to apply" : c.rowLine.bad ? c.rowLine.text : c.left > 0 ? "Resume to check" : c.rowLine.text, c.logo, toAnswer ? .questions(c.id) : .card(c.id), [(.apply, c.isReady ? .applyForMe(c) : nil)])
            case .people:
                if acting, let i = c.people?.firstIndex(where: { ["ready", "failed"].contains($0.state ?? "") }), let p = c.people?[i] {
                    return line(p.name, [p.title?.components(separatedBy: " at ")[0].trimmed, c.companyName].compactMap { $0 }.joined(separator: " at "), c.logo, .card(c.id), [(.add, .person(c, i, add: true)), (.pass, .person(c, i, add: false))])
                }
                return line(c.companyName, c.foldedLine, c.logo, .card(c.id))
            case .invite: return line(c.who ?? c.title, c.foldedLine, c.logo, .card(c.id), [(.accept, .invite(c, accept: true)), (.pass, .invite(c, accept: false))])
            default:
                let who = c.who ?? c.title
                switch c.talkStep {
                case .unread?: return line(who, c.newMessage(now), c.logo, .card(c.id), [(.open, .open(c))])
                case .sending?: return line(who, "Sending", c.logo, .card(c.id))
                case .approve? where acting && (c.draft ?? "").count <= Today.readable: return line(who, "You: " + (c.draft ?? ""), c.logo, .card(c.id), [(.approve, .approve(c))])
                default: return line(who, c.kind == .followup ? c.verb : c.foldedLine, c.logo, .card(c.id))
                }
            }
        }
    }
}
