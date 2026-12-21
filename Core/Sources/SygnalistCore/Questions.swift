import Foundation

extension Card {
    /// One question on their form, with what the Mac would say.
    public struct Answer: Codable, Equatable, Sendable {
        public var q: String
        public var a: String?            // sure of it
        public var guess: String?        // not sure: he has to look
        public var why: String?          // where the guess came from, or why there is none
        public var own: Bool             // they want his own words
        public var pick: [String]        // the form's choices
        public var many: Bool            // more than one may be picked
        public var loose: Bool           // a plain yes or no, and he may still write his own
        enum CodingKeys: String, CodingKey { case q, a, guess, why, own, pick, many, loose }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            q = try c.decode(String.self, forKey: .q)
            a = c.soft(String.self, .a); guess = c.soft(String.self, .guess).nonEmpty; why = c.soft(String.self, .why).nonEmpty
            own = c.flag(.own); many = c.flag(.many); loose = c.flag(.loose)
            pick = c.list(.pick)
        }
        public var isSure: Bool { a.flatMap(\.trimmed) != nil }
    }

    /// The one button for all their questions.
    public var questionsWord: String? {
        guard let n = answers?.count, n > 0 else { return nil }
        if ok?.answers == true { return n == 1 ? "Your answer" : "Your \(n) answers" }
        return toCheck ?? (n == 1 ? "Check 1 answer" : "Check \(n) answers")
    }
    /// "2 questions to check", when the Mac isn't sure of some.
    var toCheck: String? { blankAnswers == 0 ? nil : blankAnswers == 1 ? "1 question to check" : "\(blankAnswers) questions to check" }
}

/// Every answer on one sheet, and one yes for all of them. Nothing the Mac only guessed counts until that yes.
public struct Questions: Equatable, Sendable {
    /// How one is answered.
    public enum Way: Equatable, Sendable {
        case keys       // a few short choices, side by side
        case menu       // a longer list
        case line       // words that are there already, with a pencil
        case write      // nothing there yet, or he is changing it
    }
    public let card: Card
    /// What he typed or picked, by the Mac's order.
    public private(set) var typed: [Int: String] = [:]
    /// The ones he is writing himself.
    public private(set) var writing: Set<Int> = []

    public init(_ card: Card) { self.card = card }
    var answers: [Card.Answer] { card.answers ?? [] }

    /// The ones the Mac isn't sure of come first.
    public var order: [Int] { answers.indices.filter { !answers[$0].isSure } + answers.indices.filter { answers[$0].isSure } }
    public func now(_ i: Int) -> String { typed[i] ?? answers[i].a?.trimmed ?? answers[i].guess ?? "" }
    public func way(_ i: Int) -> Way {
        let a = answers[i], t = now(i)
        if writing.contains(i) { return .write }
        if !a.pick.isEmpty, !a.loose || t.isEmpty || a.pick.contains(t) {
            let short = a.pick.count <= 3 && a.pick.allSatisfy { $0.count <= 16 } && a.pick.joined().count <= 30
            return a.many || short ? .keys : .menu
        }
        return a.isSure || a.guess != nil ? .line : .write
    }
    public func isPicked(_ i: Int, _ choice: String) -> Bool { answers[i].many ? Questions.parts(now(i)).contains(choice) : now(i) == choice }
    /// The small line under one he should look at.
    public func hint(_ i: Int) -> String? {
        let a = answers[i]
        guard !a.isSure, a.guess != nil || a.why != nil else { return nil }
        return [a.guess == nil ? nil : "Best guess.", a.why].compactMap { $0 }.joined(separator: " ")
    }

    public mutating func write(_ i: Int) { writing.insert(i) }
    public mutating func type(_ i: Int, _ text: String) { writing.insert(i); typed[i] = String(text.prefix(600)) }
    public mutating func pick(_ i: Int, _ choice: String) {
        writing.remove(i)
        guard answers[i].many else { typed[i] = choice; return }
        let had = Questions.parts(now(i))
        typed[i] = answers[i].pick.filter { ($0 == choice) != had.contains($0) }.joined(separator: "; ")
    }

    public var texts: [String] { answers.indices.map { now($0).trimmed ?? "" } }
    /// Nothing is left empty, and each choice is one of the form's own.
    public var isFull: Bool {
        !answers.isEmpty && answers.indices.allSatisfy { i in
            let a = answers[i], t = texts[i]
            if t.isEmpty { return false }
            return a.pick.isEmpty || a.loose || (a.many ? Questions.parts(t).allSatisfy(a.pick.contains) : a.pick.contains(t))
        }
    }
    /// Said yes to already, and nothing changed since.
    public var isDone: Bool { card.ok?.answers == true && typed.isEmpty }
    static func parts(_ t: String) -> [String] { t.components(separatedBy: ";").compactMap(\.trimmed) }
}

extension Tap {
    /// His yes to everything the sheet showed, in the Mac's order. All of it counts or none does.
    public static func okAnswers(_ sheet: Questions) -> Tap? {
        guard sheet.isFull, let sha = sheet.card.sha?.answers.nonEmpty else { return nil }
        return Tap("okanswers", ["id": .text(sheet.card.id), "seen": .text(sha), "texts": .list(sheet.texts)], title: "Your answers for " + sheet.card.title, saw: sha)
    }
}
