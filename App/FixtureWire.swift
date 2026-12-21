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
        case "act": guard let n else { return false }; needs.remove(at: n)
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
        case "ask":
            var talks = state["talks"] as? [String: Any] ?? [:]; let k = Company.key(b["co"] as? String ?? "")
            talks[k] = (talks[k] as? [Any] ?? []) + [["who": "you", "text": b["text"] ?? "", "at": state["at"]!]]; state["talks"] = talks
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
