import Foundation
import SygnalistCore

func decoding() {
    for name in ["today", "day", "clear"] { check(state(fixture(name)) != nil, "\(name).json reads") }
    let s = state(fixture("today"))!, now = s.at
    // Nothing the Mac sent is lost on the way in.
    let raw = try! JSONSerialization.jsonObject(with: fixture("today")) as! [String: Any]
    same(s.needs.count, (raw["needs"] as! [Any]).count, "every card")
    same(s.fresh.count, (raw["fresh"] as! [Any]).count, "every new job")
    same(s.folk.count, (raw["folk"] as! [Any]).count, "every person")
    same(s.letters.count, (raw["mail"] as! [Any]).count, "every email")
    same(s.preparing.count, (raw["preparing"] as! [Any]).count, "everything being made")
    let stages = (raw["pipeline"] as! [String: Any])["stages"] as! [String: [Any]]
    for (k, l) in stages where k != "toApply" && k != "closed" { same(s.pipeline.stages[k]?.count, l.count, "every row in \(k)") }

    let reply = s.needs.first { $0.kind == .reply }!
    same([reply.who, reply.coName, reply.home], ["Priya Ramanand", "Tidewhistle", "tidewhistle"], "who a card is with")
    same(s.needs.first { $0.title == "Cinderbell" }?.role, "Customer Success Manager", "a resume gets its role from the pipeline")
    let tide = s.company("tidewhistle", at: now)!
    same([tide.number, tide.rounds.count], [2, 2], "the second interview counts")
    same(tide.now, .soon, "it is ahead")
    check(tide.rounds[0].went && !tide.rounds[1].went, "went: 1 is yes")
    same(tide.row?.prep?.stories.count, 3, "prep sheet")
    check(tide.row?.cv != nil && tide.row?.sent != nil, "which resume went, and when")
    same(s.company("copperwren", at: now)?.now, .how, "just over")
    same(s.interview(now: now)?.join?.scheme, "https", "join link")
    check(!s.knowsMarks, "the Mac doesn't know marks until it says so")
    same(s.timeOfDay, .night, "time of day")
}

func broken() {
    for (what, text) in [("empty", ""), ("a web page", "<html>Sign in</html>"), ("null", "null"), ("a list", "[]"), ("an empty answer", "{}"),
                         ("cut off", String(decoding: fixture("today").prefix(4000), as: UTF8.self)), ("no cards", #"{"at":1,"fresh":[],"pipeline":{}}"#),
                         ("cards that aren't a list", #"{"at":1,"needs":{},"fresh":[],"pipeline":{}}"#), ("no time", #"{"needs":[],"fresh":[],"pipeline":{}}"#)] {
        check(state(Data(text.utf8)) == nil, "\(what) is not an answer")
    }
    let least = state(Data(#"{"at":1900000000000,"needs":[],"fresh":[],"pipeline":{}}"#.utf8))
    check(least != nil && least!.today(now: least!.at).isClear, "the least it can say is a clear day")

    // One broken row never hides the others.
    let holes = state(edited("today") { o in
        o["needs"] = [["id": 7], NSNull(), "x", ["id": "a", "title": "Odd", "kind": "surprise", "line": "Something new"]] + (o["needs"] as! [Any])
        o["fresh"] = (o["fresh"] as! [Any]) + [["role": "no company"], 5]
        o["folk"] = [["name": 3]] + (o["folk"] as! [Any])
        o["mail"] = [["text": "no company"], ["co": "x", "text": "no day"]] + (o["mail"] as! [Any])
        var p = o["pipeline"] as! [String: Any], st = p["stages"] as! [String: Any]
        st["offer"] = "nothing"; st["applied"] = [["role": "nameless"], 3] + (st["applied"] as! [Any]); p["stages"] = st; p["counts"] = ["applied": "x", "confirmed": 2]
        o["pipeline"] = p
        o["scan"] = "?"; o["next"] = ["company": "No time"]; o["weather"] = 4; o["tod"] = "noon"; o["settings"] = ["Pay floor": 5, "Places": "here"]
        o["talks"] = ["a": 1, "b": [["who": "you", "text": "hi"], 4]]
    })!
    let good = state(fixture("today"))!
    same(holes.needs.count, good.needs.count + 1, "only the unreadable cards drop out")
    same(holes.today(now: holes.at).other.map(\.title), ["Odd"], "a kind nobody knows is a plain row")
    same([holes.fresh.count, holes.folk.count, holes.letters.count], [good.fresh.count, good.folk.count, good.letters.count], "same for the other lists")
    same(holes.pipeline.stages["applied"]?.count, good.pipeline.stages["applied"]?.count, "same for the pipeline")
    check(holes.pipeline.stages["offer"]?.isEmpty != false && holes.next == nil && !holes.scan.isRunning, "a broken part is an empty part")
    same([holes.settings["Places"], holes.settings["Pay floor"]], ["here", nil], "one bad setting doesn't lose the rest")
    same(holes.talks["b"]?.count, 1, "nor one bad line of a talk")

    // Every field of every card, taken out or swapped for nonsense, one at a time.
    let cards = (try! JSONSerialization.jsonObject(with: fixture("today")) as! [String: Any])["needs"] as! [[String: Any]]
    for (n, card) in cards.enumerated() {
        for k in card.keys {
            for junk in [nil, NSNull(), 5, "x", [1], ["a": 1]] as [Any?] {
                let s = state(edited("today") { o in var l = cards; l[n][k] = junk; o["needs"] = l })
                check(s != nil && s!.needs.count >= cards.count - 1, "card \(n) with a broken \(k)")
                if let s { _ = s.today(now: s.at); _ = s.companies(at: s.at).map { $0.story(s.at) }; _ = s.needs.map { ($0.applyStep, $0.tag, $0.rowLine.bad, $0.verb) } }
            }
        }
    }
    // A person or an answer is named by its place, so those lists are read whole or not at all.
    let gap = state(edited("today") { o in
        var l = cards; let i = l.firstIndex { $0["kind"] as? String == "people" }!
        l[i]["people"] = [["title": "no name"]] + (l[i]["people"] as! [Any]); o["needs"] = l
    })!
    check(gap.needs.first { $0.kind == .people }?.people == nil, "a list with a hole in it is not tapped on")

    let start = Date(), huge = state(edited("today") { o in
        o["fresh"] = (0..<20000).map { ["id": "j\($0)", "company": "Company \($0)", "role": String(repeating: "long ", count: 40)] }
    })!
    same(huge.today(now: huge.at).jobs.count, 20000, "a huge answer still reads")
    check(Date().timeIntervalSince(start) < 20, "and in reasonable time")
}

func order() {
    let s = state(fixture("today"))!, t = s.today(now: s.at)
    same(t.interview?.company, "Tidewhistle", "the next interview is pinned")
    check(!t.isInterviewDay, "two days off")
    same(t.people.map(\.kind), [.reply, .accepted, .invite], "a real person first")
    same(t.after.map(\.name), ["Copperwren"], "how did it go")
    same(t.followUps.map(\.title), ["Tidewhistle"], "follow-ups")
    same(t.toAdd.map(\.title), ["Emberlark"], "people to add")
    same(t.jobs.map(\.company), ["Junipery", "Quillfox", "Beaconberry", "Rookstead"], "new jobs stay newest first")
    // However the Mac mixes them, a company's page keeps the same order.
    let mixed = state(edited("today") { o in
        o["needs"] = (o["needs"] as! [[String: Any]]).reversed().map { var c = $0; c["home"] = "tidewhistle"; return c } + [["id": "p", "title": "x", "kind": "prep", "home": "tidewhistle"]]
    })!
    let kinds = mixed.company("tidewhistle", at: mixed.at)!.needs.map(\.word)
    same(kinds, ["invite", "accepted", "reply", "prep", "followup", "people", "resume", "resume", "resume", "resume", "resume"], "person, prep, follow-up, people, resumes")

    // A no is never shown. Not as a company, a search hit, a count, a card's page or a line in a story.
    let no = state(edited("today") { o in
        var p = o["pipeline"] as! [String: Any], st = p["stages"] as! [String: Any], n = p["counts"] as! [String: Any]
        st["closed"] = [["company": "Wickerby", "role": "Onboarding", "status": "closed", "at": 1890000000000]]; n["closed"] = 1
        p["stages"] = st; p["counts"] = n; o["pipeline"] = p
        o["mail"] = [["co": "wickerby", "at": 1890000000000, "from": "Wickerby", "text": "We went with someone else."]] + (o["mail"] as! [Any])
        o["folk"] = [["name": "Wren Hollow", "co": "Wickerby", "home": "wickerby", "state": "asked"]] + (o["folk"] as! [Any])
    })!
    let all = no.companies(at: no.at)
    check(!all.contains { $0.key == "wickerby" } && no.company("wickerby", at: no.at) == nil, "no page")
    check(Trail.find("wickerby", in: all).isEmpty && Trail.find("Wren Hollow", in: all).isEmpty, "no search hit")
    check(no.pipeline.counts["closed"] == nil && no.pipeline.stages["closed"] == nil, "no count")
    check(!all.flatMap { $0.story(no.at) }.contains { $0.them?.contains("someone else") == true }, "no line")

    let day = state(fixture("day"))!, d = day.today(now: day.at)
    check(d.isInterviewDay && d.after.isEmpty, "interview day")
    same(Words.countdown(to: d.interview!.at, now: day.at), "1H 35M", "the board")
    check(day.interview(now: d.interview!.at + 3599) != nil && day.interview(now: d.interview!.at + 3601) == nil, "it leaves an hour after it starts")
    same(day.company("tidewhistle", at: d.interview!.at + 3601)?.now, .how, "and then asks how it went")
    let clear = state(fixture("clear"))!
    check(clear.today(now: clear.at).isClear, "a clear day")
    same([clear.today(now: clear.at).applied, clear.today(now: clear.at).confirmed], [2, 1], "what is out there")
}

func resumes() {
    let s = state(fixture("today"))!, t = s.today(now: s.at)
    same(t.ready.map(\.title), ["Cinderbell"], "ready"); same(t.check.map(\.title), ["Maplewhim"], "to check")
    same(Set(t.own.map(\.title)), ["Plumtrail", "Harborlight Desk"], "his to send"); same(t.sending.map(\.title), ["Otterby"], "the Mac has it")
    func card(_ change: (inout [String: Any]) -> Void) -> Card {
        state(edited("today") { o in
            var c = (o["needs"] as! [[String: Any]]).first { $0["title"] as? String == "Cinderbell" }!; change(&c); o["needs"] = [c]
        })!.needs[0]
    }
    let ok = card { _ in }
    check(ok.isReady && ok.tag == .ready && Tap.applyForMe(ok) != nil, "everything approved: it can go")
    for (what, c) in [("no yes to the resume", card { $0["ok"] = ["answers": true] }), ("no yes to the answers", card { $0["ok"] = ["pdf": true] }), ("no yes at all", card { $0["ok"] = nil }),
                      ("no resume", card { $0["pdf"] = nil }), ("a blank answer", card { $0["answers"] = [["q": "Why?", "a": ""]] }), ("an account site", card { $0["account"] = true }),
                      ("no job page", card { $0["noLink"] = true }), ("already going", card { $0["apply"] = ["state": "queued"] }), ("going", card { $0["apply"] = ["state": "applying"] }),
                      ("maybe gone", card { $0["apply"] = ["state": "applying", "sure": true] }), ("a stop for good", card { $0["apply"] = ["state": "stopped", "final": true] }),
                      ("a paused site", card { $0["apply"] = ["state": "stopped", "block": "paused"] }), ("applied before", card { $0["apply"] = ["state": "stopped", "block": "before"] })] {
        check(Tap.applyForMe(c) == nil, "\(what): it can't go")
    }
    same(card { $0["apply"] = ["state": "applying", "sure": true] }.applyStep, .applying(makingSure: true), "making sure it went")
    same(card { $0["account"] = true }.tag, .pc, "computer"); same(card { $0["noLink"] = true }.group, .own, "their site")
    check(Tap.atComputer(card { $0["account"] = true }) != nil && Tap.atComputer(card { $0["account"] = true; $0["ok"] = nil }) == nil, "the email needs both yeses")
    check(card { $0["apply"] = ["state": "stopped", "why": "Slow page", "block": "closed"] }.applyStep == .stopped("Slow page", more: [], canRetry: true, left: 0), "a stop with no name still says why")
    for b in Block.allCases {
        let c = card { $0["apply"] = ["state": "stopped", "block": b.rawValue] }
        check(c.block == b && c.group == (b.move == .mine ? .own : .check) && !c.isReady, "stopped by \(b)")
        check(!c.rowLine.text.isEmpty && c.rowLine.bad, "and says so")
    }
    check(Tap.okResume(card { $0["sha"] = ["answers": "b"] }) == nil && Tap.okAnswers(card { $0["answers"] = [["q": "Why?"]] }) == nil, "no yes to what isn't there")
    // An unfolded row stays where he opened it while he approves it.
    let maple = t.check[0]
    let after = state(edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { c in
        guard c["title"] as? String == "Maplewhim" else { return c }
        var c = c; c["ok"] = ["pdf": true, "answers": true]; c["answers"] = [["q": "Why?", "a": "Because"]]; return c } })!
    same(after.today(now: after.at, open: (maple.id, .check)).check.map(\.id), [maple.id], "open: it stays")
    check(after.today(now: after.at).ready.contains { $0.id == maple.id }, "closed: it moves")
}

func trail() {
    let s = state(fixture("today"))!, now = s.at, all = s.companies(at: now), t = Trail(all, now: now)
    same(t.legs.map(\.title), ["Interview", "Getting ready", "Applied"], "closest to a job first, empty legs left out")
    same(t.legs.map(\.lit), [true, true, false], "lit when it is moving")
    check(!t.quiet.isEmpty && t.quiet.allSatisfy { Words.days(from: $0.at!, to: now) >= 14 }, "two weeks of nothing is quiet")
    same(t.legs.flatMap(\.companies).count + t.quiet.count, all.count, "every company is in one place")
    same(Set(all.map(\.key)).count, all.count, "once")
    let otter = all.first { $0.key == "otterby" }!
    same(otter.role, "Client Success Lead, Account Coordinator", "two jobs, one company, the furthest leads")
    same(Trail.find("gus", in: all).map(\.name), ["Fernhollow"], "found by a person"); same(Trail.find("  ", in: all).count, all.count, "a blank search is no search")
    same(all.first { $0.key == "fernhollow" }!.line(now, find: "gus"), CompanyLine(text: "Gus Whitlow. Asked 4 days ago", tone: .person), "and says who")
    same(all.first { $0.key == "tidewhistle" }!.line(now), CompanyLine(text: "Answer Priya, 1 more to do", tone: .his), "what is on him")
    same(all.first { $0.key == "copperwren" }!.interviewLine(now)?.text, "How did it go?", "interview line")
    same(Set(all.filter(Trail.Pick.inside.takes).map(\.key)), ["tidewhistle", "lanternfishlabs", "mosswick"], "someone said yes")
    let story = all.first { $0.key == "tidewhistle" }!.story(now)
    same(story.map(\.at), story.map(\.at).sorted(by: >), "newest first")
    check(!story.contains { $0.text == "Priya wrote back" }, "her message is on the card, not twice")
    check(story.contains { $0.cv != nil } && story.contains { $0.text == "Interview 1 with Priya" }, "the resume and the first interview are in it")
    same(s.past(s.fresh[2], now: now), "You applied here 7 days ago", "a new job where he already applied"); same(s.past(s.fresh[0], now: now), nil, "and one where he didn't")
}

func words() {
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
    func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date { cal.date(from: DateComponents(year: 2030, month: 6, day: d, hour: h, minute: m))! }
    let now = at(11, 14)
    for (a, b) in [("$75,000 to $90,000", "$75-90K"), ("$75,000 - $90,500", "$75-91K"), ("$80,000", "$80K"), ("", "No pay posted"), ("No pay listed", "No pay posted"), ("$30 an hour", "$30 an hour")] { same(Words.pay(a), b, a) }
    same(Words.pay(nil), "No pay posted", "no pay")
    same([Words.place("Remote, Canada"), Words.place("Springfield (hybrid, 2 days)"), Words.place(""), Words.place(nil)], ["Remote", "Springfield", nil, nil], "places")
    same([Words.way("Easy Apply"), Words.way("Workday"), Words.way("Greenhouse"), Words.way("none"), Words.way(nil)], [.easy, .slow, .site, nil, nil], "ways in")
    same([Words.posted("3h"), Words.posted("today"), Words.posted("")], ["3h ago", "today", nil], "posted")
    same([at(13, 9), at(12, 1), at(11, 15, 42), at(11, 14, 12), at(11, 13)].map { Words.countdown(to: $0, now: now, cal) }, ["2 DAYS", "1 DAY", "1H 42M", "12 MIN", "NOW"], "countdown")
    same(Words.spoken("1H 42M"), "1 hours 42 minutes", "spoken")
    same([at(11, 1), at(10, 23), at(6, 9), at(1, 9)].map { Words.since($0, now: now, cal) }, ["today", "yesterday", "5 days ago", "10 days ago"], "since")
    same([Words.when(at(11, 15), now: now, cal), Words.when(at(13, 10, 30), now: now, cal), Words.day(at(4, 1), cal)], ["Today 3 PM", "Thu 10:30 AM", "Jun 4"], "when")
    same(Words.timer(now, now: now + 125), "2:05", "timer")
    same([Company.key("Harborlight Desk"), Company.key("Café & Co. 24")], ["harborlightdesk", "cafco24"], "keys as the Mac makes them")
}
