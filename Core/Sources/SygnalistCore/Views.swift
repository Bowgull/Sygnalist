import Foundation

/// What Today shows, worked out once for the app, the widget and Siri.
public struct Today: Equatable, Sendable {
    /// Pinned on top.
    public var interview: Interview?
    /// The interview company's logo, from its own row: the interview itself carries none.
    public var interviewLogo: String?
    /// It is today: the clock shows.
    public var isInterviewDay = false
    // Then what waits, a real person first.
    public var reading: [Making] = []    // a new message he opened, the Mac is on it
    public var people: [Card] = []       // reply, accepted, invite
    public var after: [Company] = []     // an interview just ended: how did it go?
    public var prep: [Card] = []
    public var followUps: [Card] = []
    public var toAdd: [Card] = []
    public var other: [Card] = []        // a kind this app doesn't know: a plain row
    public var ready: [Card] = []
    public var check: [Card] = []
    public var own: [Card] = []
    public var sending: [Card] = []
    public var making: [Making] = []
    public var line: WorkLine?           // with this there is one card for all the Mac's work, and only what stopped keeps its row
    public var jobs: [Job] = []
    public var due: [Due] = []
    public var applied = 0
    public var confirmed = 0

    public init() {}
    public var waiting: Int { people.count + after.count + prep.count + followUps.count + toAdd.count + other.count + ready.count + check.count + own.count }
    public var isClear: Bool { interview == nil && waiting == 0 && due.isEmpty && sending.isEmpty && making.isEmpty && line == nil && reading.isEmpty && jobs.isEmpty }

    /// What he has opened himself. Empty is fine: the first of each kind is laid out.
    public struct Opened: Equatable, Sendable {
        public var person: String?, adder: String?, job: String?
        public var adders = false        // the row of logos is open
        public init() {}
    }
    /// One row or card of the list.
    public enum Item: Equatable, Identifiable, Sendable {
        case reading(Making), after(Company), landed(Card), sending(Card), making(Making), line(WorkLine)
        case card(Card), folded(Card)       // laid out, or one line that lays it out
        case adders([Card])                 // companies with people to add, as one row of logos
        case job(Job), foldedJob(Job)
        case due(Due)
        public var id: String {
            switch self {
            case .due(let d): return "due " + d.id
            case .reading(let m), .making(let m): return "making " + m.id
            case .card(let c), .folded(let c), .sending(let c): return "card " + c.id
            case .adders: return "adders"
            case .line: return "line"
            case .landed(let c): return "landed " + c.id
            case .after(let c): return "after " + c.key
            case .job(let j), .foldedJob(let j): return "job " + j.id
            }
        }
    }
    public struct Section: Equatable, Identifiable, Sendable {
        public var title: String
        public var items: [Item]
        public var count: Int
        public var id: String { title }
    }

    /// Which one of a kind is laid out: the one he opened, and once that is gone the next in line.
    public static func laidOut(_ ids: [String], opened: String?) -> String? { opened.flatMap { ids.contains($0) ? $0 : nil } ?? ids.first }

    /// The whole order of Today under the interview, and the only place it is decided. The screen just draws it.
    /// - Parameters:
    ///   - pending: ids of cards counting down. They stay laid out, and so does one that is sending.
    ///   - landed: applications that went out moments ago.
    public func sections(opened: Opened = Opened(), pending: Set<String> = [], landed: [Card] = [], now: Date = Date()) -> [Section] {
        func section(_ title: String, _ items: [Item], _ count: Int? = nil) -> Section { Section(title: title, items: items, count: count ?? items.count) }
        func isUnread(_ c: Card) -> Bool { if case .unread? = c.talkStep { return true }; return false }
        func isGoing(_ c: Card) -> Bool { pending.contains(c.id) || c.send?.state != nil }
        let person = Today.laidOut(people.filter { !isUnread($0) && !isGoing($0) }.map(\.id), opened: opened.person)
        let adder = Today.laidOut(toAdd.map(\.id), opened: opened.adder), job = Today.laidOut(jobs.map(\.id), opened: opened.job)
        let add: [Item] = toAdd.count < 2 ? toAdd.map(Item.card) : opened.adders ? toAdd.map { $0.id == adder || isGoing($0) ? .card($0) : .folded($0) } : [.adders(toAdd)]
        let work = section("Working on it", landed.map(Item.landed) + (line.map { [.line($0)] } ?? []) + sending.map(Item.sending) + making.map(Item.making), sending.count + making.count + (line?.rows.count ?? 0))
        // Due soon sits above the work and what's ready. Under an hour, it goes on top of everything.
        let due = section("Due soon", self.due.map(Item.due)), top = self.due.contains { $0.urgency(now) == .now }
        var l: [Section] = [
            section("Needs you", reading.map(Item.reading) + people.map { isUnread($0) || isGoing($0) || $0.id == person ? .card($0) : .folded($0) } + after.map(Item.after)),
            section("Prep", prep.map(Item.card)),
            section("People", followUps.map(Item.card) + add, followUps.count + toAdd.count),
            section("Also", other.map(Item.card)),
            line == nil ? section("", []) : work,       // where he can reach it. With nothing in line, what stopped stays at the end
            section("Ready to apply", ready.map(Item.card)),
            section("Resumes to check", check.map(Item.card)),
            section("Yours to send", own.map(Item.card)),
            line == nil ? work : section("", []),
            section("New jobs", jobs.map { $0.id == job ? .job($0) : .foldedJob($0) }),
        ].filter { !$0.items.isEmpty }
        if !due.items.isEmpty {
            let at = top ? 0 : l.firstIndex { ["Working on it", "Ready to apply", "Resumes to check", "Yours to send", "New jobs"].contains($0.title) } ?? l.count
            l.insert(due, at: at)
        }
        return l
    }
}

extension MacState {
    /// The widget's list. The next one moves up when he acts on one.
    public static let widgetJobs = 8

    static func rank(_ c: Card) -> Int {
        switch c.kind {
        case .reply, .accepted, .invite: return 0
        case .prep: return 1
        case .followup: return 2
        case .people: return 3
        case .resume: return 4
        case .other: return 5
        }
    }
    /// By kind. Inside a kind the Mac's order stays.
    static func ranked(_ l: [Card]) -> [Card] { l.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element) }

    /// - Parameter open: the resume row he has unfolded and the group it was in. It stays there, so it never jumps
    ///   away while he is approving it.
    public func today(now: Date = Date(), open: (id: String, group: ResumeGroup)? = nil) -> Today {
        var t = Today()
        t.interview = interview(now: now)
        t.isInterviewDay = t.interview.map { Words.days(from: now, to: $0.at) == 0 } ?? false
        let all = companies(at: now)
        t.interviewLogo = t.interview.flatMap { iv in all.first { $0.key == Company.key(iv.company) }?.logo }
        t.after = all.filter { $0.now == .how }
        for card in needs where !card.isAtComputer {
            switch card.kind {
            case .reply, .accepted, .invite: t.people.append(card)
            case .prep: t.prep.append(card)
            case .followup: t.followUps.append(card)
            case .people: t.toAdd.append(card)
            case .other: t.other.append(card)
            case .resume where card.isSending: if line == nil || card.apply?.sure == true { t.sending.append(card) }
            case .resume:
                switch open?.id == card.id ? open!.group : card.group {
                case .ready: t.ready.append(card)
                case .check: t.check.append(card)
                case .own: t.own.append(card)
                }
            }
        }
        t.reading = preparing.filter { $0.read == true && !$0.hasFailed }
        t.making = preparing.filter { $0.hasFailed || $0.read != true && line == nil }
        t.line = line
        t.jobs = fresh
        t.due = due.filter { $0.isLive(now) }
        t.applied = pipeline.counts["applied"] ?? 0
        t.confirmed = pipeline.counts["confirmed"] ?? 0
        return t
    }

    /// The interview, until an hour after it starts.
    public func interview(now: Date = Date()) -> Interview? { next.flatMap { $0.at + 3600 > now ? $0 : nil } }

    /// Applications the Mac was sending in `old` that are out now.
    public func landed(since old: MacState) -> [Card] {
        old.needs.filter { was in
            was.isSending && !needs.contains { $0.id == was.id } && ["applied", "confirmed"].contains { stage in
                (pipeline.stages[stage] ?? []).contains { $0.id == was.id || Company.key($0.company) == was.companyKey }
            }
        }
    }

    /// "You applied here 3 days ago", on a new job at a company he is already in with.
    public func past(_ job: Job, now: Date = Date()) -> String? {
        let key = Company.key(job.company)
        guard let c = companies(at: now).first(where: { $0.key == key }), !c.isTalk, c.step > 0 else { return nil }
        return "You applied here" + ((c.row?.sent ?? c.at).map { " " + Words.since($0, now: now) } ?? "")
    }

    /// Why something he tapped is still waiting, in the Mac's words.
    public func waitReason(linkedin: Bool) -> String? { queueWait ?? (linkedin ? linkedinWait : nil) }

    /// The state as it will be once the Mac has these taps, so a tap shows at once.
    public func applying(_ taps: [Tap], now: Date = Date()) -> MacState {
        var s = self
        for t in taps where t.due <= now { s.apply(t) }
        return s
    }

    private mutating func apply(_ t: Tap) {
        let i = needs.firstIndex { $0.id == t.about }, what = t.text("what")
        switch t.path {
        case "apply":
            guard let j = fresh.firstIndex(where: { $0.id == t.about }) else { return }
            let job = fresh.remove(at: j)
            if !preparing.contains(where: { $0.id == job.id }) {
                preparing.append(Making(id: job.id, title: job.company, kind: "resume", status: "queued", logo: job.logo))
            }
            join("resume", job.id, job.company, job.role, job.logo)
        case "line": line?.apply(what, t.about); if line?.rows.isEmpty == true { line = nil }
        case "skip": fresh.removeAll { $0.id == t.about }
        case "scan": if !scan.isRunning { scan.status = .scanning; scan.started = t.at; scan.stopping = false }
        case "stop": if scan.isRunning { scan.stopping = true }
        case "act": needs.removeAll { $0.id == t.about }; preparing.removeAll { $0.id == t.about }
        case "approve": if let i, needs[i].send?.isBusy != true { needs[i].send = .init(state: "queued") }
        case "applyforme": if let i, !needs[i].isSending { needs[i].apply = .init(state: "queued"); join("apply", needs[i].id, needs[i].title, needs[i].role, needs[i].logo) }
        case "atcomputer": if let i { needs[i].computer = .init(state: "queued") }
        case "okresume": if let i { needs[i].ok = .init(pdf: true, answers: needs[i].ok?.answers) }
        case "okanswers":
            guard let i, let texts = t.list("texts"), texts.count == needs[i].answers?.count else { return }
            for n in texts.indices { needs[i].answers![n].a = texts[n]; needs[i].answers![n].guess = nil; needs[i].answers![n].why = nil }
            needs[i].ok = .init(pdf: needs[i].ok?.pdf, answers: true)
            needs[i].sha = .init(pdf: needs[i].sha?.pdf, answers: nil)      // the next yes waits until the Mac has these
        case "change": if let i { needs[i].draft = t.text("text") }
        case "due": due.removeAll { $0.id == t.about }
        case "cover": if let i, needs[i].cover?.text == t.saw { needs[i].cover?.ok = true }
        case "slot": if let i, let ms = t.number("at") { needs[i].draft = t.text("text"); needs[i].slot = Date(timeIntervalSince1970: Double(ms) / 1000) }
        case "person":
            guard let i, let n = t.number("i"), let p = needs[i].people?[safe: n], ["ready", "failed"].contains(p.state ?? "") else { return }
            needs[i].people![n].state = what == "add" ? "queued" : "no"
            if needs[i].people!.allSatisfy({ ["no", "sent"].contains($0.state ?? "") }) { needs.remove(at: i) }
        case "invite":
            guard let i else { return }
            if what == "accept" { needs[i].send = .init(state: "queued") } else { needs.remove(at: i) }
        case "retry":
            // Open on a message: the card moves to what the Mac is working on, as it will there.
            if let i {
                let c = needs.remove(at: i)
                preparing.append(Making(id: c.id, title: c.title, kind: c.word, status: "queued", logo: c.logo, read: c.unread))
            } else if let p = preparing.firstIndex(where: { $0.id == t.about }) { let m = preparing[p]; preparing[p].status = "queued"; preparing[p].error = nil; if m.read != true { join(m.kind, m.id, m.title, nil, m.logo) } }
        case "ask":
            talks[Company.key(t.company ?? ""), default: []].append(TalkRow(who: "you", text: t.text("text") ?? "", at: t.at.timeIntervalSince1970 * 1000, on: t.about, q: t.prepQ))
        case "settings": if let k = t.text("key") { settings[k] = t.text("value") }
        case "round", "note", "time": interviews(t, what)
        default: break
        }
    }

    /// A tap that gives the Mac work shows at the end of the line at once.
    private mutating func join(_ kind: String, _ id: String, _ title: String, _ sub: String?, _ logo: String?) {
        if line?.rows.contains(where: { $0.id.hasSuffix(id) }) == false { line!.rows.append(.init(id: "tap-" + id, kind: kind, title: title, sub: sub ?? "", logo: logo)) }
    }

    private mutating func interviews(_ t: Tap, _ what: String?) {
        guard let key = t.company else { return }
        if what == "off" {
            for stage in pipeline.stages.keys { pipeline.stages[stage]!.removeAll { Company.key($0.company) == key } }
            needs.removeAll { $0.companyKey == key }
            preparing.removeAll { Company.key($0.company) == key }
            folk.removeAll { $0.home == key }
            if let n = next, Company.key(n.company) == key { next = nil }
            return
        }
        for stage in pipeline.stages.keys {
            for i in pipeline.stages[stage]!.indices where Company.key(pipeline.stages[stage]![i].company) == key && !pipeline.stages[stage]![i].rounds.isEmpty {
                var l = pipeline.stages[stage]![i].rounds
                let cur = l.firstIndex { !$0.went } ?? l.count - 1
                switch t.path {
                case "note": if let n = t.number("n"), l.indices.contains(n - 1) { l[n - 1].note = t.text("text") ?? "" }
                case "time":
                    if let at = t.number("at"), !l[cur].went {
                        l[cur].at = Date(timeIntervalSince1970: Double(at) / 1000)
                        l[cur].who = t.text("who")?.trimmed ?? l[cur].who
                    }
                default:
                    guard String(cur + 1) == t.saw else { continue }
                    l[cur].went = true
                    if what == "next", !l.contains(where: { !$0.went }) { l.append(Round()) }
                }
                pipeline.stages[stage]![i].rounds = l
            }
        }
    }
}
