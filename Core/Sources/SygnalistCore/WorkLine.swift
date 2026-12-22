import Foundation

/// What the Mac is on and what waits behind it, in the order it will go.
public struct WorkLine: Codable, Equatable, Sendable {
    public struct Row: Codable, Equatable, Identifiable, Sendable {
        public var id: String
        public var kind: String
        public var title: String
        public var sub: String
        public var logo: String?
        public var typical: Double?
        public var started: Double?         // only the one the Mac is on
        enum CodingKeys: String, CodingKey { case id, kind = "k", title = "t", sub = "s", logo, typical, started = "t0" }
        public init(id: String, kind: String, title: String, sub: String = "", logo: String? = nil) { self.id = id; self.kind = kind; self.title = title; self.sub = sub; self.logo = logo }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(String.self, forKey: .id); kind = c.soft(String.self, .kind) ?? ""; title = c.soft(String.self, .title) ?? ""
            sub = c.soft(String.self, .sub) ?? ""; logo = c.soft(String.self, .logo); typical = c.soft(Double.self, .typical)
            started = c.soft(Double.self, .started).flatMap { $0 > 0 ? $0 : nil }
        }
        private static let words: [String: (now: String, later: String)] = [
            "apply": ("Applying to", "Apply to"), "resume": ("Making a resume for", "Make a resume for"), "people": ("Finding people at", "Find people at"),
            "prep": ("Making prep for", "Make prep for"), "reply": ("Drafting a reply to", "Draft a reply to"), "followup": ("Drafting the follow-up to", "Draft the follow-up to"), "accepted": ("Drafting a hello to", "Draft a hello to"),
            "add": ("Adding", "Add"), "accept": ("Accepting", "Accept"), "message": ("Messaging", "Message"), "mail": ("Emailing you", "Email you"), "ask": ("Answering about", "Answer about")]
        /// "Making a resume for Tidewhistle", or "Make a resume for Tidewhistle" while it waits.
        public var words: String {
            let w = Row.words[kind] ?? Row.words["prep"]!
            return ((started != nil ? w.now : w.later) + " " + title).trimmingCharacters(in: .whitespaces)
        }
        var usesLinkedIn: Bool { ["add", "accept", "message"].contains(kind) }
        /// How far along, going by how long the last one took. Never says done.
        public func part(now: Date) -> Double { started.map { min(0.96, max(0, (now.timeIntervalSince1970 * 1000 - $0) / max(1000, typical ?? 180_000))) } ?? 0 }
    }
    public var rows: [Row]
    public var paused: Bool
    public var stopping: Bool
    enum CodingKeys: String, CodingKey { case rows, paused, stopping }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rows = c.list(.rows); paused = c.flag(.paused); stopping = c.flag(.stopping)
    }
    public var running: Row? { rows.first.flatMap { $0.started != nil ? $0 : nil } }
    public var waiting: [Row] { running == nil ? rows : Array(rows.dropFirst()) }

    /// - Parameters: why the first one hasn't started, and why anything on LinkedIn hasn't. The Mac's words.
    public func head(wait: String?, linkedin: String?) -> (title: String, line: String) {
        let n = waiting.count
        if let running { return (running.words, stopping ? "Stopping" : paused ? "Pausing after this one" : n > 0 ? "\(n) waiting" : "Last one") }
        if paused { return ("Paused", "\(n) waiting") }
        // Nothing running: the rows below say what waits, each once with its own logo. The top just counts them.
        guard let first = waiting.first else { return ("", "") }
        return (n == 1 ? "1 in line" : "\(n) in line", (first.usesLinkedIn ? linkedin : nil) ?? wait ?? "Starts soon")
    }
    public func line(_ row: Row, linkedin: String?) -> String { (row.usesLinkedIn ? linkedin : nil) ?? row.sub }

    mutating func apply(_ what: String?, _ id: String?) {
        switch what {
        case "pause": paused = true
        case "start": paused = false
        case "next": if let i = rows.firstIndex(where: { $0.id == id }), rows[i].started == nil { let r = rows.remove(at: i); rows.insert(r, at: running == nil ? 0 : 1) }
        case "out": rows.removeAll { $0.id == id && $0.started == nil }
        case "stop": if running?.id == id { stopping = true }
        default: break
        }
    }
    /// Has the Mac done it already? Only asked when the answer to the first try got lost.
    func has(_ what: String?, _ id: String?) -> Bool {
        switch what {
        case "out": return !waiting.contains { $0.id == id }
        case "stop": return running?.id != id || stopping
        case "next": return !waiting.contains { $0.id == id } || waiting.first?.id == id
        default: return false
        }
    }
}

extension Tap {
    public enum Steer: String, Sendable { case pause, start, next, out, stop }
    /// His keys on the line. The one it is about has to still be there, or the Mac says no.
    public static func line(_ what: Steer, _ row: WorkLine.Row? = nil) -> Tap {
        let says: String
        switch what { case .pause: says = "Pause"; case .start: says = "Start"; case .next: says = "Do next: "; case .out: says = "Take out: "; case .stop: says = "Stop: " }
        return Tap("line", ["what": .text(what.rawValue)].merging(row.map { ["id": .text($0.id)] } ?? [:]) { a, _ in a }, title: says + (row?.words ?? ""))
    }
}

/// A key that needs two taps. The first one arms it. Two taps closer than half a second are one slip of the thumb.
public struct Twice: Equatable, Sendable {
    public static let slip: TimeInterval = 0.5, holds: TimeInterval = 5
    public private(set) var key: String?
    private var at = Date.distantPast
    private var wait = Twice.holds
    public init(holds: TimeInterval = Twice.holds) { wait = holds }
    /// True when this tap is the one that runs it.
    public mutating func tap(_ key: String, at now: Date) -> Bool {
        if isArmed(key, at: now) {
            if now.timeIntervalSince(at) < Twice.slip { return false }
            self.key = nil
            return true
        }
        self.key = key; at = now
        return false
    }
    public func isArmed(_ key: String, at now: Date) -> Bool { self.key == key && now.timeIntervalSince(at) < wait }
    /// Any other key does this.
    public mutating func off() { key = nil }
}
