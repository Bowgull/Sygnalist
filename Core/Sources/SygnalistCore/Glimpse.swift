import Foundation

/// The Claude widget's short words, as it had them.
public enum Short {
    /// Each pattern is read once. NSCache is safe from any thread.
    private static let made = NSCache<NSString, NSRegularExpression>()
    private static func re(_ pattern: String) -> NSRegularExpression? {
        if let kept = made.object(forKey: pattern as NSString) { return kept }
        guard let new = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
        made.setObject(new, forKey: pattern as NSString)
        return new
    }
    private static func match(_ pattern: String, _ text: String) -> [String?]? {
        guard let m = re(pattern)?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: text).map { String(text[$0]) } }
    }
    private static func swap(_ text: String, _ pattern: String, _ with: String) -> String {
        guard let re = re(pattern) else { return text }
        return re.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: NSRegularExpression.escapedTemplate(for: with))
    }
    /// Whole thousands: the tap opens the exact posting.
    private static func kay(_ n: String) -> String {
        let v = (Double(n.replacingOccurrences(of: ",", with: "")) ?? 0) / 1000
        return String(Int((v + 0.5).rounded(.down)))
    }

    /// "$79,000 to $93,000 CAD base" -> "$79-93K", "No pay listed" -> "". Anything else stays as written.
    public static func pay(_ v: String?) -> String {
        let s = v ?? ""
        if let m = match(#"\$\s?([\d,]{4,})(?:\.\d+)?\s*(?:to|-|\u2013)\s*\$?\s?([\d,]{4,})"#, s), let a = m[1], let b = m[2] { return "$" + kay(a) + "-" + kay(b) + "K" }
        if let m = match(#"^\$\s?([\d,]{4,})"#, s), let a = m[1] { return "$" + kay(a) + "K" }
        return match("^no pay", s) != nil ? "" : s
    }
    /// "about 2d (from the board)" -> "2d".
    public static func age(_ v: String?) -> String {
        let s = v ?? ""
        if let m = match(#"(\d+)\s*([hdw])"#, s), let n = m[1], let u = m[2] { return n + u.lowercased() }
        return String(s.prefix(8))
    }
    /// Every job is in his home city or remote, so the home city goes: with home "Springfield",
    /// "Springfield hybrid, 2 days" -> "Hybrid 2 days", "Springfield on-site" -> "On-site". "Remote Canada" -> "Remote".
    /// No home, and no city is dropped.
    public static func place(_ v: String?, home: String? = nil) -> String {
        var s = v ?? ""
        if let home = home?.trimmingCharacters(in: .whitespacesAndNewlines), !home.isEmpty {
            let city = NSRegularExpression.escapedPattern(for: home)
            s = swap(s, "^" + city + #"\s+hybrid,?\s*"#, "Hybrid ")
            s = swap(s, "^" + city + #"\s+on-?site.*"#, "On-site")
        }
        s = swap(s, #"^Remote\s+Canada$"#, "Remote")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    /// His home city: the first place in his Places setting, as the Mac has it. "Springfield (hybrid), remote" -> "Springfield".
    public static func home(_ settings: [String: String]) -> String? {
        let first = (settings["Places"] ?? "").components(separatedBy: CharacterSet(charactersIn: ",;/\n|"))[0]
        let words = name(swap(first, #"\s+(or|and)\s.*$"#, "")).components(separatedBy: " ")
        let city = words.prefix { !["hybrid", "on-site", "onsite", "remote", "only", "area"].contains($0.lowercased()) }.joined(separator: " ")
        return city.isEmpty ? nil : city
    }
    /// "Acme (Acme Pay / Acme Books)" -> "Acme".
    public static func name(_ v: String?) -> String {
        swap(swap(v ?? "", #"\s*\([^)]*\)\s*"#, " "), #"\s+"#, " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    /// Whole words that fit in max letters, never cut with dots.
    public static func upTo(_ v: String, _ max: Int) -> String {
        var out: [String] = []
        for x in v.components(separatedBy: .whitespacesAndNewlines).filter({ !$0.isEmpty }) {
            if (out + [x]).joined(separator: " ").utf16.count > max { break }
            out.append(x)
        }
        return swap(out.joined(separator: " "), #"\s*[&,/:-]$"#, "")
    }
    /// "Senior Customer Success Manager, Mid-Market" -> "Customer Success".
    public static func role(_ v: String?, _ max: Int = 22) -> String {
        let first = name(v).components(separatedBy: ",")[0]
        return upTo(swap(first, #"^(Intermediate|Senior|Junior|Sr\.?|Jr\.?|Associate)\s+"#, ""), max)
    }
    /// A person's part in hiring, in plain words.
    public static func part(_ role: String?) -> String {
        switch role ?? "" {
        case "recruiter": return "recruiter"
        case "talent": return "talent"
        case "hiring_manager", "hiring", "manager": return "hiring manager"
        case "peer": return "teammate"
        default: return "contact"
        }
    }
    /// One line that always fits: pay, place, and the age only when there is room for it.
    public static func meta(pay: String, place: String, posted: String, room: Int = 24) -> (pay: String, rest: String) {
        let p = pay.isEmpty ? "No pay" : pay, full = [place, posted].filter { !$0.isEmpty }
        let rest: [String]
        if (p + full.joined(separator: " · ")).utf16.count <= room { rest = full }
        else if (p + place).utf16.count <= room { rest = Array(full.prefix(1)) }
        else { rest = [place.components(separatedBy: " ")[0]] }
        return (p, ([""] + rest.filter { !$0.isEmpty }).joined(separator: " · "))
    }
}

/// What the Claude widget drew, worked out from the Mac's answer and the taps still waiting.
/// The rows stay as the Mac has them; a tap only lights its row until the Mac takes it away.
public struct Glimpse: Sendable {
    public struct Person: Equatable, Sendable {
        public var n: Int               // its place in the card's list: the tap names it so
        public var name: String
        public var role: String?
        public var state: String
        public var isBusy: Bool { state == "queued" || state == "sending" }
    }
    public enum Stand: Equatable, Sendable { case ready, own, check }
    public struct Need: Equatable, Identifiable, Sendable {
        public var card: Card
        public var title: String
        public var line: String
        public var people: [Person]
        public var id: String { card.id }
        public var kind: Card.Kind { card.kind }
        public var logo: String? { card.logo }
        public var applyState: String { card.apply?.state ?? "" }
        public var sendState: String { card.send?.state ?? "" }
        public var isHuman: Bool { [.reply, .accepted, .invite].contains(kind) }
        /// "Pat Example · Acme" -> "Pat Example".
        public var who: String { title.components(separatedBy: " · ")[0] }
        /// The person's name on a person card, the title on anything else.
        public var head: String { kind == .accepted || kind == .invite ? who : title }
        public var isApplying: Bool { applyState == "queued" || applyState == "applying" }
        public var isSending: Bool { sendState == "queued" || sendState == "sending" }
        /// Where a finished resume stands, by the app's own rules.
        public var stand: Stand {
            let ok = card.ok, left = (card.pdf != nil && ok?.pdf != true) || (card.answers?.isEmpty == false && ok?.answers != true)
            if card.pdf == nil || left { return .check }
            if card.account == true || card.noLink == true { return .own }
            return applyState == "stopped" || applyState == "maybe" ? .check : .ready
        }
    }
    public struct JobRow: Equatable, Identifiable, Sendable {
        public var job: Job
        public var company: String, role: String, pay: String, place: String, posted: String, source: String
        public var id: String { job.id }
        public var logo: String? { job.logo }
    }
    public struct Prep: Equatable, Identifiable, Sendable {
        public enum Step: Equatable, Sendable { case making, failed, line }
        public var making: Making
        public var title: String
        public var step: Step
        public var started: Date?
        public var typical: TimeInterval
        public var id: String { making.id }
        public var logo: String? { making.logo }
        /// What the Mac is doing, as the Claude widget said it.
        public var doing: String { Glimpse.doing(making.kind) }
    }
    /// One thing the Mac has in hand, for the Working on it row.
    public struct Work: Equatable, Sendable {
        public var title: String
        public var logo: String?
        public var on: Bool
        public var doing: String
        public var started: Date?
        public var typical: TimeInterval?
    }

    public let needs: [Need]
    /// Every new job, the tapped ones too; `fresh` leaves those out.
    public let allFresh: [JobRow]
    public let prep: [Prep]
    public let prepN: Int
    public let taps: [Tap]
    public let scan: Scan

    public init(state s: MacState, taps: [Tap], now: Date = Date()) {
        self.taps = taps.filter { $0.due <= now }
        scan = s.scan
        needs = s.needs.filter { !$0.title.isEmpty && $0.computer?.state != "sent" }.prefix(20).map { c in
            let person = c.kind == .accepted || c.kind == .invite
            let people = (c.people ?? []).prefix(6).enumerated().map { n, p in Person(n: n, name: String(p.name.prefix(40)), role: p.role.map { String($0.prefix(20)) }, state: p.state ?? "") }
                .filter { !$0.name.isEmpty && ["ready", "failed", "queued", "sending"].contains($0.state) }
            return Need(card: c, title: String((person ? c.title : Short.name(c.title)).prefix(40)), line: String((c.line ?? "").prefix(60)), people: people)
        }
        let home = Short.home(s.settings)
        allFresh = s.fresh.filter { !$0.id.isEmpty && !$0.company.isEmpty }.prefix(8).map { j in
            JobRow(job: j, company: String(Short.name(j.company).prefix(40)), role: String(Short.name(j.role).prefix(60)), pay: Short.pay(j.pay),
                   place: Short.place(j.place, home: home), posted: Short.age(j.posted), source: String((j.source ?? "").prefix(20)))
        }
        let titled = s.preparing.filter { !$0.title.isEmpty }
        prepN = titled.filter { !$0.hasFailed }.count
        prep = titled.prefix(4).map { m in
            Prep(making: m, title: String(Short.name(m.title).prefix(40)), step: m.isMaking ? .making : m.hasFailed ? .failed : .line,
                 started: m.startedAt, typical: min(20, max(1, ((m.typical ?? 0) > 0 ? m.typical! : 180_000) / 60_000)) * 60)
        }
    }

    // MARK: Taps he made that the Mac doesn't have yet

    /// A tap on a key: apply, skip, add, no, accept, pass. Add and no name a person by her place on the card.
    public func tapped(_ what: String, _ id: String, person n: Int? = nil) -> Bool {
        taps.contains { t in
            guard t.about == id else { return false }
            switch what {
            case "apply", "skip": return t.path == what
            case "add", "no": return t.path == "person" && t.text("what") == what && t.number("i") == n
            case "accept", "pass": return t.path == "invite" && t.text("what") == what
            default: return false
            }
        }
    }
    /// The job's tap, when there is one: "apply" or "skip".
    public func did(_ job: JobRow) -> String? { tapped("skip", job.id) ? "skip" : tapped("apply", job.id) ? "apply" : nil }
    public var fresh: [JobRow] { allFresh.filter { did($0) == nil } }
    /// What the Mac has in hand needs nothing from him.
    public var mine: [Need] { needs.filter { !$0.isApplying && !$0.isSending && !(!$0.people.isEmpty && $0.people.allSatisfy(\.isBusy)) } }
    /// Changes when the list does: the pages go back to the first.
    public var sig: String { (needs.map(\.id) + allFresh.map(\.id) + prep.map(\.id)).joined(separator: ",") }

    public static func doing(_ kind: String) -> String {
        switch kind {
        case "resume": return "Making your resume"
        case "people": return "Finding people"
        case "prep": return "Making your prep sheet"
        case "reply": return "Writing the reply"
        case "followup": return "Writing the follow-up"
        default: return "Working on it"
        }
    }

    /// Everything the Mac is on, in the Claude widget's order.
    public var work: [Work] {
        var out: [Work] = needs.filter(\.isApplying).map { Work(title: $0.title, logo: $0.logo, on: $0.applyState == "applying", doing: "Applying") }
        for x in needs { out += x.people.filter(\.isBusy).map { Work(title: $0.name, logo: x.logo, on: $0.state == "sending", doing: "Adding on LinkedIn") } }
        out += needs.filter(\.isSending).map { Work(title: $0.who, logo: $0.logo, on: $0.sendState == "sending", doing: "Sending your message") }
        for p in prep where p.step != .failed { out.append(Work(title: p.title, logo: p.logo, on: p.step == .making, doing: p.doing, started: p.started, typical: p.typical)) }
        return out
    }
    /// The one on the Working on it row, and how many wait behind it.
    public var working: (Work, more: Int)? {
        let all = work
        guard let x = all.first(where: \.on) ?? all.first else { return nil }
        return (x, all.count - 1 + max(0, prepN - prep.filter { $0.step != .failed }.count))
    }

    // MARK: Medium: one row per page

    public enum Row: Equatable, Sendable {
        case trail, work, need(Need), failed(Prep), job(JobRow)
        public var key: String {
            switch self {
            case .trail: return "trail"
            case .work: return "work"
            case .need(let x): return "need " + x.id
            case .failed(let p): return "prep " + p.id
            case .job(let j): return "job " + j.id
            }
        }
    }
    /// The scan while it runs, a real person, what the Mac is on, the rest, what failed, then new jobs.
    public func medium(scanning: Bool) -> [Row] {
        let mine = self.mine
        return (scanning ? [.trail] : []) + mine.filter(\.isHuman).map(Row.need) + (work.isEmpty ? [] : [.work])
            + mine.filter { !$0.isHuman }.map(Row.need) + prep.filter { $0.step == .failed }.map(Row.failed) + fresh.map(Row.job)
    }

    // MARK: Large: sections, packed into pages

    public enum Piece: Equatable, Sendable {
        case section(String, count: Int, scan: Bool)
        case group(Need, count: Int)
        case need(Need, plain: Bool)
        case invite(Need)
        case person(Need, Person)
        case slip(Need, sub: String, bad: Bool, dark: Bool)
        case prep(Prep)
        case job(JobRow)
        case empty(String, icon: String)
    }
    public struct Block: Equatable, Sendable {
        public var piece: Piece
        public var h: Double
        public var isHead = false
        public var isSection: Bool { if case .section = piece { return true }; return false }
        public var isGroup: Bool { if case .group = piece { return true }; return false }
        public var inGroup = false
        public var lines: Int { h == Glimpse.jobH ? 3 : h == Glimpse.rowH ? 2 : 1 }
    }
    public static let gap = 6.0, sectionH = 32.0, groupH = 20.0, rowH = 44.0, jobH = 56.0, mostLines = 16

    /// - Parameter scanning: New jobs shows while the Mac looks for them, even with none in it.
    public func large(scanning: Bool) -> [Block] {
        var blocks: [Block] = []
        func push(_ h: Double, _ p: Piece, head: Bool = false, inGroup: Bool = false) { blocks.append(Block(piece: p, h: h, isHead: head, inGroup: inGroup)) }
        let his = needs.filter { !$0.isApplying }, going = needs.filter(\.isApplying)
        let urgent = his.filter(\.isHuman), groups = his.filter { $0.kind == .people && !$0.people.isEmpty }
        let others = his.filter { !$0.isHuman && $0.kind != .resume && !groups.contains($0) }
        func slipH(_ sub: String) -> Double { sub.utf16.count > 34 ? Glimpse.jobH : Glimpse.rowH }
        if !urgent.isEmpty {
            push(Glimpse.sectionH, .section("Needs you", count: urgent.count, scan: false), head: true)
            for x in urgent {
                if x.kind == .invite { push(Glimpse.rowH, .invite(x)); continue }
                push(x.line.utf16.count <= 30 ? Glimpse.rowH : Glimpse.jobH, .need(x, plain: true))
            }
        }
        if groups.count + others.count > 0 {
            push(Glimpse.sectionH, .section("People", count: groups.count + others.count, scan: false), head: true)
            for x in groups {
                push(Glimpse.groupH, .group(x, count: x.people.count), head: true)
                for p in x.people { push(Glimpse.rowH, .person(x, p), inGroup: true) }
            }
            for x in others { push(Glimpse.rowH, .need(x, plain: false)) }
        }
        for (words, at) in [("Ready to apply", Stand.ready), ("Resumes to check", .check), ("Yours to send", .own)] {
            let xs = his.filter { $0.kind == .resume && $0.stand == at }
            guard !xs.isEmpty else { continue }
            push(Glimpse.sectionH, .section(words, count: xs.count, scan: false), head: true)
            for x in xs {
                let (sub, bad) = slipSub(x)
                push(slipH(sub), .slip(x, sub: sub, bad: bad, dark: false))
            }
        }
        if going.count + prep.count > 0 {
            push(Glimpse.sectionH, .section("Working on it", count: going.count + prep.count, scan: false), head: true)
            for x in going { push(Glimpse.rowH, .slip(x, sub: x.applyState == "applying" ? "Applying" : "In line to apply", bad: false, dark: true)) }
            for p in prep { push(p.step == .making ? Glimpse.jobH : Glimpse.rowH, .prep(p)) }
        }
        if !allFresh.isEmpty || scanning {
            push(Glimpse.sectionH, .section("New jobs", count: fresh.count, scan: scanning), head: true)
            if allFresh.isEmpty { push(Glimpse.rowH, .empty("Looking for jobs", icon: "binoculars")) }
            for j in allFresh.prefix(12) { push(Glimpse.jobH, .job(j)) }
        }
        if blocks.isEmpty { push(Glimpse.rowH, .empty("All clear", icon: "check")) }
        return blocks
    }

    /// The small line under a resume's company.
    func slipSub(_ x: Need) -> (String, Bool) {
        if x.applyState == "stopped" { return ("It stopped. See why", true) }
        if x.applyState == "maybe" { return ("Check if it went", true) }
        if x.stand == .own { return (x.card.account == true ? "At your computer" : "On their site", false) }
        let role = String(Short.name(x.card.role).prefix(80))
        return (role.isEmpty ? x.line : role, false)
    }

    /// Packs the blocks into pages that fit `room` points. A header never ends a page; a page that starts mid-section
    /// repeats its header, and mid-company its company line, so a person's Add key always has the company over it.
    public static func pages(_ blocks: [Block], room: Double, lines most: Int = Glimpse.mostLines) -> [[Block]] {
        var pages: [[Block]] = [[]], used = 0.0, lines = 0, sect: Block?, grp: Block?
        for (i, b) in blocks.enumerated() {
            if b.isSection { sect = b; grp = nil } else if b.isGroup { grp = b }
            var need = b.h, more = b.lines, k = i
            while blocks[k].isHead && k + 1 < blocks.count { need += gap + blocks[k + 1].h; more += blocks[k + 1].lines; k += 1 }
            if (used + need > room || lines + more > most) && !pages[pages.count - 1].isEmpty {
                pages.append([]); used = 0; lines = 0
                let carry = b.isSection ? [] : [sect].compactMap { $0 } + (b.inGroup ? [grp].compactMap { $0 } : [])
                for c in carry { pages[pages.count - 1].append(c); used += c.h + gap; lines += c.lines }
            }
            pages[pages.count - 1].append(b); used += b.h + gap; lines += b.lines
        }
        return pages
    }

    // MARK: Small: one card per page

    public enum Slip: Equatable, Sendable { case interview, need(Need), prep(Prep), job(JobRow) }
    /// Needs you, the interview first when one is booked, or the new jobs.
    public func small(new: Bool, interview: Bool) -> [Slip] {
        new ? fresh.map(Slip.job) : (interview ? [.interview] : []) + needs.map(Slip.need) + prep.map(Slip.prep)
    }

    // MARK: Pictures

    /// The board's own logo, by its name in the scan.
    public static func board(_ name: String?) -> String? {
        let keys = ["Indeed": "indeed", "ZipRecruiter": "ziprecruiter", "LinkedIn jobs": "linkedin", "LinkedIn inbox": "linkedin", "Glassdoor": "glassdoor",
                    "Job Bank": "jobbank", "Workopolis": "workopolis", "Remote.co": "remoteco", "Himalayas": "himalayas"]
        return name.flatMap { keys[$0] }.map { "/jobs/logo/board" + $0 + ".png" }
    }
    /// Every board the scan goes through, in order, as the trail picture has them.
    public static let steps = ["LinkedIn inbox", "Indeed", "ZipRecruiter", "LinkedIn jobs", "Glassdoor", "Job Bank", "Workopolis", "Remote.co", "Company pages", "Himalayas", "Job emails"]
    /// The boards in a row, one picture.
    public static let trailArt = "/jobs/art/trail.png"

    /// The pictures one row needs, its logo first.
    public func pictures(_ r: Row) -> [String] {
        switch r {
        case .trail: return [Glimpse.trailArt] + [Glimpse.board(scan.step)].compactMap { $0 }
        case .work: return [working?.0.logo].compactMap { $0 }
        case .need(let x): return [x.logo].compactMap { $0 }
        case .failed(let p): return [p.logo].compactMap { $0 }
        case .job: return []
        }
    }
    public func pictures(_ b: Block) -> [String] {
        switch b.piece {
        case .section(_, _, let scan): return scan ? [Glimpse.board(self.scan.step)].compactMap { $0 } : []
        case .need(let x, _), .invite(let x), .person(let x, _), .slip(let x, _, _, _): return [x.logo].compactMap { $0 }
        case .prep(let p): return [p.logo].compactMap { $0 }
        case .job(let j): return [j.logo, Glimpse.board(j.source)].compactMap { $0 }
        case .group, .empty: return []
        }
    }
    /// At most `most`, each once: the widget has about 30 MB.
    public static func few(_ names: [String], most: Int = 12) -> [String] {
        var seen: Set<String> = [], out: [String] = []
        for n in names where !seen.contains(n) && out.count < most { seen.insert(n); out.append(n) }
        return out
    }
}

/// Which page each widget size is on. A new list sends it back to the first.
public struct Pager: Codable, Equatable, Sendable {
    public var page: [String: Int] = [:]
    public var new: [String: Bool] = [:]
    public var sig: [String: String] = [:]
    public init() {}
    public func at(_ size: String, of n: Int) -> Int { min(max(0, page[size] ?? 0), max(0, n - 1)) }
    /// One more, and back round after the last, so the key never moves under his thumb.
    public mutating func turn(_ size: String, of n: Int) { page[size] = (at(size, of: n) + 1) % max(1, n) }
    /// Small's flip key: Needs or New. Each side starts on its first card.
    public mutating func flip(_ size: String) { new[size] = !(new[size] ?? false); page[size] = 0 }
    public mutating func settle(_ size: String, sig s: String) { if sig[size] != s { sig[size] = s; page[size] = 0 } }
}
