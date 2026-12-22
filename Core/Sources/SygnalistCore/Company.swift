import Foundation

/// One company, with everything about it in one place, however many of its jobs he is in.
public struct Company: Equatable, Identifiable, Sendable {
    /// Where its interviews stand. The one that counts is the first not over yet.
    public enum Now: Equatable, Sendable {
        case none
        case open        // asked in, no time yet
        case soon        // a time ahead, or begun within the hour
        case how         // just over: how did it go?
        case wait        // their move
    }

    public var key: String
    public var name: String
    public var role: String
    public var logo: String?
    public var at: Date?                 // the last thing that moved
    public var stage: String             // "" when it is not in the pipeline yet
    public var isTalk = false            // no application, but someone there is talking to him
    public var row: PipelineRow?
    public var needs: [Card]
    public var folk: [Folk]
    public var letters: [Letter]
    public var making: Making?
    public var rounds: [Round]
    public var number = 0                // which interview counts now, from 1
    public var now = Now.none
    public var id: String { key }

    public var current: Round? { rounds[safe: number - 1] }
    /// Ones who did more than get asked.
    public var inside: [Folk] { folk.filter { $0.state != .asked } }

    /// As the Mac keys a company.
    public static func key(_ name: String) -> String {
        String(name.lowercased().unicodeScalars.filter { ("a"..."z").contains($0) || ("0"..."9").contains($0) }.map(Character.init))
    }

    mutating func count(_ time: Date) {
        guard !rounds.isEmpty else { number = 0; now = .none; return }
        number = (rounds.firstIndex { !$0.went } ?? rounds.count - 1) + 1
        let r = rounds[number - 1]
        now = r.went ? .wait : r.at == nil ? .open : r.at! + 3600 > time ? .soon : .how
    }

    /// Stops on its trail: Resume, Applied, Interview, Offer.
    public static let steps = ["Resume", "Applied", "Interview", "Offer"]
    public var step: Int {
        switch stage {
        case "gettingReady", "readyForYou": return 0
        case "interview", "booked": return 2
        case "offer": return 3
        default: return 1
        }
    }

    /// Two weeks of nothing: applied and nobody there answered, or a talk that stopped. A talk with no day on record is old.
    public func isQuiet(_ time: Date) -> Bool {
        if isTalk { return needs.isEmpty && making == nil && at.map { Words.days(from: $0, to: time) >= 14 } != false }
        return stage == "applied" && Words.days(from: at ?? time, to: time) >= 14 && needs.isEmpty && inside.isEmpty
    }
    /// Something here is on him.
    public var isHisMove: Bool { needs.contains { !$0.isSending } || now == .how || now == .open }
}

extension MacState {
    /// The furthest along leads.
    static let stageOrder = ["offer", "booked", "interview", "readyForYou", "gettingReady", "confirmed", "applied"]

    public func companies(at time: Date = Date()) -> [Company] {
        var out: [Company] = [], place: [String: Int] = [:]
        for stage in MacState.stageOrder {
            for row in pipeline.stages[stage] ?? [] {
                let key = Company.key(row.company)
                if let i = place[key] {
                    if let role = row.role.nonEmpty, !out[i].role.components(separatedBy: ", ").contains(role) {
                        out[i].role += (out[i].role.isEmpty ? "" : ", ") + role
                    }
                    continue
                }
                place[key] = out.count
                var c = company(key, row.company, time)
                c.role = row.role ?? ""; c.logo = row.logo; c.at = row.at; c.stage = stage; c.row = row; c.rounds = row.rounds
                c.count(time)
                out.append(c)
            }
        }
        // A conversation makes a company too: someone there said yes, was written to, wrote, or asked to connect.
        func talk(_ key: String, _ name: String, _ logo: String?) {
            guard !key.isEmpty, place[key] == nil else { return }
            place[key] = out.count
            var c = company(key, name, time)
            c.isTalk = true; c.role = "No application yet"; c.logo = logo
            c.at = (c.folk.compactMap { $0.answered ?? $0.back ?? $0.wrote ?? $0.yes } + c.needs.compactMap { $0.at.flatMap { $0 > 0 ? Date(timeIntervalSince1970: $0 / 1000) : nil } }).max()
            out.append(c)
        }
        for p in folk where p.state != .asked { talk(p.home, p.company, p.logo) }
        for c in needs where c.isFromAPerson { talk(c.companyKey, c.companyName, c.logo) }
        for m in preparing where m.read == true { talk(Company.key(m.company), m.company, m.logo) }
        return out
    }

    /// One company's page. A card can be about a company that isn't in the pipeline yet: its page still opens.
    public func company(_ key: String, at time: Date = Date()) -> Company? {
        if let c = companies(at: time).first(where: { $0.key == key }) { return c }
        // Nor does it close while the Mac has that card.
        let card = needs.first { $0.companyKey == key }, making = preparing.first { Company.key($0.company) == key }
        guard let name = card?.companyName ?? making?.company else { return nil }
        var c = company(key, name, time)
        c.role = card?.role ?? ""; c.logo = card?.logo ?? making?.logo
        return c
    }

    private func company(_ key: String, _ name: String, _ time: Date) -> Company {
        Company(key: key, name: name, role: "", logo: nil, at: nil, stage: "", row: nil,
                needs: MacState.ranked(needs.filter { $0.companyKey == key }), folk: folk.filter { $0.home == key }, letters: letters.filter { $0.co == key },
                making: preparing.first { Company.key($0.company) == key }, rounds: [])
    }
}

// MARK: - The pipeline screen

public struct Trail: Equatable, Sendable {
    public enum Pick: String, CaseIterable, Sendable {
        case all = "All", mine = "Your move", people = "Connections"
        public func takes(_ c: Company) -> Bool {
            switch self {
            case .all: return true
            case .mine: return c.isHisMove
            case .people: return !c.inside.isEmpty
            }
        }
    }
    public struct Leg: Equatable, Identifiable, Sendable {
        public var title: String
        public var lit: Bool
        public var companies: [Company] = []
        public var count: Int { companies.count }
        public var id: String { title }
    }
    public var legs: [Leg]
    public var quiet: [Company]

    /// Every company on one trail, the closest to a job at the top.
    public init(_ all: [Company], now: Date) {
        let moving = all.filter { !$0.isQuiet(now) }
        // No Talking leg: messaging someone is outreach, not a stage. Those companies are found by name and in Your move.
        func leg(_ title: String, _ stages: [String], lit: Bool) -> Leg {
            Leg(title: title, lit: lit, companies: moving.enumerated().filter { stages.contains($0.element.stage) }
                .sorted { ($0.element.at ?? .distantPast, $1.offset) > ($1.element.at ?? .distantPast, $0.offset) }.map(\.element))
        }
        legs = [leg("Offer", ["offer"], lit: true), leg("Interview", ["booked", "interview"], lit: true),
                leg("Getting ready", ["readyForYou", "gettingReady"], lit: true),
                leg("Applied", ["applied", "confirmed"], lit: false)]
            .filter { $0.count > 0 }
        quiet = all.filter { $0.isQuiet(now) }
    }

    /// By company, role or person.
    public static func find(_ text: String, in all: [Company]) -> [Company] {
        guard let f = text.trimmed?.lowercased() else { return all }
        return all.filter { ([$0.name, $0.role] + $0.folk.map(\.name)).joined(separator: " ").lowercased().contains(f) }
    }
}

/// The line under a company that says what is going on.
public struct CompanyLine: Equatable, Sendable {
    public enum Tone: Sendable { case his, person, plain }
    public var text: String
    public var tone: Tone
    public init(text: String, tone: Tone) { self.text = text; self.tone = tone }
}

extension Company {
    public func interviewLine(_ time: Date) -> CompanyLine? {
        switch now {
        case .none: return nil
        case .soon: return CompanyLine(text: Words.when(current?.at ?? time, now: time) + (current?.who.map { ", with " + $0 } ?? ""), tone: .his)
        case .open: return CompanyLine(text: "No time yet", tone: .his)
        case .how: return CompanyLine(text: "How did it go?", tone: .his)
        case .wait: return CompanyLine(text: "Waiting to hear" + (current?.at.map { ", " + Words.since($0, now: time) } ?? ""), tone: .plain)
        }
    }

    public func line(_ time: Date, find: String = "") -> CompanyLine? {
        let f = find.trimmed?.lowercased()
        let hit = f != nil ? (name.lowercased().contains(f!) ? nil : folk.first { $0.name.lowercased().contains(f!) }) : nil
        if let hit { return CompanyLine(text: hit.name + ". " + hit.stands(time), tone: .person) }
        if let first = needs.first { return CompanyLine(text: first.verb + (needs.count > 1 ? ", \(needs.count - 1) more to do" : ""), tone: .his) }
        if let making { return CompanyLine(text: making.doing, tone: .person) }
        if let p = inside.first { return CompanyLine(text: Words.first(p.name) + ": " + p.stands(time).lowercasedFirst, tone: .person) }
        if let viewed = row?.viewed, number == 0 { return CompanyLine(text: "Opened your application " + Words.since(viewed, now: time), tone: .person) }
        return nil
    }

    public struct Moment: Equatable, Identifiable, Sendable {
        public enum Kind: Sendable { case plain, person, big }
        public var id: Int
        public var at: Date
        public var text: String
        public var kind = Kind.plain
        public var them: String?
        public var me: String?
        public var cv: String?
    }

    /// So far: everything that happened, newest first.
    public func story(_ time: Date) -> [Moment] {
        var o: [Moment] = []
        func add(_ at: Date?, _ text: String, _ kind: Moment.Kind = .plain, them: String? = nil, me: String? = nil, cv: String? = nil) {
            if let at { o.append(Moment(id: o.count, at: at, text: text, kind: kind, them: them, me: me, cv: cv)) }
        }
        for p in folk {
            let f = Words.first(p.name)
            add(p.asked, "You asked \(p.name) to connect")
            add(p.yes, "\(f) connected", .person)
            if let text = p.text { add(p.wrote, "You wrote to \(f)", me: text) }
            // Their message is already on the card that waits for his answer.
            if !needs.contains(where: { $0.who == p.name && $0.wrote != nil }) { add(p.back, "\(f) wrote back", .big, them: p.reply) }
            if let answer = p.answer { add(p.answered, "You answered \(f)", me: answer) }
        }
        for l in letters { add(l.at, "Email from \(l.from)", .big, them: l.text) }
        if !stage.isEmpty, step > 0 { add(row?.sent ?? at, "You applied", .big, cv: row?.cv) }
        add(row?.viewed, "They opened your application", .person)
        for (i, r) in rounds.enumerated() where r.at.map({ $0 < time }) == true { add(r.at, "Interview \(i + 1)" + (r.who.map { " with " + $0 } ?? ""), .big) }
        return o.sorted { ($0.at, -$0.id) > ($1.at, -$1.id) }
    }
}

extension MacState {
    /// Everyone who is more than asked. Whoever wrote last is waiting on him, so they come first.
    public var connections: [Folk] {
        folk.filter { $0.state != .asked }.enumerated().sorted { a, b in
            let x = a.element, y = b.element
            if (x.state == .back) != (y.state == .back) { return x.state == .back }
            return (x.last ?? .distantPast, b.offset) > (y.last ?? .distantPast, a.offset)
        }.map(\.element)
    }
}

extension Folk {
    /// When something last happened with them.
    public var last: Date? { state == .back ? back : answered ?? wrote ?? yes }
    /// They wrote last.
    public var isHisMove: Bool { state == .back }
    /// "Recruiter at Tidewhistle". Their own title may name the company already.
    public var place: String { [title?.components(separatedBy: " at ")[0].trimmed, company].compactMap { $0 }.joined(separator: " at ") }
    /// "Connected 3 days ago"
    public func stands(_ time: Date) -> String {
        func with(_ word: String, _ day: Date?) -> String { word + (day.map { " " + Words.since($0, now: time) } ?? "") }
        switch state {
        case .asked: return with("Asked", asked)
        case .yes: return with("Connected", yes)
        case .wrote: return with("You wrote", answered ?? wrote)
        case .back: return with("Wrote back", back)
        }
    }
}

extension Card {
    /// What it wants from him, on the pipeline's rows.
    public var verb: String {
        if isSending { return "Applying" }
        if isAtComputer { return "Finish at your computer" }
        let name = Words.first(who ?? companyName)
        switch kind {
        case .reply: return "Answer " + name
        case .accepted: return "Say hello to " + name
        case .invite: return name + " wants to connect"
        case .people: return "Pick someone to add"
        case .resume: return "Check your resume"
        case .followup: return "Thank " + (who.map(Words.first) ?? "them")
        case .prep, .other: return line.nonEmpty ?? "Needs you"
        }
    }
}

extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
