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
    same(Set(t.people.map(\.word)), ["reply", "accepted", "invite"], "a real person first")
    same(t.after.map(\.name), ["Copperwren"], "how did it go")
    same(t.followUps.map(\.title), ["Tidewhistle"], "follow-ups")
    same(t.toAdd.map(\.title), ["Emberlark", "Pebblewick", "Marrowmint"], "people to add")
    same(t.jobs.map(\.company), ["Junipery", "Quillfox", "Beaconberry", "Rookstead"], "new jobs keep the Mac's order")
    // However the Mac mixes them, a company's page keeps the same order.
    let mixed = state(edited("today") { o in
        o["needs"] = (o["needs"] as! [[String: Any]]).reversed().map { var c = $0; c["home"] = "tidewhistle"; return c } + [["id": "p", "title": "x", "kind": "prep", "home": "tidewhistle"]]
    })!
    let kinds = mixed.company("tidewhistle", at: mixed.at)!.needs.map(\.word)
    same(Array(kinds.dropFirst()), ["invite", "accepted", "accepted", "reply", "prep", "followup", "people", "people", "people", "resume", "resume", "resume", "resume", "resume", "resume"], "person, prep, follow-up, people, resumes")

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

/// The one place Today's order is decided.
func groups() {
    let t = state(fixture("today"))!.today(now: state(fixture("today"))!.at)
    same(t.sections().map(\.title), ["Needs you", "People", "Working on it", "Ready to apply", "Resumes to check", "Yours to send", "New jobs"], "the groups, in order")
    var opened = Today.Opened(); opened.adders = true
    let all = t.sections(opened: opened).flatMap(\.items); same(Set(all.map(\.id)).count, all.count, "nothing is in two groups")
    same(all.count, t.waiting + t.reading.count + t.sending.count + t.making.count + 1 + t.jobs.count, "and nothing is left out: the line is one card")
    same(Today().sections().count, 0, "an empty day has none")
    let landed = Today().sections(landed: state(fixture("today"))!.needs.filter(\.isSending)); same([landed.count, landed[0].count, landed[0].items.count], [1, 0, 1], "one that just went shows, and isn't counted as work")
}

/// Every answer on one sheet.
func questions() {
    let s = state(fixture("today"))!, card = s.needs.first { $0.title == "Maplewhim" }!
    var q = Questions(card)
    same(card.questionsWord, "5 questions to check", "the button"); same(card.rowLine.text, "5 questions to check", "and the row")
    same(s.needs.first { $0.title == "Cinderbell" }!.questionsWord, "Your 2 answers", "after his yes")
    same(q.order, [2, 3, 4, 5, 6, 0, 1], "the ones it isn't sure of first")
    same(q.order.map(q.way), [.line, .keys, .menu, .keys, .write, .line, .line], "each in its own way")
    same(q.now(2), "The first good week, when a new client stops asking how and starts asking what else.", "a guess is shown"); same(q.hint(2), "Best guess. From your notes on the help pages", "as a guess")
    same(q.hint(6), "They asked for no AI, so this one is yours to write", "or why there is none"); same(q.hint(0), nil, "a sure one needs none"); same(q.now(6), "", "and nothing is made up")
    check(!q.isFull && Tap.okAnswers(q) == nil, "no yes while one is empty")
    q.pick(5, "Jira"); same(q.now(5), "Zendesk; Notion; Jira", "picks several"); q.pick(5, "Zendesk"); same(q.now(5), "Notion; Jira", "and takes one back, in the form's order")
    check(q.isPicked(5, "Jira") && !q.isPicked(5, "Zendesk"), "and shows it")
    q.pick(3, "Yes"); check(q.isPicked(3, "Yes") && !q.isPicked(3, "No"), "yes or no")
    q.write(3); same(q.way(3), .write, "the pencil opens his own words"); q.type(3, "Only for the US office"); same(q.way(3), .write, "he keeps typing")
    q.pick(4, "Our newsletter"); check(!q.isFull, "still one left"); q.type(6, "  You kept the swim school.  ")
    check(q.isFull, "all there"); let tap = Tap.okAnswers(q)!
    same(tap.body["texts"], .list(["4 years", "$80,000 to $90,000", q.now(2), "Only for the US office", "Our newsletter", "Notion; Jira", "You kept the swim school."]), "every answer in the Mac's order")
    same(tap.body["seen"], .text(card.sha!.answers!), "for the list he saw"); same(tap.path, "okanswers", "one tap")
    q.type(4, "A pigeon"); check(!q.isFull, "only the form's own choices can go"); q.type(6, "  "); check(q.texts[6].isEmpty, "blank is empty")
    q.type(0, String(repeating: "x", count: 900)); same(q.texts[0].count, 600, "as long as the Mac takes")
    let done = Questions(s.needs.first { $0.title == "Cinderbell" }!); check(done.isDone, "nothing to say yes to again")
    var changed = done; changed.type(0, "5 years"); check(!changed.isDone && Tap.okAnswers(changed) != nil, "unless he changes one")
    let odd = state(edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { var c = $0; if c["title"] as? String == "Maplewhim" { c["answers"] = [["q": "A?", "a": 4, "pick": "x", "many": "?"], ["q": "B?", "pick": ["1", 2, "3"], "guess": ["no"]]] }; return c } })!.needs.first { $0.title == "Maplewhim" }!
    same(odd.answers?.count, 2, "a broken choice doesn't lose the question"); same(Questions(odd).texts, ["", ""], "or make an answer up")
}

/// Someone who finds him jobs.
func agencies() {
    let s = state(fixture("today"))!, t = Trail(s.companies(at: s.at), now: s.at)
    same(t.legs.map(\.title), ["Interview", "Getting ready", "Applied"], "agencies are not on the trail")
    same(s.agencies.count, 2, "two"); let a = s.agencies[0], b = s.agencies[1]
    same([a.line, b.line], ["Philippa Sorrel", "Not signed up yet"], "who he knows there"); same([a.stands(s.at), b.stands(s.at)], ["You signed up 12 days ago", "Not signed up yet"], "how it stands")
    same(a.jobs.map(\.name), ["Copperwren", "Onboarding Manager"], "the jobs that came through"); same(b.at, nil, "no day is never today")
    same(a.story.map(\.text), ["Email from Philippa", "You signed up"], "what happened"); same(a.story[0].kind, .big, "their words are big")
    same(s.agency(for: "copperwren")?.name, "Nettlebank Talent", "and the company says who"); same(s.agency(for: "nettlebanktalent"), nil, "an agency isn't through itself"); same(s.agency(for: "mosswick"), nil, "nor is anyone else")
    let ember = s.company("emberlark", at: s.at)!
    check(ember.story(s.at).contains { $0.text == "They opened your application" && $0.kind == .person }, "they opened it: in the story")
    var bare = ember; bare.needs = []; same(bare.line(s.at), CompanyLine(text: "Opened your application yesterday", tone: .person), "and on its row")
    bare.number = 1; same(bare.line(s.at), nil, "but not once there is an interview")
    let none = state(edited("today") { o in o["agencies"] = [["name": "No key"], 4, ["k": "agx", "name": "Bare"]] })!; same(none.agencies.map(\.name), ["Bare"], "a broken one doesn't lose the rest")
}

/// The widget's list is Today's list.
func feed() {
    let s = state(fixture("today"))!, now = s.at, lines = s.today(now: now).feed(now: now)
    same(lines.map(\.title), ["Tidewhistle", "Priya Ramanand", "Maya Lindqvist", "Lottie Fernsby", "Desmond Pikeley", "Owen Castlebury", "Copperwren"] + lines.dropFirst(7).map(\.title), "the interview, then people")
    same(lines[0].line, "Interview " + Words.when(s.next!.at, now: now), "says when"); same(lines[5].line, "New message, 4 min ago", "a message says so")
    same(lines.count, 1 + s.today(now: now).sections().flatMap(\.items).count, "nothing is dropped"); check(lines.allSatisfy { !$0.title.isEmpty && !$0.line.isEmpty }, "and no line is blank")
    for name in ["day", "messages"] { let x = state(fixture(name))!; check(x.today(now: x.at).feed(now: x.at).allSatisfy { !$0.title.isEmpty && !$0.line.isEmpty }, "nor on " + name) }
    let clear = state(fixture("clear"))!; same(clear.today(now: clear.at).feed(now: clear.at), [], "nothing waiting, nothing listed")
}

/// The large widget: the same list, with keys.
func actingFeed() {
    let s = state(fixture("today"))!, now = s.at, look = s.today(now: now).feed(now: now), act = s.today(now: now).feed(now: now, acting: true)
    check(look.allSatisfy(\.acts.isEmpty), "medium is only for looking")
    same(act.map(\.title).filter { t in look.contains { $0.title == t } }, look.map(\.title).filter { $0 != "People to add" }.filter { t in act.contains { $0.title == t } }, "the same order")
    func keys(_ title: String) -> [String] { act.first { $0.title == title }?.acts.map(\.word) ?? ["missing"] }
    same(keys("Owen Castlebury"), ["Open"], "a new message"); same(keys("Priya Ramanand"), ["Approve"], "a short answer"); same(act.first { $0.title == "Priya Ramanand" }!.line, "You: Hey Priya, video is great. Thanks!", "shown whole")
    same(keys("Desmond Pikeley"), ["Accept", "Pass"], "an invite"); same(keys("Silas Merrowby"), ["Add", "Pass"], "someone to add, by name"); same(keys("Cinderbell"), ["Apply"], "a finished resume"); same(keys("Maplewhim"), [], "one with questions has no key")
    same(act.first { $0.title == "Maplewhim" }!.place, .questions(s.needs.first { $0.title == "Maplewhim" }!.id), "it opens the sheet"); same(keys("Customer Onboarding Specialist"), ["Resume", "Skip"], "a job")
    let long = state(edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { var c = $0; if c["who"] as? String == "Priya Ramanand" { c["draft"] = String(repeating: "word ", count: 40) }; return c } })!
    same(long.today(now: now).feed(now: now, acting: true).first { $0.title == "Priya Ramanand" }!.acts, [], "never a yes to a message he can't read to the end")
    for l in act { same(Place(l.place.url), l.place, "the link finds its way back") }
    check(Place(URL(string: "https://card/x")!) == nil && Place(URL(string: "sygnalist://nope/x")!) == nil && Place(URL(string: "sygnalist://card")!) == nil, "nothing else opens anything")
    let tap = act.first { $0.title == "Priya Ramanand" }!.acts[0].tap; same(try? JSONDecoder().decode(Tap.self, from: JSONEncoder().encode(tap)), tap, "a key carries its whole tap")
}

/// The alerts the phone sets ahead for itself.
func reminders() {
    let s = state(fixture("today"))!, at = s.next!.at
    let l = s.reminders(now: s.at)
    same(l.map(\.title), ["Tidewhistle tomorrow", "Tidewhistle in 1 hour"], "the day before and the hour before"); same(l.map(\.at), [at - 86400, at - 3600], "on time")
    check(l[0].text.hasSuffix(", with Marcus"), "with whom"); same(s.reminders(now: at - 7200).map(\.title), ["Tidewhistle in 1 hour"], "a missed one never rings late")
    same(s.reminders(now: at - 60), [], "none once it is about to start"); same(Set(l.map(\.id)).count, 2, "each has its own name")
    var ny = Calendar(identifier: .gregorian); ny.timeZone = TimeZone(identifier: "America/New_York")!
    let moved = state(edited("today") { o in let ms = 1_919_955_600_000.0
        var p = o["pipeline"] as! [String: Any]; p["stages"] = (p["stages"] as! [String: Any]).mapValues { v in (v as? [[String: Any]])?.map { r in var r = r; r["rounds"] = (r["rounds"] as? [[String: Any]])?.map { x in var x = x; if x["went"] as? Bool != true, x["at"] != nil { x["at"] = ms }; return x }; return r } ?? v }; o["pipeline"] = p })!
    let night = moved.reminders(now: moved.at, ny).filter { $0.id.hasSuffix("-day") }
    check(!night.isEmpty && night.allSatisfy { $0.at.timeIntervalSince1970 == 1_919_955_600 - 90_000 && ny.component(.hour, from: $0.at) == ny.component(.hour, from: Date(timeIntervalSince1970: 1_919_955_600)) }, "the same clock time the day before, whatever the clocks do")
}

/// Connections: people, not companies.
func connections() {
    let s = state(fixture("today"))!, l = s.connections
    same(l.first?.name, "Priya Ramanand", "who wrote last comes first"); same(l.map(\.isHisMove), l.map(\.isHisMove).sorted { $0 && !$1 }, "and so does everyone who did")
    check(l.allSatisfy { $0.state != .asked } && l.count == s.folk.filter { $0.state != .asked }.count, "everyone past asked, once")
    let rest = l.filter { !$0.isHisMove }.compactMap(\.last); same(rest, rest.sorted(by: >), "then the latest")
    same(l[0].place, "Recruiter at Tidewhistle", "what they do and where"); same(l.first { $0.state == .yes }!.stands(s.at).prefix(9), "Connected", "the word is Connected")
    var p = l[0]; p.title = "Recruiter at Tidewhistle Group"; same(p.place, "Recruiter at Tidewhistle", "never twice"); p.title = nil; same(p.place, "Tidewhistle", "or just where")
}

/// A job that rules him out, and one that is gone.
func ruledOut() {
    let s = state(fixture("today"))!, t = s.today(now: s.at)
    let failed = t.making.first { $0.company == "Copperwren" }!
    same(failed.problem, "The page didn't load", "why it stopped, without telling him to tap"); check(failed.canRetry, "the Mac said another go can work"); same(Tap.retry(failed).path, "retry", "then Try again is a tap")
    var dead = failed; dead.error = "LinkedIn says this thread is gone"
    check(!dead.canRetry, "no Try again unless the Mac says it can work")
    let out = Tap.takeOut(failed); same(out.path, "act", "Take out is a put-away"); same(out.body["what"], .text("drop"), "for good")
    check(!s.applying([out], now: .distantFuture).preparing.contains { $0.id == failed.id }, "and it goes once its ten seconds are up")
    let gone = s.needs.first { $0.title == "Dapplegate" }!
    same(gone.block, .closed, "the job is gone"); same(gone.block?.move, .wait, "with nothing to try again"); same(gone.tag.word, "Closed", "its word"); same(gone.rowLine.text, "The job is gone", "its line")
    let order = state(edited("today") { o in o["fresh"] = Array((o["fresh"] as! [Any]).reversed()) })!
    same(order.today(now: order.at).jobs.map(\.company), t.jobs.map(\.company).reversed(), "whatever order the Mac sends is the order shown")
}

/// The line: one card for all the Mac is doing.
func workLine() {
    let s = state(fixture("today"))!, l = s.line!, t = s.today(now: s.at)
    same(l.head(wait: nil, linkedin: nil).title, "Finding people at Galepost", "what it is on"); same(l.head(wait: nil, linkedin: nil).line, "3 waiting", "and how many wait")
    same(l.waiting.map(\.words), ["Apply to Otterby", "Add Ottoline Graves", "Make a resume for Kitepaper"], "the rest, in the Mac's order")
    same(l.line(l.waiting[1], linkedin: "Next one at 3 PM"), "Next one at 3 PM", "LinkedIn says when"); same(l.line(l.waiting[0], linkedin: "Next one at 3 PM"), "Client Success Lead", "only on its own rows")
    let part = l.running!.part(now: s.at); check(part > 0.3 && part < 0.4, "the bar"); same(l.running!.part(now: s.at + 9999), 0.96, "which never says done")
    let titles = t.sections().map(\.title); same(titles.firstIndex(of: "Working on it").map { titles[$0 + 1] }, "Ready to apply", "right above Ready to apply")
    let work = t.sections().first { $0.title == "Working on it" }!; same(work.items.map(\.id), ["line", "making prep000001"], "one card, and what stopped"); same(work.count, 5, "all counted")
    func after(_ taps: Tap...) -> WorkLine? { s.applying(taps, now: s.at).line }
    same(after(.line(.pause))!.head(wait: nil, linkedin: nil).line, "Pausing after this one", "pause"); same(after(.line(.pause), .line(.start))!.paused, false, "and start")
    same(after(.line(.next, l.rows[3]))!.waiting.map(\.title), ["Kitepaper", "Otterby", "Ottoline Graves"], "do next goes behind the one running")
    same(after(.line(.out, l.rows[1]))!.waiting.count, 2, "take out"); same(after(.line(.out, l.rows[0]))!.rows.count, 4, "never the one running")
    same(after(.line(.stop, l.rows[0]))!.head(wait: nil, linkedin: nil).line, "Stopping", "stop"); same(after(.line(.stop, l.rows[1]))!.stopping, false, "only the one running")
    same(after(.apply(s.fresh[0]))!.rows.last?.words, "Make a resume for " + s.fresh[0].company, "a new tap joins the end at once")
    let idle = state(edited("today") { o in var x = o["line"] as! [String: Any]; x["rows"] = (x["rows"] as! [[String: Any]]).dropFirst().map { $0 }; x["paused"] = true; o["line"] = x })!
    same(idle.line!.head(wait: "Paused", linkedin: nil).title, "Paused", "nothing running"); same(idle.line!.head(wait: "Paused", linkedin: nil).line, "3 waiting", "and paused")
    var waits = idle.line!; waits.paused = false
    same(waits.head(wait: nil, linkedin: nil).title, "3 in line", "nothing running: the top counts, it doesn't repeat the first row")
    check(!waits.waiting.isEmpty && waits.head(wait: nil, linkedin: nil).title != waits.waiting[0].words, "so the first one shows once")
    let old = state(edited("today") { o in o["line"] = nil })!, ot = old.today(now: old.at)
    check(old.line == nil && ot.making.count == 3 && ot.sending.count == 1, "a Mac that has no line shows its rows as before"); same(ot.sections().map(\.title).last { $0 != "New jobs" }, "Working on it", "at the end")
    check(!state(edited("clear") { o in o["line"] = ["rows": [["id": "ask-1", "k": "zzz", "t": "X"], ["k": "no id"]]] })!.today().isClear, "work in line is not clear")
    var two = Twice(); let at = Date(timeIntervalSince1970: 1000)
    check(!two.tap("a", at: at) && two.isArmed("a", at: at), "the first tap arms"); check(!two.tap("a", at: at + 0.3), "a double tap is one tap"); check(two.tap("a", at: at + 0.6), "the second runs it"); check(!two.isArmed("a", at: at + 0.7), "once")
    check(!two.tap("a", at: at + 10) && !two.tap("a", at: at + 15.1), "after five seconds it starts over"); check(!two.tap("b", at: at + 16) && !two.isArmed("a", at: at + 16), "another key lets go of the first")
}

/// One card of a kind is laid out, the rest are one line each.
func calm() {
    let s = state(fixture("today"))!, t = s.today(now: s.at)
    func ids(_ t: Today, _ title: String, _ o: Today.Opened = .init(), pending: Set<String> = []) -> (laid: [String], folded: [String]) {
        var laid: [String] = [], folded: [String] = []
        for i in t.sections(opened: o, pending: pending).first(where: { $0.title == title })?.items ?? [] {
            switch i {
            case .card(let c): laid.append(c.companyKey)
            case .folded(let c): folded.append(c.companyKey)
            case .job(let j): laid.append(Company.key(j.company))
            case .foldedJob(let j): folded.append(Company.key(j.company))
            default: break
            }
        }
        return (laid, folded)
    }
    func id(_ home: String) -> String { t.people.first { $0.companyKey == home }!.id }
    same(ids(t, "Needs you").laid, ["tidewhistle", "kitepaper"], "the top talk is laid out, and an unread row is its own thing")
    same(ids(t, "Needs you").folded, ["lanternfishlabs", "sagelantern", "brambleby"], "the others are one line")
    var o = Today.Opened(); o.person = id("sagelantern")
    same(ids(t, "Needs you", o).laid, ["sagelantern", "kitepaper"], "a tap lays that one out and folds the other")
    let after = s.applying([Tap.putAway(s.needs.first { $0.id == o.person }!, .done, at: s.at - 60)], now: s.at).today(now: s.at)
    same(ids(after, "Needs you", o).laid, ["tidewhistle", "kitepaper"], "when it is gone the next takes its place")
    same(ids(t, "Needs you", pending: [id("tidewhistle")]).laid, ["tidewhistle", "lanternfishlabs", "kitepaper"], "one counting down stays laid out, and the next opens")
    let sending = s.applying([Tap.approve(s.needs.first { $0.id == id("tidewhistle") }!, at: s.at - 60)!], now: s.at).today(now: s.at)
    same(ids(sending, "Needs you").laid, ["tidewhistle", "lanternfishlabs", "kitepaper"], "and so does one that is sending")
    same(t.people.filter { $0.talkStep != .unread(why: nil) }.map(\.foldedLine), ["Hi! Yes it is. You are meeting Marcus next. Is video okay?", "Accepted your invite", "Accepted, not messaged yet", "Client Success Lead at Brambleby"], "the one line, an accept in the Mac's words")

    let people = t.sections().first { $0.title == "People" }!
    same(people.count, 4, "every one is counted"); same(people.items.count, 2, "but companies to add from are one row of logos")
    if case .adders(let l)? = people.items.last { same(l.count, 3, "all three in it") } else { check(false, "the logos come last") }
    o.adders = true
    same(ids(t, "People", o).laid, ["tidewhistle", "emberlark"], "opened: the first is laid out"); same(ids(t, "People", o).folded, ["pebblewick", "marrowmint"], "the rest are rows")
    o.adder = "people0004"; same(ids(t, "People", o).laid, ["tidewhistle", "marrowmint"], "and a tap moves it")
    var one = t; one.toAdd = [t.toAdd[0]]; same(ids(one, "People").laid, ["tidewhistle", "emberlark"], "one company needs no logos")
    same(t.toAdd[0].foldedLine, "Silas Merrowby, Junie Parkhurst", "who is there")

    same(ids(t, "New jobs").laid, ["junipery"], "the first job is laid out"); same(ids(t, "New jobs").folded.count, 3, "the rest are rows")
    o.job = t.jobs[2].id; same(ids(t, "New jobs", o).laid, ["beaconberry"], "a tap opens that one"); same(ids(t, "New jobs", o).folded, ["junipery", "quillfox", "rookstead"], "in the same order")
    same([Today.laidOut([], opened: "x"), Today.laidOut(["a", "b"], opened: nil), Today.laidOut(["a", "b"], opened: "b"), Today.laidOut(["a", "b"], opened: "gone")], [nil, "a", "b", "a"], "the rule by itself")
}

/// People who talk to him where he never applied.
func talking() {
    let s = state(fixture("today"))!, all = s.companies(at: s.at), t = Trail(all, now: s.at)
    check(!t.legs.contains { $0.companies.contains { $0.key == "sagelantern" || $0.key == "velvetpine" } }, "talking to someone isn't a stage on the trail")
    same(Trail.find("Velvet", in: all).map(\.key), ["velvetpine"], "but they can still be found")
    check(t.quiet.contains { $0.key == "thimblewood" }, "two weeks of nothing is quiet")
    let velvet = s.company("velvetpine", at: s.at)!
    check(velvet.isTalk && velvet.stage.isEmpty && !velvet.isHisMove, "no application, nothing on him"); same(velvet.role, "No application yet", "and it says so")
    check(!velvet.story(s.at).contains { $0.text == "You applied" }, "it never says he applied")
    check(!all.contains { c in c.isTalk && c.folk.allSatisfy { $0.state == .asked } && c.needs.isEmpty }, "asking someone isn't a talk")
    check(all.filter(\.isTalk).allSatisfy { $0.number == 0 }, "no interviews there")
    same(all.first { $0.key == "lanternfishlabs" }?.stage, "confirmed", "one he applied to stays where it was")
    func only(_ kind: String, at: Double? = nil) -> MacState {
        state(edited("messages") { o in
            var c = (o["needs"] as! [[String: Any]])[0]; c["kind"] = kind; c["home"] = "newplace"; c["coName"] = "New Place"; c["at"] = at
            o["needs"] = [c]; o["folk"] = [Any](); o["preparing"] = [Any](); o["pipeline"] = ["stages": [String: Any](), "counts": [String: Any]()] })!
    }
    for k in ["reply", "accepted", "invite"] { let s = only(k); same(s.companies(at: s.at).map(\.key), ["newplace"], "\(k) makes a company"); same(Trail(s.companies(at: s.at), now: s.at).legs.count, 0, "with no stage on the trail") }
    for k in ["people", "resume", "followup"] { let s = only(k); same(s.companies(at: s.at).count, 0, "\(k) doesn't") }
    let o = only("reply"), reading = o.applying([Tap.open(o.needs[0])!])
    same(reading.companies(at: o.at).count, 1, "it stays while the Mac reads"); check(!reading.companies(at: o.at)[0].isQuiet(o.at), "and isn't quiet")
    let job = state(edited("today") { o in var f = o["fresh"] as! [[String: Any]]; f[0]["company"] = "Velvetpine"; o["fresh"] = f })!
    same(job.past(job.fresh[0], now: job.at), nil, "a job there doesn't say he applied")
}

/// Someone messaged him: unread, being read, ready with an answer, or not readable with the reason.
func messages() {
    let s = state(fixture("messages"))!, t = s.today(now: s.at)
    func who(_ name: String, in s: MacState = s) -> Card? { s.needs.first { $0.who == name } }
    let unread = who("Owen Castlebury")!, failed = who("Coral Jimsonweed")!, ready = who("Rafe Quistmoor")!
    same(unread.talkStep, .unread(why: nil), "unread: a tap reads it"); same(failed.talkStep, .unread(why: "Chrome was off"), "it couldn't be read: the reason, and a tap tries again")
    same(ready.talkStep, .approve, "read: their words, an answer and Approve"); check(ready.wrote != nil && ready.draft != nil, "both are there")
    let reading = t.reading.first!; same([t.reading.count, t.making.count], [1, 0], "where he tapped it, not in what the Mac works on"); same([reading.person, reading.company], ["Nadia Fennimore", "Inkwillow"], "who and where")
    check(reading.isMaking && reading.startedAt != nil && who("Nadia Fennimore") == nil, "while it is read it is the Mac's, not his")
    check(reading.part(now: s.at) > 0 && reading.part(now: s.at + 9999) < 1, "with a bar that never says done")
    same(s.company("inkwillow", at: s.at)?.making?.id, reading.id, "its company's page shows it too")
    check(t.people.contains(unread) && t.people.contains(failed), "both wait at the top"); same(unread.verb, "Answer Owen", "and on the pipeline")
    func with(_ change: (inout [String: Any]) -> Void) -> Card {
        state(edited("messages") { o in var l = (o["needs"] as! [[String: Any]]).filter { $0["who"] as? String == "Owen Castlebury" }; change(&l[0]); o["needs"] = l })!.needs[0]
    }
    same(unread.newMessage(s.at), "New message, 4 min ago", "how long ago"); same(with { $0["at"] = nil }.newMessage(s.at), "New message", "or not, when the Mac doesn't say")
    same([30.0, 3540, 10800, 432000, -99].map { (t: Double) in Words.minutes(s.at.addingTimeInterval(-t), now: s.at) }, ["just now", "59 min ago", "3 h ago", "5 days ago", "just now"], "any age")
    let first = t.sections()[0]
    same(first.title, "Needs you", "the first group"); same(first.count, 4, "all four states are in it"); same(first.items[0], .reading(reading), "the one being read keeps its place at the top")
    for c in [unread, failed] {
        check(Tap.approve(c) == nil, "never Approve without an answer"); same(Tap.open(c)?.path, "retry", "Open goes to the Mac")
        let after = s.applying([Tap.open(c)!])
        check(!after.needs.contains { $0.id == c.id } && after.today(now: s.at).reading.contains { $0.id == c.id && !$0.isMaking }, "and the card moves at once")
        check(after.company(c.companyKey, at: s.at)?.making?.id == c.id, "its page follows it")
    }
    check(Tap.open(ready) == nil, "nothing to open once it is read")
    same(with { $0["unread"] = nil }.talkStep, .write, "no answer and nothing to read: he writes")
    for blank in ["", "  \n"] { same(with { $0["draft"] = blank }.talkStep, .unread(why: nil), "a blank answer is no answer") }
    for bad in ["http://www.linkedin.com/messaging/thread/x/", "javascript:alert(1)", "linkedin://messaging", "https://", "//linkedin.com/x", "", "file:///etc/hosts"] { same(with { $0["url"] = bad }.page, nil, "never opened by hand: \(bad)") }
    same(unread.page?.host, "www.linkedin.com", "https is")
    // He writes his own: it is the answer, and Approve is there for those words.
    let his = s.applying([Tap.change(unread, to: "Hey Owen, happy to talk.")!]).needs.first { $0.id == unread.id }!
    same(Tap.approve(his)?.saw, "Hey Owen, happy to talk.", "Approve comes with his own words"); check(Tap.open(his) == nil, "and Open is gone")
    let yes = state(fixture("today"))!.needs.first { $0.kind == .accepted }!
    check(yes.wrote == nil && Tap.approve(yes) != nil, "someone who said yes and wrote nothing still has an answer to approve")
}

func resumes() {
    let s = state(fixture("today"))!, t = s.today(now: s.at)
    same(t.ready.map(\.title), ["Cinderbell"], "ready"); same(t.check.map(\.title), ["Maplewhim", "Dapplegate"], "to check")
    same(Set(t.own.map(\.title)), ["Plumtrail", "Harborlight Desk"], "his to send"); check(t.sending.isEmpty && t.line!.waiting.contains { $0.title == "Otterby" }, "the Mac has it, so it is in the line")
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
    check(card { $0["apply"] = ["state": "stopped", "why": "Slow page", "block": "account"] }.applyStep == .stopped("Slow page", more: [], canRetry: true, left: 0), "a stop with no name still says why")
    for b in Block.allCases {
        let c = card { $0["apply"] = ["state": "stopped", "block": b.rawValue] }
        check(c.block == b && c.group == (b.move == .mine ? .own : .check) && !c.isReady, "stopped by \(b)")
        check(!c.rowLine.text.isEmpty && c.rowLine.bad, "and says so")
    }
    check(Tap.okResume(card { $0["sha"] = ["answers": "b"] }) == nil && Tap.okAnswers(Questions(card { $0["answers"] = [["q": "Why?"]] })) == nil, "no yes to what isn't there")
    // An unfolded row stays where he opened it while he approves it.
    let maple = t.check[0]
    let after = state(edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { c in
        guard c["title"] as? String == "Maplewhim" else { return c }
        var c = c; c["ok"] = ["pdf": true, "answers": true]; c["answers"] = [["q": "Why?", "a": "Because"]]; return c } })!
    same(after.today(now: after.at, open: (maple.id, .check)).check.first?.id, maple.id, "open: it stays")
    check(after.today(now: after.at).ready.contains { $0.id == maple.id }, "closed: it moves")
}

func trail() {
    let s = state(fixture("today"))!, now = s.at, all = s.companies(at: now), t = Trail(all, now: now)
    same(t.legs.map(\.title), ["Interview", "Getting ready", "Applied"], "closest to a job first, empty legs left out, no Talking leg")
    same(t.legs.map(\.lit), [true, true, false], "lit when it is moving")
    check(!t.quiet.isEmpty && t.quiet.allSatisfy { Words.days(from: $0.at!, to: now) >= 14 }, "two weeks of nothing is quiet")
    let talkOnly = all.filter { $0.isTalk && !$0.isQuiet(now) }
    same(t.legs.flatMap(\.companies).count + t.quiet.count + talkOnly.count, all.count, "every company is in one place, talk-only ones off the trail")
    same(Set(all.map(\.key)).count, all.count, "once")
    let otter = all.first { $0.key == "otterby" }!
    same(otter.role, "Client Success Lead, Account Coordinator", "two jobs, one company, the furthest leads")
    same(Trail.find("gus", in: all).map(\.name), ["Fernhollow"], "found by a person"); same(Trail.find("  ", in: all).count, all.count, "a blank search is no search")
    same(all.first { $0.key == "fernhollow" }!.line(now, find: "gus"), CompanyLine(text: "Gus Whitlow. Asked 4 days ago", tone: .person), "and says who")
    same(all.first { $0.key == "tidewhistle" }!.line(now), CompanyLine(text: "Answer Priya, 1 more to do", tone: .his), "what is on him")
    same(all.first { $0.key == "copperwren" }!.interviewLine(now)?.text, "How did it go?", "interview line")
    same(Set(all.filter(Trail.Pick.people.takes).map(\.key)), ["tidewhistle", "lanternfishlabs", "mosswick", "velvetpine", "thimblewood", "sagelantern"], "someone said yes")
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
