import Foundation
import SygnalistCore

/// The Claude widget's rows and pages, ported as it had them.
func glimpseCheck() {
    for (a, b) in [("$79,000 to $93,000 CAD base", "$79-93K"), ("$75,000 - $90,500", "$75-91K"), ("$80,000", "$80K"), ("$1,500 \u{2013} $2,500", "$2-3K"),
                   ("No pay listed", ""), ("", ""), ("$30 an hour", "$30 an hour")] { same(Short.pay(a), b, "pay " + a) }
    same([Short.age("about 2d (from the board)"), Short.age("3 H"), Short.age("yesterday morning"), Short.age(nil)], ["2d", "3h", "yesterda", ""], "age")
    same([Short.place("Springfield hybrid, 2 days", home: "Springfield"), Short.place("Springfield on-site, 5 days", home: "Springfield"), Short.place("Remote Canada"),
          Short.place("Remote, Canada"), Short.place(" Anywhere ")], ["Hybrid 2 days", "On-site", "Remote", "Remote, Canada", "Anywhere"], "place")
    same([Short.place("Shelbyville hybrid, 2 days", home: "Springfield"), Short.place("Springfield hybrid, 2 days"), Short.place("Spring.field on-site", home: "Spring.field"),
          Short.place("Springxfield on-site", home: "Spring.field")], ["Shelbyville hybrid, 2 days", "Springfield hybrid, 2 days", "On-site", "Springxfield on-site"], "only his own city goes, and only when the Mac names it")
    same([Short.home(["Places": "Springfield (hybrid), remote"]), Short.home(["Places": "Springfield hybrid or remote"]), Short.home(["Places": "North Haverbrook / Remote"]),
          Short.home(["Places": ""]), Short.home([:]), Short.home(["Places": "Remote only"])], ["Springfield", "Springfield", "North Haverbrook", nil, nil, nil], "his home city, from Places")
    same([Short.name("Acme (Acme Pay / Acme Books)"), Short.name("Support  Lead (Remote Canada)  II")], ["Acme", "Support Lead II"], "plain names")
    same([Short.role("Senior Customer Success Manager, Mid-Market"), Short.role("Sr. Onboarding Specialist"), Short.role("Client Success Lead", 16), Short.role("Partner & Vendor Manager", 9)],
         ["Customer Success", "Onboarding Specialist", "Client Success", "Partner"], "roles in whole words")
    same([Short.part("hiring_manager"), Short.part("peer"), Short.part(nil)], ["hiring manager", "teammate", "contact"], "parts")
    same(Short.meta(pay: "$78-90K", place: "Remote", posted: "3h").rest, " · Remote · 3h", "all of it fits")
    same(Short.meta(pay: "$78-90K", place: "Hybrid 2 days", posted: "3h", room: 14).rest, " · Hybrid", "only the city's first word")
    let m = Short.meta(pay: "", place: "Remote", posted: "1d", room: 14); same([m.pay, m.rest], ["No pay", " · Remote"], "no pay, no age")

    let s = state(fixture("today"))!, now = s.at
    let g = Glimpse(state: s, taps: [], now: now)
    same(g.needs.first { $0.kind == .accepted }?.head, "Maya Lindqvist, Lanternfish Labs", "a person's title stays whole")
    let ids = g.medium(scanning: false).map(\.key)
    same(ids.first, "need d4b6799afa", "a real person first")
    check(ids.firstIndex(of: "work")! < ids.firstIndex(of: "need thanks0001")!, "the Mac's work comes after the people and before the rest")
    check(!ids.contains("need 9031c54150"), "an application the Mac is sending isn't his to do")
    check(ids.last!.hasPrefix("job "), "new jobs last")
    same(Glimpse(state: s, taps: [], now: now).medium(scanning: true).first, .trail, "the scan's trail on top while it runs")

    // Large: the sections in the app's order, and the pages.
    let blocks = g.large(scanning: false)
    let heads: [String] = blocks.compactMap { if case .section(let w, _, _) = $0.piece { return w }; return nil }
    same(heads, ["Needs you", "People", "Ready to apply", "Resumes to check", "Yours to send", "Working on it", "New jobs"], "the sections")
    let pages = Glimpse.pages(blocks, room: 302)
    check(pages.count > 1, "more than a page")
    for p in pages {
        check(!(p.last!.isHead), "a header never ends a page")
        check(p.first!.isSection, "every page starts with its section")
        check(p.reduce(0) { $0 + $1.h + Glimpse.gap } - Glimpse.gap <= 302 || p.count == 1, "it fits")
        check(p.reduce(0) { $0 + $1.lines } <= Glimpse.mostLines, "and not too many lines")
        for (i, b) in p.enumerated() where b.inGroup { check(p[..<i].contains { $0.isGroup }, "a person has her company over her") }
    }
    same(pages.flatMap { $0 }.filter { !$0.isHead }.count, blocks.filter { !$0.isHead }.count, "every row is on a page, once")
    let none = Glimpse(state: state(fixture("clear"))!, taps: []).large(scanning: false)
    same(none.map(\.piece), [.empty("All clear", icon: "check")], "nothing waits: all clear"); same(Glimpse.pages(none, room: 302).count, 1, "on one page")

    // A tap lights its row and the row stays until the Mac takes it away.
    let job = s.fresh[0], people = s.needs.first { $0.id == "people0001" }!
    let t = Glimpse(state: s, taps: [Tap.skip(job), Tap.person(people, 1, add: false)!], now: now)
    same(t.did(t.allFresh[0]), "skip", "skipped"); same(t.fresh.count, g.fresh.count - 1, "and out of the count")
    check(t.tapped("no", people.id, person: 1) && !t.tapped("no", people.id, person: 0) && !t.tapped("add", people.id, person: 1), "the one person he passed on")
    check(t.large(scanning: false).contains { if case .job(let j) = $0.piece { return j.id == job.id }; return false }, "still drawn, lit")
    check(t.sig == g.sig, "a tap is no new list")

    var pg = Pager()
    pg.settle("large", sig: "a"); pg.turn("large", of: 3); pg.turn("large", of: 3); same(pg.at("large", of: 3), 2, "turns")
    pg.turn("large", of: 3); same(pg.at("large", of: 3), 0, "and comes back round")
    pg.turn("large", of: 3); pg.settle("large", sig: "a"); same(pg.at("large", of: 3), 1, "the same list keeps its page")
    pg.settle("large", sig: "b"); same(pg.at("large", of: 3), 0, "a new list starts at the first")
    pg.turn("medium", of: 5); pg.turn("medium", of: 5); same(pg.at("medium", of: 1), 0, "never past the last")
    pg.turn("small", of: 4); pg.flip("small"); check(pg.new["small"] == true && pg.at("small", of: 4) == 0, "the flip key starts the other side at its first card")
    var stale = Pager(); stale.page["large"] = 7; stale.turn("large", of: 3); same(stale.at("large", of: 3), 0, "a page past the end turns from the last one")
    let timed = state(edited("today") { o in o["scan"] = ["status": "scanning"]; o["preparing"] = [["id": "m", "title": "Acme", "kind": "resume", "status": "preparing", "typical": 0]] })!
    check(!timed.scan.timed, "no time from the Mac is no time"); same(Glimpse(state: timed, taps: []).prep[0].typical, 180, "a 0 is missing: 3 minutes")
    check(state(edited("today") { o in o["scan"] = ["typical": 600000] })!.scan.timed, "a time from the Mac")
    same(Glimpse.few(["a", "b", "a", "c"], most: 2), ["a", "b"], "each picture once, and few")
    same(Glimpse.board("Job Bank"), "/jobs/logo/boardjobbank.png", "a board's logo"); check(Mac.picturePath(Glimpse.board("Remote.co")) != nil, "one the widget may fetch")
}
