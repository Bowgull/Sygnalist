import Foundation

/// Everything the Mac says, in one answer. See CONTRACT.md.
public struct MacState: Decodable, Equatable, Sendable {
    public var at: Date
    public var scan: Scan
    public var next: Interview?
    /// The interviews after `next`, soonest first, at most 5. Missing is none.
    public var later: [Interview]
    public var needs: [Card]
    public var fresh: [Job]
    public var pipeline: Pipeline
    public var preparing: [Making]
    public var talks: [String: [TalkRow]]
    public var linkedinPaused: String?
    public var linkedinWait: String?
    public var queueWait: String?
    public var settings: [String: String]
    public var done: [DoneRow]
    public var weather: Weather
    public var timeOfDay: TimeOfDay
    public var mailSorted: Date?
    public var folk: [Folk]
    public var letters: [Letter]
    public var agencies: [Agency]
    /// Nil from a Mac that doesn't say.
    public var line: WorkLine?
    /// Take-homes, reply-bys, tests and codes, soonest first.
    public var due: [Due]
    /// The Mac remembers each tap's mark, so any tap can be sent twice and runs once.
    public var knowsMarks: Bool
    /// Work that needs Chrome is held until it's back.
    public var chrome: ChromeGate

    enum Key: String, CodingKey {
        case at, scan, next, later, needs, fresh, pipeline, preparing, talks, linkedin, queueWait, settings, done, weather, tod, mailAt, folk, mail, agencies, line, marks, due, chrome
    }
    private struct LinkedIn: Decodable { var note: String?; var wait: String? }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        // These four make an answer an answer. Without them it is some other page, and the last good state stays.
        guard let at = c.date(.at) else {
            throw DecodingError.dataCorruptedError(forKey: .at, in: c, debugDescription: "no time")
        }
        self.at = at
        needs = try c.decode(Lossy<Card>.self, forKey: .needs).rows
        fresh = try c.decode(Lossy<Job>.self, forKey: .fresh).rows
        pipeline = try c.decode(Pipeline.self, forKey: .pipeline)
        scan = c.soft(Scan.self, .scan) ?? Scan()
        chrome = c.soft(ChromeGate.self, .chrome) ?? ChromeGate()
        next = c.soft(Interview.self, .next)
        // One without a time drops out, as `next` does.
        later = Array((c.list(.later) as [Interview]).sorted { $0.at < $1.at }.prefix(5))
        preparing = c.list(.preparing)
        talks = c.map(Lossy<TalkRow>.self, .talks).mapValues(\.rows)
        let li = c.soft(LinkedIn.self, .linkedin)
        linkedinPaused = li?.note.nonEmpty
        linkedinWait = li?.wait.nonEmpty
        queueWait = c.soft(String.self, .queueWait).nonEmpty
        settings = c.map(String.self, .settings)
        done = c.list(.done)
        weather = c.soft(Weather.self, .weather) ?? Weather()
        timeOfDay = c.soft(TimeOfDay.self, .tod) ?? .night
        mailSorted = c.date(.mailAt)
        folk = c.list(.folk)
        letters = c.list(.mail)
        agencies = c.list(.agencies)
        line = c.soft(WorkLine.self, .line).flatMap { $0.rows.isEmpty ? nil : $0 }
        knowsMarks = c.flag(.marks)
        due = (c.list(.due) as [Due]).sorted { $0.at < $1.at }
        // A finished resume comes without its job title. The same job in the pipeline has it.
        for i in needs.indices where needs[i].kind == .resume && needs[i].role == nil {
            needs[i].role = pipeline.stages.values.joined().first { $0.id == needs[i].id }?.role.nonEmpty
        }
    }

    public static func read(_ data: Data) throws -> MacState { try JSONDecoder().decode(MacState.self, from: data) }
}

public enum TimeOfDay: String, Codable, Sendable { case dawn, day, dusk, night }

public struct Weather: Codable, Equatable, Sendable {
    public var kind: String?
    public var tempC: Double?
    public init(kind: String? = nil, tempC: Double? = nil) { self.kind = kind; self.tempC = tempC }
    /// The sky in a word, for each sky the widget draws. No kind is drawn as cloud, so it says Cloudy.
    public var word: String? {
        switch kind ?? "cloud" {
        case "clear": return "Clear"
        case "cloud": return "Cloudy"
        case "fog": return "Fog"
        case "rain": return "Rain"
        case "snow": return "Snow"
        case "storm": return "Storm"
        default: return nil
        }
    }
}

/// The Chrome gate: the Mac lost Chrome (or its extension) and holds the work that needs it until it's back.
public struct ChromeGate: Decodable, Equatable, Sendable {
    public var waiting = false
    public var since: Date?
    public var why = ""
    enum Key: String, CodingKey { case waiting, since, why }
    public init(waiting: Bool = false, since: Date? = nil, why: String = "") { self.waiting = waiting; self.since = since; self.why = why }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        waiting = c.soft(Bool.self, .waiting) ?? false
        since = c.date(.since)
        why = c.soft(String.self, .why) ?? ""
    }
    public static let title = "Waiting for Chrome"
    /// The row's line: why, then that nothing is lost.
    public var line: String {
        let w = why.trimmingCharacters(in: .whitespacesAndNewlines)
        return (w.isEmpty ? "" : w + (w.hasSuffix(".") ? " " : ". ")) + "Work goes on by itself once it's back"
    }
}

public struct Scan: Decodable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable { case scanning, done, stopped, failed, idle }
    public var status: Status = .idle
    public var step: String?
    public var steps: [String] = []
    public var of = 11
    public var found = 0
    public var started: Date?
    public var finished: Date?
    public var typical: TimeInterval = 2400
    /// The Mac said how long its last scan took. Without it `typical` is only a guess.
    public var timed = false
    public var stopping = false
    public var error: String?
    public var isRunning: Bool { status == .scanning }

    enum Key: String, CodingKey { case status, step, steps, of, found, started, finished, typical, stopping, error }
    public init() {}
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        status = c.soft(Status.self, .status) ?? .idle
        step = c.soft(String.self, .step)
        steps = c.list(.steps)
        of = max(1, c.soft(Int.self, .of) ?? 11)
        found = max(0, c.soft(Int.self, .found) ?? 0)
        started = c.date(.started)
        finished = c.date(.finished)
        let took = c.soft(Double.self, .typical)
        timed = (took ?? 0) > 0
        typical = (took ?? 2_400_000) / 1000
        stopping = c.soft(Bool.self, .stopping) ?? false
        error = c.soft(String.self, .error).nonEmpty
    }
}

public struct Interview: Decodable, Equatable, Sendable {
    public var company: String
    public var role: String?
    public var at: Date
    public var join: URL?
    public var who: String?
    public var about: String?
    public var stories: [String]
    public var ask: [String]

    enum Key: String, CodingKey { case company, role, at, joinUrl, who, about, stories, ask }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        company = try c.decode(String.self, forKey: .company)
        guard let at = c.date(.at) else {
            throw DecodingError.dataCorruptedError(forKey: .at, in: c, debugDescription: "no time")
        }
        self.at = at
        role = c.soft(String.self, .role)
        join = c.link(.joinUrl)
        who = c.soft(String.self, .who).nonEmpty
        about = c.soft(String.self, .about).nonEmpty
        stories = c.list(.stories)
        ask = c.list(.ask)
    }
}

/// A new job he hasn't acted on.
public struct Job: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var company: String
    public var role: String?
    public var pay: String?
    public var place: String?
    public var posted: String?
    public var how: String?
    public var why: String?
    public var url: String?
    public var logo: String?
    public var source: String?
    public var age: JobAge?
    public var repost: Repost?
    public var cover: Bool?              // its form asks for a cover letter
    enum CodingKeys: String, CodingKey { case id, company, role, pay, place = "where", posted, how, why, url, logo, source, age, repost, cover }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        company = try c.decode(String.self, forKey: .company)
        role = c.soft(String.self, .role); pay = c.soft(String.self, .pay); place = c.soft(String.self, .place); posted = c.soft(String.self, .posted)
        how = c.soft(String.self, .how); why = c.soft(String.self, .why); url = c.soft(String.self, .url); logo = c.soft(String.self, .logo); source = c.soft(String.self, .source)
        age = c.soft(JobAge.self, .age); repost = c.soft(Repost.self, .repost)
        cover = c.soft(Bool.self, .cover) ?? ((c.soft(Double.self, .cover) ?? 0) != 0 ? true : nil)
    }
}

public struct Pipeline: Decodable, Equatable, Sendable {
    public var counts: [String: Int]
    public var stages: [String: [PipelineRow]]
    enum Key: String, CodingKey { case counts, stages }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        counts = c.map(Int.self, .counts)
        // A no is never shown, anywhere: "closed" stops here, so no screen can get at it.
        counts["closed"] = nil
        // toApply holds bare ids, which are not rows: they drop out here, and the jobs are in `fresh`.
        stages = c.map(Lossy<PipelineRow>.self, .stages).mapValues(\.rows)
        stages["closed"] = nil
    }
}

public struct PipelineRow: Decodable, Equatable, Sendable {
    public var id: String?
    public var company: String
    public var role: String?
    public var status: String?
    public var at: Date?
    public var url: String?
    public var logo: String?
    public var pay: String?
    public var place: String?
    public var why: String?
    public var how: String?
    public var posted: String?
    public var quiet: Bool
    public var sent: Date?               // the day he applied
    public var cv: String?               // the resume that went out
    public var viewed: Date?             // they opened his application
    public var rounds: [Round]
    public var prep: Prep?

    enum Key: String, CodingKey { case id, company, role, status, at, url, logo, pay, place = "where", why, how, posted, quiet, sent, viewed, cv, rounds, prep }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        company = try c.decode(String.self, forKey: .company)
        id = c.soft(String.self, .id)
        role = c.soft(String.self, .role)
        status = c.soft(String.self, .status)
        at = c.date(.at)
        url = c.soft(String.self, .url)
        logo = c.soft(String.self, .logo)
        pay = c.soft(String.self, .pay).nonEmpty
        place = c.soft(String.self, .place).nonEmpty
        viewed = c.date(.viewed)
        why = c.soft(String.self, .why)
        how = c.soft(String.self, .how)
        posted = c.soft(String.self, .posted)
        quiet = c.flag(.quiet)
        sent = c.date(.sent)
        cv = c.soft(String.self, .cv)
        // Whole or not at all: a note names its interview by its place in the list.
        rounds = c.soft([Round].self, .rounds) ?? []
        prep = c.soft(Prep.self, .prep)
    }
}

/// One interview with one company. Nobody says how many there will be.
public struct Round: Decodable, Equatable, Sendable {
    public var at: Date?
    public var who: String?
    public var note: String
    public var went: Bool
    public var join: URL?
    enum Key: String, CodingKey { case at, who, note, went, joinUrl }
    public init() { note = ""; went = false }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        at = c.date(.at)
        who = c.soft(String.self, .who).nonEmpty
        note = c.soft(String.self, .note) ?? ""
        went = c.flag(.went)
        join = c.link(.joinUrl)
    }
}

/// What to read before an interview.
public struct Prep: Decodable, Equatable, Sendable {
    public var about: String?
    public var stories: [String]
    public var ask: [String]
    enum Key: String, CodingKey { case about, stories, ask }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        about = c.soft(String.self, .about).nonEmpty
        stories = c.list(.stories)
        ask = c.list(.ask)
    }
}

/// Someone he asked, knows or wrote to. A day the Mac doesn't know is missing, never guessed.
public struct Folk: Decodable, Equatable, Identifiable, Sendable {
    public enum Step: String, Codable, Sendable { case asked, yes, wrote, back }
    public var id: String
    public var name: String
    public var title: String?
    public var home: String
    public var company: String
    public var state: Step
    public var logo: String?
    public var asked: Date?, yes: Date?, wrote: Date?, answered: Date?, back: Date?
    public var text: String?             // what he wrote first
    public var reply: String?            // what they wrote back
    public var answer: String?           // what he answered
    enum Key: String, CodingKey { case id, name, title, co, home, state, logo, asked, yes, wrote, answered, back, text, reply, answer }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        name = try c.decode(String.self, forKey: .name)
        home = try c.soft(String.self, .home).nonEmpty ?? Company.key(c.decode(String.self, forKey: .co))
        company = c.soft(String.self, .co).nonEmpty ?? home
        id = c.soft(String.self, .id) ?? name + home
        title = c.soft(String.self, .title).nonEmpty
        state = c.soft(Step.self, .state) ?? .asked
        logo = c.soft(String.self, .logo)
        asked = c.date(.asked); yes = c.date(.yes); wrote = c.date(.wrote); answered = c.date(.answered); back = c.date(.back)
        text = c.soft(String.self, .text).nonEmpty
        reply = c.soft(String.self, .reply).nonEmpty
        answer = c.soft(String.self, .answer).nonEmpty
    }
}

/// An email from a company, in its words.
public struct Letter: Decodable, Equatable, Sendable {
    public var at: Date
    public var from: String
    public var text: String
    public var co: String
    enum Key: String, CodingKey { case at, from, text, co }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        text = try c.decode(String.self, forKey: .text)
        co = try c.decode(String.self, forKey: .co)
        guard let at = c.date(.at) else { throw DecodingError.dataCorruptedError(forKey: .at, in: c, debugDescription: "no time") }
        self.at = at
        from = c.soft(String.self, .from).nonEmpty ?? "them"
    }
}

/// Something the Mac is making for him.
public struct Making: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var kind: String
    public var status: String
    public var started: Double?
    public var typical: Double?
    public var error: String?
    public var logo: String?

    /// A new message he tapped: it stays where he tapped it, not with the Mac's own work.
    public var read: Bool?
    public var person: String { String(title.components(separatedBy: " · ")[0].split(separator: ",")[0]) }

    /// "Pat Example · Company" and "Pat Example, Company" are about the company.
    public var company: String {
        if let r = title.range(of: " · ") { return String(title[r.upperBound...]) }
        if ["reply", "accepted", "invite"].contains(kind), let r = title.range(of: ", ") { return String(title[r.upperBound...]) }
        return title
    }
    public var isMaking: Bool { status == "preparing" }
    public var hasFailed: Bool { status == "failed" }
    /// "Making your resume"
    public var doing: String {
        switch kind {
        case "resume": return "Making your resume"
        case "people": return "Finding people"
        case "prep": return "Making your prep sheet"
        case "reply": return "Drafting the reply"
        case "followup": return "Drafting the follow-up"
        default: return "Working on it"
        }
    }
    public var startedAt: Date? { started.flatMap { $0 > 0 ? Date(timeIntervalSince1970: $0 / 1000) : nil } }
    /// How far along, going by how long the last one took. Never says done.
    public func part(now: Date) -> Double {
        guard isMaking, let startedAt else { return 0 }
        return min(0.96, max(0, now.timeIntervalSince(startedAt) / max(1, (typical ?? 180_000) / 1000)))
    }
    /// Why it stopped, in the Mac's words. A tap opens it; it never just runs it again.
    public var problem: String {
        guard let error = error.nonEmpty else { return "The Mac couldn't do it" }
        return error.replacingOccurrences(of: #"\.?\s*Tap to try again\.?$"#, with: "", options: .regularExpression)
    }
    /// Only when the Mac says another go can work.
    public var canRetry: Bool { error?.range(of: "try again", options: .caseInsensitive) != nil }
}

public struct TalkRow: Codable, Equatable, Sendable {
    public var who: String
    public var text: String
    public var at: Double?
    public var on: String?
    public var failed: Bool?
    public var say: Bool?
    public var q: String?                // the prep question it is about: "say:1", or "know" for the whole sheet
    public var `as`: String?             // Claude playing the person: their name
    public var use: Bool?                // a line he can keep as his own words
    public var isHis: Bool { who == "you" }
}

public struct DoneRow: Codable, Equatable, Sendable {
    public var at: Double
    public var text: String
}

extension Optional where Wrapped == String {
    var nonEmpty: String? { self?.isEmpty == false ? self : nil }
}
