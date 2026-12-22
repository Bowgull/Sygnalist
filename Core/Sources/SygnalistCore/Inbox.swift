import Foundation

/// Today as one inbox (v3): the one most pressing line, Next up laid out, then lanes of rows.
/// The screen draws it; this is the only place the order is decided.
public struct Inbox: Equatable, Sendable {
    public enum Lane: String, CaseIterable, Sendable {
        case talk, add, apply, stop
        public var title: String {
            switch self { case .talk: return "Yapping"; case .add: return "Add people"; case .apply: return "Apply"; case .stop: return "The Mac stopped" }
        }
    }
    /// What kind of row it is, as a small badge on the logo.
    public enum Badge: String, Sendable { case message, email, accepted, invite, followup, ready, resume, stopped }

    /// The single most pressing thing, or nothing.
    public var top: String?
    /// Something due within the hour: the line is warm.
    public var hot = false
    /// The top Yapping row with a draft ready, laid out in full.
    public var next: Card?
    public var talk: [Card] = []
    public var add: [Card] = []
    public var ready: [Card] = []
    /// Resumes that aren't ready: folded behind one "N need a look" row.
    public var look: [Card] = []
    public var stopped: [Making] = []
    /// The Mac is waiting for Chrome: one row, first in The Mac stopped.
    public var chrome: ChromeGate?
    /// Everything in The Mac stopped.
    public var stuck: Int { stopped.count + (chrome == nil ? 0 : 1) }

    public init() {}
    /// People waiting on him: every Yapping row, Next up too.
    public var waiting: Int { talk.count + (next == nil ? 0 : 1) }
    public var isEmpty: Bool { next == nil && talk.isEmpty && add.isEmpty && ready.isEmpty && look.isEmpty && stuck == 0 }

    public static func badge(_ c: Card) -> Badge {
        if case .unread? = c.talkStep { return c.via == "email" ? .email : .message }
        switch c.kind {
        case .accepted: return .accepted
        case .invite, .people: return .invite
        case .followup: return .followup
        case .resume: return c.isReady ? .ready : .resume
        default: return .message
        }
    }
    /// The one line under the name.
    public static func why(_ c: Card) -> (text: String, bad: Bool) {
        if case .unread(let note)? = c.talkStep { return (note ?? "New message", note != nil) }
        switch c.kind {
        case .reply: return (c.line.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 } ?? "Wrote to you", false)
        case .accepted: return (c.draft?.trimmed != nil ? "Accepted. Hello drafted" : c.foldedLine, false)
        case .invite: return ("Wants to connect", false)
        case .followup: return ("Follow-up drafted", false)
        case .people: return ((c.people ?? []).filter { $0.state != "no" }.map(\.name).joined(separator: ", "), false)
        case .resume: return c.isReady ? ("Ready for your yes", false) : c.rowLine
        default: return (c.line ?? "Needs you", false)
        }
    }
}

extension Today {
    /// - Parameter pending: cards counting down. They stay where they were, so Undo finds them.
    public func inbox(now: Date = Date(), pending: Set<String> = [], chrome: ChromeGate = ChromeGate()) -> Inbox {
        var b = Inbox()
        func unread(_ c: Card) -> Bool { if case .unread? = c.talkStep { return true }; return false }
        func rank(_ c: Card) -> Int { unread(c) ? 0 : c.kind == .followup ? 2 : 1 }
        let talk = (people + followUps).enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
        b.next = talk.first { !pending.contains($0.id) && !unread($0) && $0.talkStep == .approve } ?? talk.first { !pending.contains($0.id) && !unread($0) }
        b.talk = talk.filter { $0.id != b.next?.id }
        b.add = toAdd
        b.ready = ready
        b.look = check + own
        b.stopped = making.filter(\.hasFailed)
        b.chrome = chrome.waiting ? chrome : nil

        if let d = due.filter({ $0.at > now && $0.urgency(now) == .now }).min(by: { $0.at < $1.at }) {
            let what = d.what.prefix(1).lowercased() + d.what.dropFirst()
            b.top = "\(d.name) \(what): \(d.left(now))"; b.hot = true
        } else if let iv = interview, isInterviewDay, iv.at > now {
            b.top = "Interview" + (iv.who.map { " with " + $0 } ?? "") + " at " + Words.clock(iv.at)
        } else if b.waiting > 0 {
            b.top = "\(b.waiting) \(b.waiting == 1 ? "person" : "people") waiting on you"
        } else if b.stuck > 0 {
            let jobs = b.stopped.count == 1 ? b.stopped[0].title : "\(b.stopped.count) jobs"
            b.top = "The Mac is stuck on " + (b.chrome == nil ? jobs : b.stopped.isEmpty ? "Chrome" : "Chrome and " + (b.stopped.count == 1 ? b.stopped[0].title : jobs))
        } else if !b.ready.isEmpty {
            b.top = "\(b.ready.count) ready for your yes to apply"
        }
        return b
    }
}
