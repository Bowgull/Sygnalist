import Foundation

/// Something that waits on him.
public struct Card: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: Equatable, Sendable {
        case resume, people, reply, followup, prep, accepted, invite
        case other(String)
        public init(_ word: String) {
            switch word {
            case "resume": self = .resume
            case "people": self = .people
            case "reply": self = .reply
            case "followup": self = .followup
            case "prep": self = .prep
            case "accepted": self = .accepted
            case "invite": self = .invite
            default: self = .other(word)
            }
        }
    }

    public struct Person: Codable, Equatable, Sendable {
        public var name: String
        public var title: String?
        public var url: String?
        public var why: String?
        public var role: String?
        public var note: String?
        public var state: String?
        public var error: String?
    }
    public struct Approved: Codable, Equatable, Sendable { public var pdf: Bool?; public var answers: Bool? }
    public struct Seen: Codable, Equatable, Sendable { public var pdf: String?; public var answers: String? }
    public struct Progress: Codable, Equatable, Sendable {
        public var state: String?
        public var why: String?
        public var error: String?
        public var left: [String]?
        public var final: Bool?
        public var block: String?       // what is in the way, by name
        public var sure: Bool?          // the Mac is finding out whether it went
        public init(state: String? = nil, block: String? = nil) { self.state = state; self.block = block }
        /// Handed to the Mac and not finished.
        public var isBusy: Bool { ["queued", "sending", "applying"].contains(state ?? "") }
    }

    public var id: String
    public var title: String
    public var line: String?
    public var word: String
    public var url: String?
    public var logo: String?
    public var co: String?
    public var draft: String?
    public var wrote: String?
    public var to: String?
    public var from: String?
    public var via: String?
    public var send: Progress?
    public var people: [Person]?
    public var pdf: String?
    public var answers: [Answer]?
    public var gaps: [String]?
    public var ok: Approved?
    public var sha: Seen?
    public var account: Bool?
    public var noLink: Bool?
    public var computer: Progress?
    public var apply: Progress?
    public var who: String?              // the person on the other end, when there is one
    public var coName: String?
    public var home: String?             // the company's key: its page in the pipeline
    public var pick: Int?                // how many of the people he may still add
    public var unread: Bool?             // a message nobody has read for him yet
    public var note: String?             // why the Mac could not
    public var at: Double?               // when an unread message came, in ms
    public var cover: Cover?             // only when the form asks for one
    public var slots: [Date] = []        // times they offered, soonest first
    public var book: URL?                // their booking page, when they sent one
    public var slot: Date?               // the one he picked
    public var role: String?             // not sent by the Mac: filled in from the same job in the pipeline

    public var kind: Kind { Kind(word) }

    enum CodingKeys: String, CodingKey {
        case id, title, line, word = "kind", url, logo, co, draft, wrote, to, from, via, send, people, pdf, answers, gaps
        case ok, sha, account, noLink, computer, apply, who, coName, home, pick, role, unread, note, at, slots, book, slot, cover
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        word = c.soft(String.self, .word) ?? ""
        line = c.soft(String.self, .line)
        url = c.soft(String.self, .url)
        logo = c.soft(String.self, .logo)
        co = c.soft(String.self, .co)
        draft = c.soft(String.self, .draft).nonEmpty
        wrote = c.soft(String.self, .wrote).nonEmpty
        to = c.soft(String.self, .to)
        from = c.soft(String.self, .from)
        via = c.soft(String.self, .via)
        send = c.soft(Progress.self, .send)
        // Read whole or not at all: a tap names a person or an answer by its place in the list, so a row must never
        // be dropped from the middle.
        people = c.soft([Person].self, .people)
        answers = c.soft([Answer].self, .answers)
        pdf = c.soft(String.self, .pdf)
        gaps = c.soft([String].self, .gaps)
        ok = c.soft(Approved.self, .ok)
        sha = c.soft(Seen.self, .sha)
        account = c.soft(Bool.self, .account)
        noLink = c.soft(Bool.self, .noLink)
        slots = Array(Set((c.soft([Soft<Double>].self, .slots) ?? []).compactMap(\.value).filter { $0 > 0 && $0.isFinite })).sorted().prefix(12).map { Date(timeIntervalSince1970: $0 / 1000) }
        book = c.link(.book)
        cover = c.soft(Cover.self, .cover).flatMap { $0.text?.trimmed == nil ? nil : $0 }
        slot = c.date(.slot).flatMap { d in slots.contains(d) ? d : nil }
        computer = c.soft(Progress.self, .computer)
        apply = c.soft(Progress.self, .apply)
        who = c.soft(String.self, .who).nonEmpty
        coName = c.soft(String.self, .coName).nonEmpty
        home = c.soft(String.self, .home).nonEmpty
        pick = c.soft(Int.self, .pick)
        role = c.soft(String.self, .role).nonEmpty
        unread = c.soft(Bool.self, .unread)
        note = c.soft(String.self, .note).nonEmpty
        at = c.soft(Double.self, .at)
    }

    /// The company, by name and by key, whichever the Mac gave.
    public var companyName: String { coName ?? title }
    public var companyKey: String { home ?? co ?? Company.key(companyName) }
    /// What a message card offers. The app and the widget both ask here.
    public enum TalkStep: Equatable, Sendable {
        case unread(why: String?)    // nobody has read it yet: a slim row, and a tap sends the Mac to. Why is what went wrong last time.
        case approve                 // an answer waits for his yes
        case sending
        case write                   // no answer, and nothing for the Mac to read: he can write one
    }
    public var talkStep: TalkStep? {
        guard [.reply, .accepted, .followup].contains(kind) else { return nil }
        if send?.isBusy == true { return .sending }
        if draft?.trimmed != nil { return .approve }
        return unread == true ? .unread(why: note) : .write
    }
    /// Its one line, when another card is laid out: their words, or why it is here.
    public var foldedLine: String {
        if kind == .people { return (people ?? []).filter { $0.state != "no" }.map(\.name).joined(separator: ", ") }
        if isPicking, unread != true { return "Pick a time" }
        // An accept says what the Mac says about it. Its hello waits for his yes either way.
        if kind == .accepted { return line.nonEmpty ?? (draft?.trimmed != nil ? "Accepted your invite" : "Accepted, not messaged yet") }
        return wrote.nonEmpty ?? line.nonEmpty ?? "Wants to connect"
    }
    /// "New message, 4 min ago"
    public func newMessage(_ now: Date) -> String {
        "New message" + (at.flatMap { $0 > 0 ? ", " + Words.minutes(Date(timeIntervalSince1970: $0 / 1000), now: now) : nil } ?? "")
    }
    /// For opening it himself. Https only.
    public var page: URL? {
        guard let url = url.flatMap(URL.init(string:)), url.scheme?.lowercased() == "https", url.host?.isEmpty == false else { return nil }
        return url
    }
    /// Someone is waiting to hear from him.
    public var isFromAPerson: Bool { [.reply, .accepted, .invite].contains(kind) }
}

/// What stopped an application, by name, and whose move it is.
public enum Block: String, CaseIterable, Sendable {
    case captcha, code, signin, paused, before, chrome, question, closed
    public enum Move: Sendable { case mine, again, wait }     // he finishes it on the Mac, he can try again, nothing to do

    public var move: Move {
        switch self {
        case .captcha, .code: return .mine
        case .signin, .chrome, .question: return .again
        case .paused, .before, .closed: return .wait
        }
    }
    public var says: String {
        switch self {
        case .captcha: return "Everything is filled in. The form is open on your Mac. Tick \"I'm not a robot\", press Submit, then tap I sent it."
        case .code: return "The form is open on your Mac. Type the code from their email, press Submit, then tap I sent it."
        case .signin: return "LinkedIn is signed out on your Mac. Sign in there, then try again. Nothing was sent."
        case .paused: return "The site showed a security check, so the Mac is leaving it alone for a day. Nothing was sent."
        case .before: return "The site says you applied to this one before. Nothing was sent."
        case .chrome: return "The Mac couldn't reach Chrome. Nothing was sent."
        case .question: return "Their form asks something new. Nothing was sent. Check the answers, then send it."
        case .closed: return "They took the posting down. Nothing was sent."
        }
    }
}

/// What the bottom of a resume card offers. One answer, so the app and the widget can't disagree.
public enum ApplyStep: Equatable, Sendable {
    case applying(makingSure: Bool)
    case atComputer(left: Int, failed: String?)   // the site wants an account first
    case emailing
    case emailed
    case byHand                                   // no company job page
    case blocked(Block, left: Int)
    case stopped(String, more: [String], canRetry: Bool, left: Int)
    case send(left: Int)                          // 0 left: ready to go
}

/// Where a resume card sits on Today.
public enum ResumeGroup: Equatable, Sendable { case ready, check, own }

/// One light and a plain word: where a job is.
public enum Tag: String, CaseIterable, Sendable {
    case check, ready, line, make, go, sent, stop, pc, site, captcha, code, signin, paused, before, closed
    public var word: String {
        switch self {
        case .check: return "Check"
        case .ready: return "Ready"
        case .line: return "In line"
        case .make: return "Making"
        case .go: return "Applying"
        case .sent, .before: return "Applied"
        case .stop: return "Stopped"
        case .pc: return "Computer"
        case .site: return "Their site"
        case .captcha: return "Tick box"
        case .code: return "Code"
        case .signin: return "Sign in"
        case .paused: return "Paused"
        case .closed: return "Closed"
        }
    }
}

extension Card {
    /// How many things on the card still want a yes: the resume, and the answers.
    public var left: Int { (needsPdfYes ? 1 : 0) + (needsAnswersYes ? 1 : 0) + (needsCoverYes ? 1 : 0) }
    public var needsCoverYes: Bool { cover != nil && cover?.isApproved != true }
    public var needsPdfYes: Bool { pdf != nil && ok?.pdf != true }
    public var needsAnswersYes: Bool { answers?.isEmpty == false && ok?.answers != true }
    /// The Mac has it: applying, or in line to.
    public var isSending: Bool { kind == .resume && ["queued", "applying", "maybe"].contains(apply?.state ?? "") }
    /// Emailed to him for his computer: it leaves Today and waits on its company's page.
    public var isAtComputer: Bool { kind == .resume && computer?.state == "sent" }
    public var block: Block? { apply?.state == "stopped" ? apply?.block.flatMap(Block.init) : nil }
    public var blankAnswers: Int { (answers ?? []).filter { !$0.isSure }.count }

    public var applyStep: ApplyStep? {
        guard kind == .resume else { return nil }
        if isSending { return .applying(makingSure: apply?.sure == true || apply?.state == "maybe") }
        if account == true {
            switch computer?.state {
            case "queued": return .emailing
            case "sent": return .emailed
            default: return .atComputer(left: left, failed: computer?.state == "failed" ? computer?.why ?? "" : nil)
            }
        }
        if noLink == true { return .byHand }
        if let block { return .blocked(block, left: left) }
        if apply?.state == "stopped" {
            return .stopped(apply?.why.nonEmpty ?? "It stopped before sending.", more: apply?.left ?? [], canRetry: apply?.final != true, left: left)
        }
        return .send(left: left)
    }

    /// Everything approved and the Mac can send it.
    public var isReady: Bool { kind == .resume && pdf != nil && left == 0 && account != true && noLink != true && apply?.state != "stopped" }

    public var group: ResumeGroup {
        if isReady { return .ready }
        return left == 0 && (account == true || noLink == true || block?.move == .mine) ? .own : .check
    }

    public var tag: Tag {
        if isSending { return apply?.state == "queued" ? .line : .go }
        if isReady { return .ready }
        if let block {
            switch block {
            case .captcha: return .captcha
            case .code: return .code
            case .signin: return .signin
            case .paused: return .paused
            case .before: return .before
            case .chrome: return .stop
            case .question: return .check
            case .closed: return .closed
            }
        }
        if apply?.state == "stopped" || pdf == nil { return .stop }
        if left == 0, account == true { return .pc }
        if left == 0, noLink == true { return .site }
        return .check
    }

    /// The small line under the company on a folded resume row. True when something is wrong.
    public var rowLine: (text: String, bad: Bool) {
                if pdf == nil { return ("The resume didn't build", true) }
        if let block {
            switch block {
            case .captcha: return ("Tick the box on your Mac", true)
            case .code: return ("They emailed you a code", true)
            case .signin: return ("Sign in on your Mac", true)
            case .paused: return ("Try again tomorrow", true)
            case .before: return ("You already applied here", true)
            case .chrome: return ("Chrome was off", true)
            case .question: return (toCheck ?? "New questions to check", true)
            case .closed: return ("The job is gone", true)
            }
        }
        if apply?.state == "stopped" { return ("It stopped. See why", true) }
        if let toCheck { return (toCheck, true) }
        if left == 0, account == true { return ("Finish at your computer", false) }
        if left == 0, noLink == true { return ("Apply on their site", false) }
        return (role ?? "", false)
    }
}

extension Card {
    /// Times to pick from: the ones still ahead, by day. None at all if any of them disagrees with what they wrote:
    /// then he reads the message and answers in his own words.
    public func days(now: Date, _ cal: Calendar = .current) -> [(day: String, times: [Date])] {
        var out: [(day: String, times: [Date])] = []
        guard slotsFit(cal) else { return out }
        for t in slots where t > now {
            let d = Words.longDay(t, cal)
            if out.last?.day == d { out[out.count - 1].times.append(t) } else { out.append((d, [t])) }
        }
        return out
    }
    /// Every time the Mac read out of the message matches its words: the days it names, and "morning", "afternoon",
    /// "after 2" or "before 11" said with a day (or before any day, for all of them). A message that names nothing fits.
    public func slotsFit(_ cal: Calendar = .current) -> Bool {
        let names = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        let words = (wrote ?? "").lowercased().replacingOccurrences(of: "(\\d)([a-z])", with: "$1 $2", options: .regularExpression).components(separatedBy: CharacterSet.letters.union(.decimalDigits).inverted).filter { !$0.isEmpty }
        // Each named day keeps the words after it, up to the next day. Words before any day hold for all.
        var all: [String] = [], byDay: [Int: [String]] = [:], day: Int?
        for w in words {
            let n = names.firstIndex(where: { w == $0 || w == $0 + "s" || (w.count >= 3 && w.count < $0.count && $0.hasPrefix(w) && ["mon", "tue", "tues", "wed", "thu", "thur", "thurs", "fri", "sat", "sun"].contains(w)) })
            if let n { day = n + 1; byDay[n + 1, default: []] += [] } else if let day { byDay[day]! += [w] } else { all += [w] }
        }
        func ok(_ hour: Int, _ minute: Int, _ said: [String]) -> Bool {
            let at = Double(hour) + Double(minute) / 60
            if said.contains("morning"), at >= 12 { return false }
            if said.contains("afternoon"), at < 12 || at >= 18 { return false }
            if said.contains("evening"), at < 17 { return false }
            for (i, w) in said.enumerated() where (w == "after" || w == "before") && i + 1 < said.count {
                guard var h = Int(said[i + 1]), (1...23).contains(h) else { continue }
                let pm = i + 2 < said.count ? said[i + 2] : ""
                if pm == "pm" && h < 12 || pm != "am" && h < 8 { h += 12 }   // "after 2" in office hours is 2 PM
                if w == "after" ? at < Double(h) : at > Double(h) { return false }
            }
            return true
        }
        return slots.allSatisfy { t in
            let c = cal.dateComponents([.weekday, .hour, .minute], from: t), h = c.hour ?? 0, m = c.minute ?? 0
            if !byDay.isEmpty { guard let said = byDay[c.weekday ?? 0] else { return false }; return ok(h, m, all + said) }
            return ok(h, m, all)
        }
    }
    /// A card that offers times and still waits on him.
    public var isPicking: Bool { kind == .reply && !slots.isEmpty && send?.isBusy != true && send?.state != "sent" }
    /// The yes he reads before it goes.
    public func yes(to at: Date, _ cal: Calendar = .current) -> String {
        let hi = (who ?? to).map { "Hey " + Words.first($0) + ", " } ?? ""
        let t = Words.weekday(at, cal) + " at " + Words.clock(at, cal) + " works for me. Talk then!"
        return hi.isEmpty ? t : hi + t
    }
}
