import Foundation

extension Today {
    /// One line of the feed, for places too small for a card. Same list as Today, same order.
    public struct Line: Equatable, Identifiable, Sendable {
        public var id: String
        public var title: String
        public var line: String
        public var logo: String?
    }

    public func feed(now: Date) -> [Line] {
        let first = interview.map { [Line(id: "interview", title: $0.company, line: "Interview " + Words.when($0.at, now: now), logo: nil)] } ?? []
        return first + sections().flatMap(\.items).map { $0.line(now) }
    }
}

extension Today.Item {
    func line(_ now: Date) -> Today.Line {
        func line(_ title: String, _ text: String, _ logo: String?) -> Today.Line { .init(id: id, title: title, line: text, logo: logo) }
        switch self {
        case .reading(let m): return line(m.person, "Reading it", m.logo)
        case .making(let m): return line(m.title, m.hasFailed ? m.problem.components(separatedBy: ". Tap")[0] : m.isMaking ? m.doing : "In line", m.logo)
        case .line(let l): let h = l.head(wait: nil, linkedin: nil); return line(h.title, h.line, (l.running ?? l.waiting.first)?.logo)
        case .landed(let c): return line(c.title, "Applied", c.logo)
        case .sending(let c): return line(c.title, "Applying", c.logo)
        case .after(let c): return line(c.name, "How did it go?", c.logo)
        case .adders(let l): return line("People to add", l.map(\.companyName).joined(separator: ", "), l.first?.logo)
        case .job(let j), .foldedJob(let j): return line(j.role ?? j.company, j.company, j.logo)
        case .card(let c), .folded(let c):
            switch c.kind {
            case .resume: return line(c.title, c.isReady ? "Ready to apply" : c.rowLine.bad ? c.rowLine.text : c.left > 0 ? "Resume to check" : c.rowLine.text, c.logo)
            case .people: return line(c.companyName, c.foldedLine, c.logo)
            case .followup: return line(c.who ?? c.companyName, c.verb, c.logo)
            default:
                if case .unread? = c.talkStep { return line(c.who ?? c.title, c.newMessage(now), c.logo) }
                return line(c.who ?? c.title, c.foldedLine, c.logo)
            }
        }
    }
}
