#if DEBUG
import Foundation
import SygnalistCore

/// A pretend Mac inside the app, for tests and pictures. Everything it says is made up, and it isn't in the real build.
final class FixtureWire: Wire, @unchecked Sendable {
    private let lock = NSLock()
    private var state: [String: Any]
    /// "offline": never answers. "lost": takes the first tap and loses the answer.
    private let mood: String
    private var lost = false
    private var prep: [String: Any]?
    /// What the pretend Mac noticed. A pass makes one; only Keep keeps it.
    private var notes: [[String: Any]] = []
    /// Made-up spares for Pass, one each time.
    private var spares: [String: [[Any]]] = [
        "ask": [["When a school is about to renew, what do you look at first?", "You think about renewals before the date, not on it.", "“Who on the team sees that first?”"]],
        "say": [["How do you handle pressure?", ["I keep a list, I pick the one thing that matters today, and I tell people early when something will slip."]]],
        "usual": [["Why should we hire you?", ["I can take over clients and keep them, and I get new ones going fast."]]],
    ]
    private func prepped() -> [String: Any] {
        if prep == nil, let url = Bundle.main.url(forResource: "prep", withExtension: "json"), let d = try? Data(contentsOf: url) { prep = try? JSONSerialization.jsonObject(with: d) as? [String: Any] }
        var p = prep ?? [:]
        p["learn"] = notes.filter { $0["state"] as? String == "proposed" }
        return p
    }
    /// His marks, and Pass, as the Mac keeps them.
    private func mine(_ b: [String: Any]) -> Bool {
        guard b["co"] as? String == "tidewhistle", let w = b["w"] as? String else { return false }
        var p = prepped(), m = p["mine"] as? [String: Any] ?? [:], part = m[w] as? [String: Any] ?? [:]
        if let o = b["order"] { part["order"] = o }
        if let l = b["lead"] as? [String: Any], let i = l["i"] as? Int {
            var lead = Set(part["lead"] as? [Int] ?? [0, 1, 2]); if l["on"] as? Bool == true { lead.insert(i) } else { lead.remove(i) }
            let n = 12, old = (part["order"] as? [Int]).flatMap { $0.count == n ? $0 : nil } ?? Array(0..<n)
            var o = old.filter { $0 != i }; o.insert(i, at: o.filter { lead.contains($0) }.count)
            part["lead"] = lead.sorted(); part["order"] = o
        }
        if let l = b["q"] as? [String: Any], let i = l["i"] as? Int { var x = part["q"] as? [String: Any] ?? [:]; x[String(i)] = (l["text"] as? String ?? "").isEmpty ? nil : l["text"]; part["q"] = x }
        if let l = b["lit"] as? [String: Any], let i = l["i"] as? Int { var x = part["lit"] as? [String: Any] ?? [:]; x[String(i)] = (l["n"] as? Int ?? 0) == 0 ? nil : l["n"]; part["lit"] = x }
        if let l = b["txt"] as? [String: Any], let i = l["i"] as? Int { var x = part["txt"] as? [String: Any] ?? [:]; x[String(i)] = (l["text"] as? String ?? "").isEmpty ? nil : l["text"]; part["txt"] = x }
        if b["do"] as? String == "pass", let i = b["i"] as? Int {
            guard var sheet = p["prep"] as? [String: Any], var groups = sheet[w] as? [[Any]], var spare = spares[w], !spare.isEmpty else { return false }
            var n = 0
            for g in groups.indices {
                var items = groups[g][2] as! [Any]
                if i < n + items.count { items[i - n] = spare.removeFirst(); groups[g][2] = items; break }
                n += items.count
            }
            spares[w] = spare; sheet[w] = groups; p["prep"] = sheet
            notes.append(["id": "n\(notes.count + 1)", "text": "You passed on a question about the team. Ask fewer like it?", "state": "proposed", "co": "tidewhistle", "src": "pass"])
            for k in ["lit", "txt"] { var x = part[k] as? [String: Any] ?? [:]; x[String(i)] = nil; part[k] = x }
        }
        m[w] = part; p["mine"] = m; prep = p
        return true
    }

    init?(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"), let data = try? Data(contentsOf: url),
              let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        state = o; mood = UserDefaults.standard.string(forKey: "mood") ?? ""
    }

    func send(_ r: URLRequest) async throws -> (Data, Int) {
        try await Task.sleep(nanoseconds: 60_000_000)
        let path = r.url!.lastPathComponent
        if r.httpMethod != "POST" {
            if path.hasSuffix(".png") {
                let name = r.url!.path.contains("/file/") ? "resume" : String(path.dropLast(4))
                guard let url = Bundle.main.url(forResource: name, withExtension: "png") else { return (Data(), 404) }
                return (try Data(contentsOf: url), 200)
            }
            if mood == "offline", lock.withLock({ lost }) { throw URLError(.notConnectedToInternet) }
            if path == "learned" { return lock.withLock { ((try? JSONSerialization.data(withJSONObject: ["ok": true, "items": notes])) ?? Data(), 200) } }
            if path == "prep" {
                let co = URLComponents(url: r.url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "co" }?.value ?? ""
                let none: [String: Any] = ["ok": true, "prep": NSNull(), "mine": [String: Any](), "making": false]
                return lock.withLock { ((try? JSONSerialization.data(withJSONObject: co == "tidewhistle" ? prepped() : none)) ?? Data(), 200) }
            }
            return lock.withLock { lost = true; return ((try? JSONSerialization.data(withJSONObject: state)) ?? Data(), 200) }
        }
        if mood == "offline" { throw URLError(.notConnectedToInternet) }
        let body = (try? JSONSerialization.jsonObject(with: r.httpBody ?? Data())) as? [String: Any] ?? [:]
        return (Data(), lock.withLock { run(path, body) } ? 200 : 409)
    }

    /// Enough of the Mac to press every key and see it answer.
    private func run(_ path: String, _ b: [String: Any]) -> Bool {
        let id = b["id"] as? String ?? "", what = b["what"] as? String ?? ""
        var needs = state["needs"] as? [[String: Any]] ?? [], fresh = state["fresh"] as? [[String: Any]] ?? [], making = state["preparing"] as? [[String: Any]] ?? []
        defer { state["needs"] = needs; state["fresh"] = fresh; state["preparing"] = making }
        let n = needs.firstIndex { $0["id"] as? String == id }
        func set(_ key: String, _ sub: String, _ v: Any) { var o = needs[n!][key] as? [String: Any] ?? [:]; o[sub] = v; needs[n!][key] = o }
        switch path {
        case "skip", "apply":
            guard let i = fresh.firstIndex(where: { $0["id"] as? String == id }) else { return false }
            let j = fresh.remove(at: i)
            if path == "apply" { making.append(["id": id, "title": j["company"]!, "kind": "resume", "status": "preparing", "started": (state["at"] as! Double) - 4000, "typical": 150000, "logo": j["logo"] ?? NSNull()]) }
        case "retry":
            if let n { let c = needs.remove(at: n); making.append(["id": id, "title": c["title"]!, "kind": "reply", "read": true, "status": "preparing", "started": (state["at"] as! Double) - 2000, "typical": 180000, "logo": c["logo"] ?? NSNull()]) }
            else if let i = making.firstIndex(where: { $0["id"] as? String == id }) { making[i]["status"] = "queued"; making[i]["error"] = nil } else { return false }
        case "line":
            guard var l = state["line"] as? [String: Any], var rows = l["rows"] as? [[String: Any]] else { return false }
            let i = rows.firstIndex { $0["id"] as? String == id }
            switch b["what"] as? String {
            case "pause": l["paused"] = true
            case "start": l["paused"] = false
            case "next": guard let i, i > 0 else { return false }; rows.insert(rows.remove(at: i), at: 1)
            case "out": guard let i, i > 0 else { return false }; rows.remove(at: i)
            case "stop": guard i == 0 else { return false }; l["stopping"] = true
            default: return false
            }
            l["rows"] = rows; state["line"] = l
        case "act":
            if let n { needs.remove(at: n) } else if let i = making.firstIndex(where: { $0["id"] as? String == id }) { making.remove(at: i) } else { return false }
        case "approve": guard n != nil else { return false }; set("send", "state", "sending")
        case "change": guard let n else { return false }; needs[n]["draft"] = b["text"]
        case "okresume": guard n != nil else { return false }; set("ok", "pdf", true)
        case "okanswers":
            guard let n, let texts = b["texts"] as? [String], let a = needs[n]["answers"] as? [[String: Any]], texts.count == a.count else { return false }
            needs[n]["answers"] = zip(a, texts).map { q, t in var q = q; q["a"] = t; q["guess"] = nil; q["why"] = nil; return q }; set("ok", "answers", true); set("sha", "answers", "new")
        case "applyforme": guard n != nil else { return false }; set("apply", "state", "queued")
        case "atcomputer": guard n != nil else { return false }; set("computer", "state", "queued")
        case "person":
            guard let n, var p = needs[n]["people"] as? [[String: Any]], let i = b["i"] as? Int, p.indices.contains(i) else { return false }
            p[i]["state"] = what == "add" ? "queued" : "no"; needs[n]["people"] = p
        case "invite": guard let n else { return false }; if what == "accept" { set("send", "state", "queued") } else { needs.remove(at: n) }
        case "round", "note", "time": return rounds(path, b, what)
        case "chrome": state["chrome"] = ["waiting": false, "since": NSNull(), "why": ""]; state["queueWait"] = NSNull()     // the pretend Mac finds Chrome at once
        case "ask":
            var talks = state["talks"] as? [String: Any] ?? [:]; let k = Company.key(b["co"] as? String ?? "")
            var rows: [[String: Any]] = [["who": "you", "text": b["text"] ?? "", "at": state["at"]!]]
            if let p = b["prep"] as? [String: Any], let w = p["w"] as? String {
                // In the pretend Mac Claude answers at once, from made-up lines.
                let q = (p["i"] as? Int).map { w + ":" + String($0) } ?? w, t = b["text"] as? String ?? ""
                rows[0]["q"] = q
                if t == "Shorter" { rows.append(["who": "claude", "q": q, "use": true, "at": state["at"]!, "text": "I ask how they do it today, put it all on one page, train them live, then check in every week until they stop needing me."]) }
                else if t.hasPrefix("Play ") { rows.append(["who": "claude", "q": q, "as": String(t.dropFirst(5)), "at": state["at"]!, "text": "Good question. Honestly, it is usually the front desk that goes quiet first. Why do you ask?"]) }
                else if mood != "slow" { rows.append(["who": "claude", "q": q, "at": state["at"]!, "text": "Give one school as proof, then ask him: “Is that close to how it goes here?”"]) }
            }
            talks[k] = (talks[k] as? [Any] ?? []) + rows; state["talks"] = talks
        case "prepmine", "prepq": return mine(b)
        case "due":
            guard var l = state["due"] as? [[String: Any]], let i = l.firstIndex(where: { $0["id"] as? String == id }) else { return false }
            l.remove(at: i); state["due"] = l
        case "cover": guard let n, var c = needs[n]["cover"] as? [String: Any] else { return false }; c["ok"] = true; needs[n]["cover"] = c
        case "addiv": return b["co"] as? String != nil && b["at"] as? Int != nil
        case "learn":
            guard let i = notes.firstIndex(where: { $0["id"] as? String == id }) else { return false }
            if b["do"] as? String == "keep" { notes[i]["state"] = "kept"; notes[i]["text"] = "Fewer questions about the team, from now on." } else { notes.remove(at: i) }
        case "slot": guard let n, let t = b["text"] as? String else { return false }; needs[n]["draft"] = t; needs[n]["slot"] = b["at"]
        default: return false
        }
        return true
    }
    private func rounds(_ path: String, _ b: [String: Any], _ what: String) -> Bool {
        var p = state["pipeline"] as! [String: Any], stages = p["stages"] as! [String: Any], hit = false
        for (s, l) in stages {
            guard var rows = l as? [[String: Any]], let i = rows.firstIndex(where: { Company.key($0["company"] as? String ?? "") == b["co"] as? String && $0["rounds"] != nil }) else { continue }
            hit = true
            var r = rows[i]["rounds"] as! [[String: Any]]
            let cur = r.firstIndex { $0["went"] == nil } ?? r.count - 1
            if path == "note" { r[(b["n"] as! Int) - 1]["note"] = b["text"] } else if path == "time" { r[cur]["at"] = b["at"]; r[cur]["who"] = b["who"] }
            else if what == "off" { rows.remove(at: i); stages[s] = rows; continue } else { r[cur]["went"] = 1; if what == "next" { r.append(["at": 0, "note": "", "who": ""]) } }
            rows[i]["rounds"] = r; stages[s] = rows
        }
        p["stages"] = stages; state["pipeline"] = p
        return hit
    }
}
#endif
