import Foundation

/// One thing he tapped. Its mark is made once and never changes, so the Mac can tell a retry from a second tap.
public struct Tap: Codable, Equatable, Identifiable, Sendable {
    public indirect enum Value: Codable, Equatable, Sendable {
        case text(String), number(Int), flag(Bool), list([String]), numbers([Int]), object([String: Value])
        public init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let v = try? c.decode(Bool.self) { self = .flag(v) }
            else if let v = try? c.decode(Int.self) { self = .number(v) }
            else if let v = try? c.decode([String].self) { self = .list(v) }
            else if let v = try? c.decode([Int].self) { self = .numbers(v) }
            else if let v = try? c.decode([String: Value].self) { self = .object(v) }
            else { self = .text(try c.decode(String.self)) }
        }
        public func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case .text(let v): try c.encode(v)
            case .number(let v): try c.encode(v)
            case .flag(let v): try c.encode(v)
            case .list(let v): try c.encode(v)
            case .numbers(let v): try c.encode(v)
            case .object(let v): try c.encode(v)
            }
        }
    }

    public let mark: String
    public let path: String
    public let body: [String: Value]
    public let at: Date
    /// Not sent before this: the ten seconds he has to take it back.
    public let due: Date
    /// What he was looking at when he said yes. The Mac must still have the same, or the yes doesn't count.
    public let saw: String?
    /// What it was about, in words, for when it couldn't be done.
    public let title: String
    /// It left the phone once and no answer came, so it may have run.
    public internal(set) var tried = false
    public var id: String { mark }

    public static let undoTime: TimeInterval = 10
    /// The Mac refuses a bigger one.
    public static let most = 65536

    init(_ path: String, _ body: [String: Value] = [:], title: String = "", saw: String? = nil, undo: Bool = false,
         at: Date = Date(), mark: String = UUID().uuidString.lowercased()) {
        self.path = path; self.body = body; self.at = at; self.mark = mark; self.saw = saw; self.title = title
        due = undo ? at.addingTimeInterval(Tap.undoTime) : .distantPast
    }

    /// How long it may wait for the Mac. A scan he asked for an hour ago is no longer what he wants.
    public var patience: TimeInterval { ["scan", "stop", "line"].contains(path) ? 30 * 60 : 24 * 3600 }

    public func text(_ key: String) -> String? { if case .text(let v)? = body[key] { return v } else { return nil } }
    func list(_ key: String) -> [String]? { if case .list(let v)? = body[key] { return v } else { return nil } }
    func numbers(_ key: String) -> [Int]? {
        switch body[key] { case .numbers(let v)?: return v; case .list(let v)? where v.isEmpty: return []; default: return nil }   // [] reads back as either
    }
    func number(_ key: String) -> Int? { if case .number(let v)? = body[key] { return v } else { return nil } }

    /// The card or job it is about, so its row can show the tap at once.
    public var about: String? { text("id") }
    /// The company it is about, for taps on an interview.
    public var company: String? { text("co") }
    /// The prep question a talk is about, as the Mac tags its answers: "say:1", or just the part.
    public var prepQ: String? {
        guard case .object(let p)? = body["prep"], case .text(let w)? = p["w"] else { return nil }
        if case .number(let i)? = p["i"] { return w + ":" + String(i) }
        return w
    }
    /// Taps about the same thing go in the order he made them.
    var subject: String { path == "ask" ? "ask " + (company ?? "") : about ?? company ?? path }
    /// Typing again replaces what was typed before, while that still waits.
    var replaces: String? {
        if path == "line", ["pause", "start"].contains(text("what")) { return "line" }
        if path == "slot" { return "slot|" + (about ?? "") }
        if path == "learn" { return "learn|" + (about ?? "") }
        if path == "prepmine" {
            let field = ["lead", "order", "lit", "q"].first { body[$0] != nil } ?? "txt"
            var i = ""
            if case .object(let o)? = body[field], case .number(let n)? = o["i"] { i = String(n) }
            return ["prepmine", company ?? "", text("w") ?? "", field, i].joined(separator: "|")
        }
        guard ["note", "time", "change", "settings"].contains(path) else { return nil }
        return [path, about, company, text("key"), number("n").map(String.init)].map { $0 ?? "" }.joined(separator: "|")
    }

    // Every tap there is. Nothing else in the app can make one.
    public static func scan() -> Tap { Tap("scan", title: "Scan") }
    public static func resumeScan() -> Tap { Tap("scan", ["resume": .flag(true)], title: "Scan") }
    public static func stopScan() -> Tap { Tap("stop", title: "Stop the scan") }
    /// Makes a resume for it. Sends nothing to anyone.
    public static func apply(_ job: Job) -> Tap { Tap("apply", ["id": .text(job.id)], title: "Resume for " + job.company) }
    public static func skip(_ job: Job) -> Tap { Tap("skip", ["id": .text(job.id)], title: "Skip " + job.company) }
    /// Sends the message exactly as he read it. Nil when there is none to send.
    public static func approve(_ card: Card, at: Date = Date()) -> Tap? {
        guard card.talkStep == .approve, let draft = card.draft else { return nil }
        return Tap("approve", ["id": .text(card.id)], title: "Message to " + (card.who ?? card.title), saw: draft, undo: true, at: at)
    }
    /// A tap on a new message: the Mac reads the message and drafts an answer. Sends nothing to anyone.
    public static func open(_ card: Card) -> Tap? {
        guard case .unread? = card.talkStep else { return nil }
        return Tap("retry", ["id": .text(card.id)], title: "Open the message from " + (card.who ?? card.title))
    }
    public static func change(_ card: Card, to text: String) -> Tap? {
        clean(text, 1500).map { Tap("change", ["id": .text(card.id), "text": .text($0)], title: "Change for " + card.title) }
    }
    public static func ask(_ text: String, card: String?, company: String) -> Tap? {
        clean(text, 600).map { Tap("ask", ["id": .text(card ?? "job"), "co": .text(company), "text": .text($0)], title: "Question about " + company) }
    }
    /// Talk to Claude from the prep, about the question in front of him (or the whole sheet when there is none).
    public static func ask(_ text: String, company: String, prep part: PrepSheet.Part, _ i: Int?) -> Tap? {
        var p: [String: Value] = ["w": .text(part.rawValue)]
        if let i { p["i"] = .number(i) }
        return clean(text, 600).map { Tap("ask", ["id": .text("job"), "co": .text(company), "text": .text($0), "prep": .object(p)], title: "Question about " + company) }
    }
    /// His own order of one part of the prep. Saved on the Mac.
    public static func prepOrder(_ co: String, _ part: PrepSheet.Part, _ order: [Int]) -> Tap {
        Tap("prepmine", ["co": .text(co), "w": .text(part.rawValue), "order": .numbers(order)], title: "Your order")
    }
    /// The gold ribbon on one question. The Mac moves it: up with the others when on, just below them when off.
    public static func prepRibbon(_ co: String, _ part: PrepSheet.Part, _ i: Int, on: Bool) -> Tap {
        Tap("prepmine", ["co": .text(co), "w": .text(part.rawValue), "lead": .object(["i": .number(i), "on": .flag(on)])], title: "Your lead questions")
    }
    /// He doesn't want this question: a spare takes its spot, and it never comes back for that company.
    public static func prepPass(_ co: String, _ part: PrepSheet.Part, _ i: Int) -> Tap {
        Tap("prepq", ["co": .text(co), "do": .text("pass"), "w": .text(part.rawValue), "i": .number(i)], title: "Pass on a question")
    }
    /// His wording of a question they may ask him. Empty puts the sheet's back.
    public static func prepQuestion(_ co: String, _ part: PrepSheet.Part, _ i: Int, _ text: String) -> Tap {
        let t = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(600))
        return Tap("prepmine", ["co": .text(co), "w": .text(part.rawValue), "q": .object(["i": .number(i), "text": .text(t)])], title: "Your question")
    }
    /// Keep or forget one thing the Mac noticed. Nothing is learned without his Keep.
    public static func learn(_ id: String, keep: Bool) -> Tap {
        Tap("learn", ["id": .text(id), "do": .text(keep ? "keep" : "forget")], title: keep ? "Keep what Claude noticed" : "Forget what Claude noticed")
    }
    /// 1 Shaky, 2 Close, 3 Got it. 0 clears it.
    public static func prepLit(_ co: String, _ part: PrepSheet.Part, _ i: Int, _ n: Int) -> Tap {
        Tap("prepmine", ["co": .text(co), "w": .text(part.rawValue), "lit": .object(["i": .number(i), "n": .number(max(0, min(3, n)))])], title: "How ready you are")
    }
    /// Claude's line, kept as his words. Empty clears it.
    public static func prepWords(_ co: String, _ part: PrepSheet.Part, _ i: Int, _ text: String) -> Tap {
        let t = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1500))
        return Tap("prepmine", ["co": .text(co), "w": .text(part.rawValue), "txt": .object(["i": .number(i), "text": .text(t)])], title: "Your words")
    }
    /// The time he picked and the reply the app built. Sends nothing: the yes is the approve after it.
    public static func slot(_ card: Card, at when: Date, text: String) -> [Tap] {
        guard card.slots.contains(when), card.book == nil, card.send?.isBusy != true, let t = clean(text, 600) else { return [] }
        let ms = Int(when.timeIntervalSince1970 * 1000)
        return [Tap("slot", ["id": .text(card.id), "at": .number(ms), "text": .text(t)], title: "Time for " + (card.who ?? card.title)),
                Tap("approve", ["id": .text(card.id)], title: "Message to " + (card.who ?? card.title), saw: t, undo: true)]
    }

    /// Add sends one connection request to that one person.
    public static func person(_ card: Card, _ i: Int, add: Bool) -> Tap? {
        guard let p = card.people?[safe: i], ["ready", "failed"].contains(p.state ?? "") else { return nil }
        return Tap("person", ["id": .text(card.id), "i": .number(i), "what": .text(add ? "add" : "no")],
                   title: (add ? "Add " : "Pass on ") + p.name, saw: p.name)
    }
    public static func invite(_ card: Card, accept: Bool) -> Tap? {
        guard card.kind == .invite, card.send?.isBusy != true else { return nil }
        return Tap("invite", ["id": .text(card.id), "what": .text(accept ? "accept" : "pass")], title: (accept ? "Accept " : "Pass on ") + (card.who ?? card.title))
    }
    public enum PutAway: String, Sendable { case later, done, drop }
    public static func putAway(_ card: Card, _ what: PutAway, at: Date = Date()) -> Tap {
        Tap("act", ["id": .text(card.id), "what": .text(what.rawValue), "title": .text(String(card.title.prefix(60)))], title: card.title, undo: true, at: at)
    }
    /// A yes to the resume or the answers as he saw them. Nil when the card carries nothing to say yes to.
    public static func okResume(_ card: Card) -> Tap? {
        card.sha?.pdf.nonEmpty.map { Tap("okresume", ["id": .text(card.id), "seen": .text($0)], title: "Yes to the resume for " + card.title) }
    }
    /// Sends one application. Only from a card where everything is approved.
    public static func applyForMe(_ card: Card, at: Date = Date()) -> Tap? {
        guard card.pdf != nil, card.left == 0, card.blankAnswers == 0 else { return nil }
        switch card.applyStep {
        case .send, .stopped(_, _, canRetry: true, _): break
        case .blocked(let block, _) where block.move != .wait: break
        default: return nil
        }
        return Tap("applyforme", ["id": .text(card.id)], title: "Application to " + card.title, undo: true, at: at)
    }
    /// Emails him the posting, the resume and the answers, for a site that wants an account.
    public static func atComputer(_ card: Card) -> Tap? {
        guard card.pdf != nil, case .atComputer(left: 0, _)? = card.applyStep else { return nil }
        return Tap("atcomputer", ["id": .text(card.id)], title: "Email about " + card.title)
    }
    /// Take out something the Mac couldn't finish. The same put-away as a card's.
    public static func takeOut(_ making: Making, _ what: PutAway = .drop, at: Date = Date()) -> Tap {
        Tap("act", ["id": .text(making.id), "what": .text(what.rawValue), "title": .text(String(making.title.prefix(60)))], title: making.title, undo: true, at: at)
    }
    /// Open Chrome: the Mac tries to bring Chrome and its extension back right now.
    public static func openChrome(at: Date = Date()) -> Tap { Tap("chrome", title: "Open Chrome", at: at) }
    public static func retry(_ making: Making) -> Tap { Tap("retry", ["id": .text(making.id)], title: making.title) }

    public enum After: String, Sendable { case next, wait }
    /// How an interview went on: there is a next one, or it is their move.
    public static func round(_ company: Company, _ what: After) -> Tap {
        Tap("round", ["co": .text(company.key), "what": .text(what.rawValue)], title: "Interview with " + company.name, saw: String(company.number))
    }
    /// Not moving on: the company and everything it asked leave the screen. Nobody is told.
    public static func moveOff(_ company: Company, at: Date = Date()) -> Tap {
        Tap("round", ["co": .text(company.key), "what": .text("off")], title: company.name, undo: true, at: at)
    }
    public static func note(_ company: Company, _ n: Int, _ text: String) -> Tap {
        Tap("note", ["co": .text(company.key), "n": .number(n), "text": .text(String(text.prefix(2500)))], title: "Notes for " + company.name)
    }
    public static func time(_ company: Company, at when: Date, who: String) -> Tap {
        Tap("time", ["co": .text(company.key), "at": .number(Int(when.timeIntervalSince1970 * 1000)), "who": .text(String(who.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)))],
            title: "Interview time for " + company.name)
    }
    public static func setting(_ key: String, _ value: String) -> Tap { Tap("settings", ["key": .text(key), "value": .text(value)], title: key) }

    private static func clean(_ text: String, _ most: Int) -> String? {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(most)).trimmed
    }
}

extension Tap {
    enum Look: Equatable { case go, landed, changed }

    /// The Mac has to be asked before this one goes: it is a yes to something that may have moved, or it may have run.
    var needsALook: Bool { saw != nil || tried && ["ask", "scan", "line"].contains(path) }

    /// Held against what the Mac has right now.
    func look(at state: MacState) -> Look {
        let gone: Look = tried ? .landed : .changed
        let card = state.needs.first { $0.id == about }
        // The phone's clock and the Mac's can differ a little.
        let since = at.addingTimeInterval(-120)
        switch path {
        case "approve":
            guard let card else { return gone }
            if card.send?.isBusy == true || card.send?.state == "sent" { return .landed }
            return card.draft == saw ? .go : .changed
        case "person":
            guard let p = card?.people?[safe: number("i") ?? -1] else { return gone }
            guard p.name == saw else { return .changed }
            return ["ready", "failed"].contains(p.state ?? "") ? .go : .landed
        case "cover":
            guard let card, let c = card.cover else { return gone }
            if c.isApproved { return c.text == saw ? .landed : .changed }
            return c.text == saw ? .go : .changed
        case "okanswers":
            guard let card else { return gone }
            if card.sha?.answers == saw { return .go }
            return tried && card.ok?.answers == true && (card.answers ?? []).map({ $0.a?.trimmed ?? "" }) == list("texts") ? .landed : .changed
        case "round":
            guard let co = state.companies().first(where: { $0.key == company }) else { return gone }
            return String(co.number) == saw ? .go : gone
        case "ask":
            let talk = state.talks[Company.key(company ?? "")] ?? []
            return talk.contains { $0.isHis && $0.text == text("text") && ($0.at ?? 0) / 1000 >= since.timeIntervalSince1970 } ? .landed : .go
        case "line": return state.line?.has(text("what"), about) == true ? .landed : .go
        case "scan":
            return (state.scan.started ?? .distantPast) >= since ? .landed : .go
        default: return .go
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

extension String {
    var trimmed: String? { let t = trimmingCharacters(in: .whitespacesAndNewlines); return t.isEmpty ? nil : t }
}
