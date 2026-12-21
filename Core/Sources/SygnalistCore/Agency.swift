import Foundation

/// Someone who finds him jobs. Not a company he applied to.
public struct Agency: Decodable, Equatable, Identifiable, Sendable {
    public struct Job: Decodable, Equatable, Sendable {
        public var key: String, name: String, role: String?, logo: String?, at: Date?
        enum Key: String, CodingKey { case key = "k", name, role, logo, at }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            key = try c.decode(String.self, forKey: .key); name = try c.decode(String.self, forKey: .name)
            role = c.soft(String.self, .role).nonEmpty; logo = c.soft(String.self, .logo); at = c.date(.at)
        }
    }
    public struct Person: Decodable, Equatable, Sendable {
        public var name: String, title: String?, at: Date?
        enum Key: String, CodingKey { case name, title, at }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            name = try c.decode(String.self, forKey: .name); title = c.soft(String.self, .title).nonEmpty; at = c.date(.at)
        }
    }
    private struct Told: Decodable, Equatable {
        var at: Date, text: String, them: String?
        enum Key: String, CodingKey { case at, t, them }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            guard let at = c.date(.at) else { throw DecodingError.dataCorruptedError(forKey: .at, in: c, debugDescription: "no day") }
            self.at = at; text = try c.decode(String.self, forKey: .t); them = c.soft(String.self, .them).nonEmpty
        }
    }
    /// "ag" and its key, so it is never mistaken for a company's.
    public var key: String
    public var name: String
    public var logo: String?
    public var signed: Date?
    public var at: Date?                 // last spoke
    public var folk: [Person]
    public var jobs: [Job]
    public var story: [Company.Moment]
    public var id: String { key }

    enum Key: String, CodingKey { case key = "k", name, logo, signed, at, folk, jobs, story }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        key = try c.decode(String.self, forKey: .key); name = try c.decode(String.self, forKey: .name)
        logo = c.soft(String.self, .logo); signed = c.date(.signed); at = c.date(.at)
        folk = c.list(.folk); jobs = c.list(.jobs)
        let told: [Told] = c.list(.story)
        story = told.enumerated().map { Company.Moment(id: $0.offset, at: $0.element.at, text: $0.element.text, kind: $0.element.them == nil ? .plain : .big, them: $0.element.them) }
    }

    /// Who he knows there, on the pipeline's row.
    public var line: String { folk.first?.name ?? (signed != nil || !jobs.isEmpty ? "Nobody there yet" : "Not signed up yet") }
    /// Under its name, on its page.
    public func stands(_ now: Date) -> String { signed.map { "You signed up " + Words.since($0, now: now) } ?? (folk.isEmpty && jobs.isEmpty ? "Not signed up yet" : "Agency") }
}

extension MacState {
    /// The agency a company's job came through.
    public func agency(for company: String) -> Agency? { agencies.first { $0.key != "ag" + company && $0.jobs.contains { $0.key == company } } }
}
