import Foundation

/// Any JSON at all, so a sheet made of plain lists can be read one field at a time. A field of the wrong kind is empty, never an error.
indirect enum Loose: Decodable, Equatable, Sendable {
    case text(String), number(Double), flag(Bool), list([Loose]), map([String: Loose]), none
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .none }
        else if let v = try? c.decode(Bool.self) { self = .flag(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .text(v) }
        else if let v = try? c.decode([Loose].self) { self = .list(v) }
        else if let v = try? c.decode([String: Loose].self) { self = .map(v) }
        else { self = .none }
    }
    var text: String { if case .text(let v) = self { return v.trimmingCharacters(in: .whitespacesAndNewlines) } else { return "" } }
    var number: Double? { if case .number(let v) = self { return v } else { return nil } }
    var list: [Loose] { if case .list(let v) = self { return v } else { return [] } }
    var map: [String: Loose] { if case .map(let v) = self { return v } else { return [:] } }
    var texts: [String] { list.map(\.text).filter { !$0.isEmpty } }
    var isOn: Bool { if case .flag(let v) = self { return v }; return (number ?? 0) != 0 }
    subscript(_ i: Int) -> Loose { list[safe: i] ?? .none }
    subscript(_ k: String) -> Loose { map[k] ?? .none }
}

/// One interview's prep, as the Mac made it (GET /prep). Questions he asks, questions he may be asked, the usual ones,
/// what to know, and his stories. Stories to look at and riff off, never lines to read out.
public struct PrepSheet: Decodable, Equatable, Sendable {
    public enum Part: String, CaseIterable, Codable, Sendable { case ask, say, usual, know }

    public struct Item: Equatable, Sendable {
        public var q: String
        public var tells: String       // ask: what it tells them
        public var then: String        // ask: what to ask next
        public var long: [String]      // say, usual: the long version. know: its lines
        public var angle: String       // the group's name, unless it is one of the best
        public var gold: Bool          // one of the best: it starts with a ribbon
    }
    public struct Group: Equatable, Sendable {
        public var name: String
        public var gold: Bool
        public var items: [Item]
    }
    public struct Story: Equatable, Sendable, Identifiable {
        public var id: String
        public var hue: UInt32
        public var icon: String        // an SVG path on a 24 by 24 grid, drawn as a stroke
        public var name: String
        public var number: String
        public var beats: [String]
        public var proves: String
    }
    /// How to open, which story, how to land it.
    public struct Answer: Equatable, Sendable {
        public var open: String
        public var story: String?
        public var land: String
    }
    public struct Pair: Equatable, Sendable { public var a: String; public var b: String }
    public struct Intro: Equatable, Sendable {
        public var sub: String
        public var tags: [String]
        public var first: [Pair]
        public var co: String
        public var people: String
        public var path: [String]
        public var words: [Pair]
    }

    public var n: Int
    public var who: String
    public var title: String
    public var how: String
    public var keep: [String]
    public var groups: [Part: [Group]]
    public var stories: [Story]
    public var intro: Intro?
    var answers: [Part: [Answer]]

    public init(from decoder: Decoder) throws {
        let o = try Loose(from: decoder)
        guard case .map = o else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "not a sheet")) }
        n = Int(o["n"].number ?? 0)
        who = o["who"].text
        title = o["title"].text
        how = o["how"].text
        keep = o["keep"].texts
        var g: [Part: [Group]] = [:]
        for part in Part.allCases {
            g[part] = o[part.rawValue].list.compactMap { row in
                let name = row[0].text, gold = row[1].isOn
                let items: [Item] = row[2].list.compactMap { x in
                    let q = x[0].text
                    guard !q.isEmpty else { return nil }
                    return part == .ask ? Item(q: q, tells: x[1].text, then: x[2].text, long: [], angle: gold ? "" : name, gold: gold)
                                        : Item(q: q, tells: "", then: "", long: x[1].texts, angle: gold ? "" : name, gold: gold)
                }
                return items.isEmpty ? nil : Group(name: name, gold: gold, items: items)
            }
        }
        groups = g
        let s = o["story"]
        // A JSON object keeps no order, so the deck goes in the order the answers first use them, then the rest.
        let ans = o["ans"].list + o["usualAns"].list
        var keys: [String] = []
        for k in ans.map({ $0[1].text }) + s.map.keys.sorted() where !k.isEmpty && s.map[k] != nil && !keys.contains(k) { keys.append(k) }
        stories = keys.compactMap { k in
            let x = s[k], name = x[2].text
            guard !name.isEmpty else { return nil }
            return Story(id: k, hue: PrepSheet.hue(x[0].text), icon: x[1].text, name: name, number: x[3].text, beats: x[4].texts, proves: x[5].text)
        }
        let read: (Loose) -> [Answer] = { $0.list.map { a in Answer(open: a[0].text, story: a[1].text.isEmpty ? nil : a[1].text, land: a[2].text) } }
        answers = [.say: read(o["ans"]), .usual: read(o["usualAns"])]
        let i = o["intro"]
        if case .map = i {
            let pairs: (Loose) -> [Pair] = { $0.list.compactMap { p in p[0].text.isEmpty ? nil : Pair(a: p[0].text, b: p[1].text) } }
            intro = Intro(sub: i["sub"].text, tags: i["tags"].texts, first: pairs(i["first"]), co: i["co"].text, people: i["people"].text,
                          path: i["path"].texts, words: pairs(i["words"]))
        }
    }

    /// Every question of one part, in the sheet's own order.
    public func items(_ part: Part) -> [Item] { (groups[part] ?? []).flatMap(\.items) }
    public func answer(_ part: Part, _ i: Int) -> Answer? { answers[part]?[safe: i] }
    public func story(_ key: String?) -> Story? { key.flatMap { k in stories.first { $0.id == k } } }
    /// The questions a story answers, for "Use it for".
    public func uses(_ story: String) -> [(part: Part, i: Int)] {
        [Part.say, .usual].flatMap { p in (answers[p] ?? []).enumerated().compactMap { $0.element.story == story ? (p, $0.offset) : nil } }
    }
    public var isEmpty: Bool { Part.allCases.allSatisfy { items($0).isEmpty } && stories.isEmpty && intro == nil }

    static func hue(_ text: String) -> UInt32 {
        let t = text.hasPrefix("#") ? String(text.dropFirst()) : text
        guard t.count == 6, let v = UInt32(t, radix: 16) else { return 0x4A2C16 }
        return v
    }

}

/// His own order, how ready he is on each (1 to 3: shaky, close, got it), and his own words. Kept on the Mac, so a reinstall keeps it.
public struct PrepMine: Equatable, Sendable {
    public struct Part: Equatable, Sendable {
        public var order: [Int] = []
        public var lit: [Int: Int] = [:]
        public var txt: [Int: String] = [:]
        public var q: [Int: String] = [:]       // say, usual: his wording of their question
        public var lead: Set<Int>?          // his ribbons. Nil until he touches one: then the best ones carry them
        public init() {}
    }
    public var n: Int
    public var parts: [PrepSheet.Part: Part]
    public init(n: Int = 0, parts: [PrepSheet.Part: Part] = [:]) { self.n = n; self.parts = parts }

    init(_ o: Loose) {
        n = Int(o["n"].number ?? 0)
        var p: [PrepSheet.Part: Part] = [:]
        for w in [PrepSheet.Part.ask, .say, .usual] {
            let x = o[w.rawValue]
            var m = Part()
            m.order = x["order"].list.compactMap { $0.number.map(Int.init) }
            for (k, v) in x["lit"].map { if let i = Int(k), let n = v.number, (1...3).contains(Int(n)) { m.lit[i] = Int(n) } }
            for (k, v) in x["txt"].map { if let i = Int(k), !v.text.isEmpty { m.txt[i] = v.text } }
            if w != .ask { for (k, v) in x["q"].map { if let i = Int(k), !v.text.isEmpty { m.q[i] = v.text } } }
            if case .list(let l) = x["lead"] { m.lead = Set(l.compactMap { $0.number.map(Int.init) }) }
            else if case .map(let l) = x["lead"] { m.lead = Set(l.compactMap { $0.value.isOn ? Int($0.key) : nil }) }
            p[w] = m
        }
        parts = p
    }

    public func lit(_ w: PrepSheet.Part, _ i: Int) -> Int { parts[w]?.lit[i] ?? 0 }
    public func own(_ w: PrepSheet.Part, _ i: Int) -> String? { parts[w]?.txt[i] }
    public func question(_ w: PrepSheet.Part, _ i: Int) -> String? { w == .ask ? parts[w]?.txt[i] : parts[w]?.q[i] }

    /// His order when it still covers every question, the sheet's own order when it doesn't.
    public func order(_ w: PrepSheet.Part, count: Int) -> [Int] {
        let o = (parts[w]?.order ?? []).filter { (0..<count).contains($0) }
        return Set(o).count == count && o.count == count ? o : Array(0..<count)
    }
    /// A gold ribbon: a question he leads with.
    public func isLead(_ w: PrepSheet.Part, _ i: Int, in sheet: PrepSheet) -> Bool {
        if let l = parts[w]?.lead { return l.contains(i) }
        return sheet.items(w)[safe: i]?.gold == true
    }
    /// The ribbon turned on moves it up with the other ribboned ones; turned off, it drops just below them.
    public func ribbon(_ w: PrepSheet.Part, _ i: Int, on: Bool, in sheet: PrepSheet) -> (lead: [Int], order: [Int]) {
        let n = sheet.items(w).count
        var lead = Set((0..<n).filter { $0 != i && isLead(w, $0, in: sheet) })
        if on { lead.insert(i) }
        var o = order(w, count: n).filter { $0 != i }
        let at = o.filter { lead.contains($0) }.count
        o.insert(i, at: min(at, o.count))
        return (lead.sorted(), o)
    }
    /// Shaky first: least ready first, his order kept among the same.
    public func shakyFirst(_ w: PrepSheet.Part, count: Int) -> [Int] {
        order(w, count: count).enumerated().sorted { (lit(w, $0.element), $0.offset) < (lit(w, $1.element), $1.offset) }.map(\.element)
    }

    /// What the phone shows at once, before the Mac has it.
    mutating func apply(_ tap: Tap, sheet: PrepSheet? = nil) {
        guard tap.path == "prepmine", let w = tap.text("w").flatMap(PrepSheet.Part.init(rawValue:)) else { return }
        var m = parts[w] ?? Part()
        if let o = tap.numbers("order") { m.order = o }
        if case .object(let l)? = tap.body["lead"], case .number(let i)? = l["i"], case .flag(let on)? = l["on"], let sheet {
            let r = ribbon(w, i, on: on, in: sheet)
            m.lead = Set(r.lead); m.order = r.order
        }
        if case .object(let l)? = tap.body["lit"], case .number(let i)? = l["i"], case .number(let n)? = l["n"] { m.lit[i] = n == 0 ? nil : n }
        if case .object(let l)? = tap.body["txt"], case .number(let i)? = l["i"], case .text(let t)? = l["text"] { m.txt[i] = t.isEmpty ? nil : t }
        if case .object(let l)? = tap.body["q"], case .number(let i)? = l["i"], case .text(let t)? = l["text"] { m.q[i] = t.isEmpty ? nil : t }
        parts[w] = m
    }
}

/// What GET /prep answers.
public struct PrepAnswer: Decodable, Equatable, Sendable {
    public var sheet: PrepSheet?
    public var mine: PrepMine
    public var making: Bool
    /// What the Mac noticed and asks to keep.
    public var learn: [Learned]
    enum Key: String, CodingKey { case prep, mine, making, learn }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        sheet = c.soft(PrepSheet.self, .prep).flatMap { $0.isEmpty ? nil : $0 }
        mine = PrepMine(c.soft(Loose.self, .mine) ?? .none)
        making = c.flag(.making)
        learn = c.list(.learn).filter(\.isWaiting)
        // A new interview starts a fresh one.
        if let s = sheet, mine.n != 0, s.n != 0, mine.n != s.n { mine = PrepMine(n: s.n) }
    }
    public init(sheet: PrepSheet?, mine: PrepMine = PrepMine(), making: Bool = false) { self.sheet = sheet; self.mine = mine; self.making = making; learn = [] }
    public static func read(_ data: Data) throws -> PrepAnswer { try JSONDecoder().decode(PrepAnswer.self, from: data) }

    /// With the taps that haven't reached the Mac yet.
    public func applying(_ taps: [Tap], co: String) -> PrepAnswer {
        var a = self
        for t in taps where t.path == "prepmine" && t.text("co") == co { a.mine.apply(t, sheet: sheet) }
        for t in taps where t.path == "learn" { a.learn.removeAll { $0.id == t.about } }
        return a
    }
}

/// Something the Mac noticed about what he likes and skips. Only used after his Keep.
public struct Learned: Decodable, Equatable, Identifiable, Sendable {
    public var id: String
    public var text: String
    public var state: String
    public var at: Date?
    public var co: String?
    enum Key: String, CodingKey { case id, text, state, at, co }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        text = (c.soft(String.self, .text) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, !text.isEmpty else { throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "empty")) }
        state = c.soft(String.self, .state) ?? "proposed"
        at = c.date(.at)
        co = c.soft(String.self, .co)
    }
    public var isWaiting: Bool { state == "proposed" }
    public var isKept: Bool { state == "kept" }
    /// GET /learned
    public static func read(_ data: Data) throws -> [Learned] {
        struct Box: Decodable { var items: Lossy<Learned>? }
        return try JSONDecoder().decode(Box.self, from: data).items?.rows ?? []
    }
}
