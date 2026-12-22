import Foundation
@testable import SygnalistCore

/// The interview prep the Mac makes, his marks on it, talking to Claude about it, and picking a time.
func prep() async {
    let a = try! PrepAnswer.read(fixture("prep")), s = a.sheet!
    same(s.who, "Marcus", "who it is with")
    same(s.items(.ask).count, 12, "every question he asks, flattened")
    same(s.items(.say).count, 3, "every one he may be asked")
    same(s.items(.usual).count, 8, "the usual ones")
    same(s.items(.ask)[0].angle, "", "the best ones carry no angle")
    same(s.items(.ask)[3].angle, "Marcus and his team", "the rest say their angle")
    check(s.items(.ask)[0].then.hasPrefix("“Who"), "what to ask next")
    same(s.items(.say)[1].long.count, 3, "the long version, behind a tap")
    same(s.answer(.say, 0)?.story, "twice", "an answer names its story")
    same(s.answer(.usual, 2)?.story, nil, "an empty story is none")
    same(s.stories.map(\.id), ["twice", "calls", "keep", "tour", "look"], "the deck goes in the order the answers use them")
    same(s.story("keep")?.beats.count, 3, "three beats")
    same(s.story("keep")?.hue, 0x1E5E8A, "its colour")
    same(s.uses("keep").map { "\($0.part.rawValue):\($0.i)" }, ["say:2", "usual:0"], "what a story is for")
    same(s.intro?.first.count, 4, "four things for this one")
    same(a.mine.lit(.ask, 0), 3, "how ready he is comes from the Mac")
    same(a.mine.order(.ask, count: 12), Array(0..<12), "an empty order is the sheet's own")
    same(a.mine.shakyFirst(.ask, count: 12).prefix(3), [1, 2, 3], "shaky first: none lit first, his order among them")
    same(a.mine.shakyFirst(.ask, count: 12).suffix(2), [4, 0], "then the lit ones, fewest first")

    // Ribbons: the best ones start with one, his taps move them.
    check(a.mine.isLead(.ask, 0, in: s) && a.mine.isLead(.ask, 2, in: s) && !a.mine.isLead(.ask, 3, in: s), "the best three start ribboned")
    check(!a.mine.isLead(.say, 0, in: s), "nothing else does")
    let up = a.mine.ribbon(.ask, 7, on: true, in: s)
    same(up.lead, [0, 1, 2, 7], "a ribbon on joins the others")
    same(Array(up.order.prefix(5)), [0, 1, 2, 7, 3], "and moves up right after them")
    var m2 = a.applying([Tap.prepRibbon("tidewhistle", .ask, 7, on: true)], co: "tidewhistle").mine
    same(m2.order(.ask, count: 12).prefix(4), [0, 1, 2, 7], "it shows at once")
    same(Tap.prepRibbon("c", .ask, 7, on: true).body["lead"], .object(["i": .number(7), "on": .flag(true)]), "sent as the Mac reads it")
    let down = m2.ribbon(.ask, 1, on: false, in: s)
    same(down.lead, [0, 2, 7], "a ribbon off leaves the rest")
    same(Array(down.order.prefix(5)), [0, 2, 7, 1, 3], "and drops just below them")
    for i in [0, 1, 2, 7] { m2.apply(Tap.prepRibbon("tidewhistle", .ask, i, on: false), sheet: s) }
    check(!m2.isLead(.ask, 0, in: s), "all off is all off, not back to the best three")
    m2.apply(Tap.prepOrder("tidewhistle", .ask, [5, 0, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11]))
    check(!m2.isLead(.ask, 5, in: s), "a drag moves the question, the ribbon stays its own")
    let lb = try! JSONDecoder().decode(Tap.self, from: JSONEncoder().encode(Tap.prepRibbon("c", .ask, 3, on: true)))
    var m3 = PrepMine(); m3.apply(lb, sheet: s)
    check(m3.isLead(.ask, 3, in: s), "a ribbon survives the trip through the outbox file")
    same(try! PrepAnswer.read(Data(#"{"prep": {"ask": [["g", 0, [["Q?"]]]]}, "mine": {"ask": {"lead": {"0": 1}}}}"#.utf8)).mine.parts[.ask]?.lead, [0], "ribbons read as a set or a list")
    same(try! PrepAnswer.read(Data(#"{"prep": {"ask": [["g", 1, [["Q?"]]]]}, "mine": {"ask": {"lead": null}}}"#.utf8)).mine.parts[.ask]?.lead, nil, "null is never touched")
    same(try! PrepAnswer.read(Data(#"{"prep": {"ask": [["g", 1, [["Q?"]]]]}, "mine": {"ask": {"lead": []}}}"#.utf8)).mine.parts[.ask]?.lead, [], "an empty list is all off")

    // Edit, Pass, and what the Mac noticed.
    let qa = a.applying([Tap.prepQuestion("tidewhistle", .say, 0, " How do you start a school? ")], co: "tidewhistle").mine
    same(qa.question(.say, 0), "How do you start a school?", "his wording of their question")
    same(a.applying([Tap.prepWords("tidewhistle", .ask, 1, "Mine?")], co: "tidewhistle").mine.question(.ask, 1), "Mine?", "his wording of his own question")
    let pass = Tap.prepPass("tidewhistle", .ask, 3)
    same(pass.path, "prepq", "pass goes to its own door")
    same(pass.body, ["co": .text("tidewhistle"), "do": .text("pass"), "w": .text("ask"), "i": .number(3)], "with the question")
    check(pass.replaces == nil, "every pass is its own")
    let la = try! PrepAnswer.read(Data(#"{"prep": {"ask": [["g", 0, [["Q?"]]]]}, "learn": [{"id": "a1", "text": "Ask fewer about the job.", "state": "proposed"}, {"id": "a2", "text": "", "state": "proposed"}, {"id": "a3", "text": "Old", "state": "kept"}]}"#.utf8))
    same(la.learn.map(\.id), ["a1"], "only waiting ones with words ask him")
    same(la.applying([Tap.learn("a1", keep: true)], co: "x").learn.count, 0, "it goes away at once when he answers")
    same(Tap.learn("a1", keep: false).body, ["id": .text("a1"), "do": .text("forget")], "forget, as the Mac reads it")
    same(try! Learned.read(Data(#"{"ok": true, "items": [{"id": "k", "text": "Fewer like it.", "state": "kept"}, {"id": 5}]}"#.utf8)).map(\.isKept), [true], "the list of what it learned")

    // Broken and partial sheets.
    let thin = try! PrepAnswer.read(Data(#"{"prep": {"n": 1, "ask": [["x", 0, [["", "a", "b"], ["Q?"]]], "nope"], "story": {"a": "bad"}}, "mine": "?", "making": true}"#.utf8))
    same(thin.sheet?.items(.ask).map(\.q), ["Q?"], "a question with no words is dropped, a short one is kept")
    same(thin.sheet?.items(.ask).first?.tells, "", "missing parts are empty, never made up")
    same(thin.sheet?.stories.count, 0, "a broken story is left out")
    check(thin.making, "the Mac is making one")
    let none = try! PrepAnswer.read(Data(#"{"ok": true, "prep": null, "mine": {}, "making": false}"#.utf8))
    check(none.sheet == nil && !none.making, "no sheet yet")
    check((try! PrepAnswer.read(Data(#"{"prep": {"n": 1}}"#.utf8))).sheet == nil, "an empty sheet is no sheet")
    var m = PrepMine(); m.parts[.say] = .init(); m.parts[.say]!.order = [2, 0, 0]
    same(m.order(.say, count: 3), [0, 1, 2], "an order that lost a question falls back to the sheet's")
    m.parts[.say]!.order = [2, 0]
    same(m.order(.say, count: 3), [0, 1, 2], "and one that is short too")
    let old = try! PrepAnswer.read(Data(#"{"prep": {"n": 3, "say": [["g", 0, [["Q?", []]]]]}, "mine": {"n": 2, "say": {"lit": {"0": 2}}}}"#.utf8))
    same(old.mine.lit(.say, 0), 0, "a new interview starts fresh")
    let odd = try! PrepAnswer.read(Data(#"{"prep": {"say": [["g", 0, [["Q?", []]]]]}, "mine": {"say": {"lit": {"0": 9, "x": 1}, "txt": {"0": ""}}}}"#.utf8))
    check(odd.mine.lit(.say, 0) == 0 && odd.mine.own(.say, 0) == nil, "nonsense marks are no marks")

    // Taps on it show at once.
    let order = Tap.prepOrder("tidewhistle", .ask, [2, 1, 0]), lit = Tap.prepLit("tidewhistle", .say, 1, 3), own = Tap.prepWords("tidewhistle", .say, 0, " Mine. ")
    let shown = a.applying([order, lit, own, Tap.prepLit("other", .say, 2, 1)], co: "tidewhistle").mine
    same(shown.order(.ask, count: 3), [2, 1, 0], "the new order shows at once")
    same(shown.lit(.say, 1), 3, "the mark shows at once")
    same(shown.own(.say, 0), "Mine.", "his words show at once")
    same(shown.lit(.say, 2), 0, "another company's tap stays there")
    same(a.applying([Tap.prepLit("tidewhistle", .ask, 0, 0)], co: "tidewhistle").mine.lit(.ask, 0), 0, "0 puts it out")
    same(a.applying([Tap.prepWords("tidewhistle", .say, 0, "x"), Tap.prepWords("tidewhistle", .say, 0, "")], co: "tidewhistle").mine.own(.say, 0), nil, "empty words clear them")
    same(Tap.prepLit("c", .ask, 1, 9).body["lit"], .object(["i": .number(1), "n": .number(3)]), "never more than 3")
    check(Tap.prepLit("c", .ask, 1, 2).replaces == Tap.prepLit("c", .ask, 1, 3).replaces, "a second tap on the same mark replaces the first")
    check(Tap.prepLit("c", .ask, 1, 2).replaces != Tap.prepLit("c", .ask, 2, 2).replaces, "but not another question's")
    check(Tap.prepOrder("c", .ask, [1]).replaces != Tap.prepOrder("c", .say, [1]).replaces, "orders of two parts are kept apart")
    check(Tap.prepOrder("c", .ask, [1]).replaces != Tap.prepLit("c", .ask, 1, 1).replaces, "an order and a mark are kept apart")

    // Talk to Claude about one question.
    let ask = Tap.ask("Shorter", company: "Tidewhistle", prep: .say, 1)!
    same(ask.prepQ, "say:1", "the question it is about")
    same(Tap.ask("What am I missing?", company: "Tidewhistle", prep: .know, nil)?.prepQ, "know", "or the whole sheet")
    let body = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(ask.body)) as! [String: Any]
    same((body["prep"] as? [String: Any])?["i"] as? Int, 1, "sent as the Mac reads it")
    same(body["co"] as? String, "Tidewhistle", "with the company")
    let today = state(fixture("today"))!
    same(today.applying([ask]).talks["tidewhistle"]?.last?.q, "say:1", "his line shows at once, under that question")
    let rows = try! JSONDecoder().decode([TalkRow].self, from: Data(#"[{"who": "claude", "text": "So, why us?", "q": "say:1", "as": "Marcus"}, {"who": "claude", "text": "Short one.", "use": true}]"#.utf8))
    check(rows[0].as == "Marcus" && rows[1].use == true, "Claude playing him, and a line he can keep")

    // Picking a time.
    let t0 = Date(timeIntervalSince1970: 1_907_600_400), later = t0.addingTimeInterval(1800), next = t0.addingTimeInterval(86400)
    let ms = { (d: Date) in d.timeIntervalSince1970 * 1000 }
    let card = { (extra: [String: Any]) -> Card in
        var o: [String: Any] = ["id": "r1", "title": "Hana Lund · Fernhollow", "kind": "reply", "who": "Hana Lund", "wrote": "Any of these?", "draft": "Hi"]
        o.merge(extra) { $1 }
        return try! JSONDecoder().decode(Card.self, from: JSONSerialization.data(withJSONObject: o))
    }
    let c = card(["slots": [ms(next), ms(later), ms(t0), ms(t0), "x", -5]])
    same(c.slots, [t0, later, next], "times, soonest first, once each, nonsense dropped")
    check(c.isPicking, "a card with times waits for a pick")
    same(c.foldedLine, "Pick a time", "and says so when folded")
    same(c.days(now: t0.addingTimeInterval(60)).map(\.times.count), [1, 1], "a time gone by can't be picked, the rest go by day")
    same(c.yes(to: t0), "Hey Hana, " + Words.weekday(t0) + " at " + Words.clock(t0) + " works for me. Talk then!", "the yes he reads")
    let taps = Tap.slot(c, at: later, text: c.yes(to: later))
    same(taps.map(\.path), ["slot", "approve"], "the pick, then his yes")
    same(taps[1].saw, c.yes(to: later), "the yes holds the exact words")
    check(taps[0].due <= Date() && taps[1].due > Date(), "the pick goes now, the send waits for undo")
    same(Tap.slot(c, at: later.addingTimeInterval(60), text: "x").count, 0, "only a time they offered")
    same(Tap.slot(card(["slots": [ms(t0)], "book": "https://cal.example/hana"]), at: t0, text: "x").count, 0, "a booking page is picked there, not here")
    same(card(["slots": [ms(t0)], "slot": ms(next)]).slot, nil, "a pick that isn't one of the times is none")
    check(!card(["slots": [ms(t0)], "send": ["state": "sending"]]).isPicking, "not while it sends")
    check(!card([:]).isPicking, "no times, no picking")
    // The times must say what the message says, or none are offered.
    var ny = Calendar(identifier: .gregorian); ny.timeZone = TimeZone(identifier: "America/New_York")!
    let at = { (d: Int, h: Int, m: Int) -> Double in ny.date(from: DateComponents(year: 2030, month: 6, day: d, hour: h, minute: m))!.timeIntervalSince1970 * 1000 }
    let said = "I have Thursday morning or Friday after 2. What works for you?"
    let good = card(["wrote": said, "slots": [at(13, 9, 30), at(13, 10, 30), at(14, 14, 30)]])
    check(good.slotsFit(ny), "Thursday 9:30 and Friday 2:30 fit the words")
    check(!card(["wrote": said, "slots": [at(12, 13, 25), at(13, 10, 0)]]).slotsFit(ny), "a Wednesday they never named doesn't")
    check(!card(["wrote": said, "slots": [at(13, 13, 25)]]).slotsFit(ny), "Thursday afternoon isn't Thursday morning")
    check(!card(["wrote": said, "slots": [at(14, 13, 0)]]).slotsFit(ny), "Friday at 1 isn't after 2")
    same(card(["wrote": said, "slots": [at(12, 13, 25), at(13, 10, 0)]]).days(now: .distantPast, ny).count, 0, "one wrong time and none are offered")
    check(card(["wrote": "Grab any time on my calendar.", "slots": [at(14, 13, 25)]]).slotsFit(ny), "words that name nothing fit anything")
    check(card(["wrote": "Mon or Tues before 11am works", "slots": [at(10, 10, 0), at(11, 9, 0)]]).slotsFit(ny), "short day names, and before 11am")
    check(!card(["wrote": "Mon or Tues before 11am works", "slots": [at(11, 11, 30)]]).slotsFit(ny), "11:30 isn't before 11")
    check(Tap.slot(c, at: t0, text: "a")[0].replaces == Tap.slot(c, at: later, text: "b")[0].replaces, "a new pick replaces the last")

    do { // On the way: the pick lands, then the yes is checked against what the Mac now has.
        var o = try! JSONSerialization.jsonObject(with: fixture("messages")) as! [String: Any]
        var needs = o["needs"] as! [[String: Any]]
        let i = needs.firstIndex { $0["kind"] as? String == "reply" }!
        needs[i]["slots"] = [ms(t0), ms(later)]
        o["needs"] = needs
        let mac = PretendMac(try! JSONSerialization.data(withJSONObject: o)), box = Outbox(file: scratch())
        let pc = try! MacState.read(mac.data).needs.first { $0.id == needs[i]["id"] as? String }!, text = pc.yes(to: later)
        for t in Tap.slot(pc, at: later, text: text) { _ = try! await box.add(t) }
        _ = await box.flush(to: mac.mac)
        same(mac.got.map(\.path), ["slot"], "the pick goes at once, the yes waits ten seconds")
        same(mac.got.first?.body["at"] as? Int, Int(ms(later)), "with the time")
        needs[i]["draft"] = text; o["needs"] = needs; mac.data = try! JSONSerialization.data(withJSONObject: o)
        _ = await box.flush(to: mac.mac, now: { Date() + 11 })
        same(mac.got.map(\.path), ["slot", "approve"], "then the yes, once the Mac has the same words")
        let mac2 = PretendMac(fixture("messages")), box2 = Outbox(file: scratch())
        for t in Tap.slot(pc, at: later, text: text) { _ = try! await box2.add(t) }
        let got = await box2.flush(to: mac2.mac, now: { Date() + 11 })
        same(mac2.got.map(\.path), ["slot"], "if the Mac's draft isn't his words, nothing is sent")
        same(got.changed.map(\.path), ["approve"], "and he hears it changed")
    }

    // The Mac's address for it.
    let pm = PretendMac(fixture("prep"))
    same(try? await pm.mac.prep("tidewhistle").sheet?.who, "Marcus", "fetched from the Mac")
    let bad = try? await pm.mac.prep("../x")
    check(bad == nil, "only a plain company key")
}

/// Due soon, an interview added by hand, reposted jobs, and a cover letter only when the form asks.
func fourMore() {
    let base = try! JSONSerialization.jsonObject(with: fixture("today")) as! [String: Any], at = base["at"] as! Double
    let M = 60_000.0, H = 3_600_000.0, D = 86_400_000.0
    let s = state(edited("today") { o in
        o["due"] = [["id": "d3", "co": "emberlark", "name": "Emberlark", "kind": "test", "what": "Online test, 30 min", "at": at + 6 * D],
                    ["id": "d1", "co": "tidewhistle", "name": "Tidewhistle", "kind": "take", "what": "Take-home: 90-day plan", "at": at + 5 * H, "from": "Marcus", "said": "Tonight is fine."],
                    ["id": "d2", "co": "kitepaper", "name": "Kitepaper", "kind": "reply", "what": "Reply by Friday", "at": at + 2 * D],
                    ["id": "d4", "co": "x", "name": "X", "kind": "code", "what": "Sign-in code", "code": "482913", "at": at - M],
                    ["id": "", "at": at], ["id": "d5", "what": "no date"]]
        var f = o["fresh"] as! [[String: Any]]
        f[0]["repost"] = ["first": at - 63 * D, "n": 3]; f[0]["cover"] = 1
        f[1]["repost"] = ["n": 1]; f[1]["age"] = ["first": NSNull(), "from": "seen"]
        o["fresh"] = f
    })!
    let now = s.at
    same(s.due.map(\.id), ["d4", "d1", "d2", "d3"], "soonest first, broken ones dropped")
    same(s.due.map { $0.urgency(now) }, [.now, .today, .soon, .calm], "how close each one is")
    same(s.due.map { $0.left(now) }, ["1 min", "5 hours", "2 days", "6 days"], "in plain words")
    let t = s.today(now: now)
    same(t.due.map(\.id), ["d1", "d2", "d3"], "a code that stopped working isn't shown")
    let titles = t.sections(now: now).map(\.title)
    check(titles.contains("Due soon"), "its own section")
    check(titles.firstIndex(of: "Due soon")! < (titles.firstIndex(of: "New jobs") ?? 99), "above the work and what's ready")
    var soon = t; soon.due[0].at = now.addingTimeInterval(20 * 60)
    same(soon.sections(now: now).first?.title, "Due soon", "under an hour, on top of Today")
    same(s.applying([.due(t.due[0])]).today(now: now).due.map(\.id), ["d2", "d3"], "Done takes it away at once")
    var clear = Today(); clear.due = t.due
    check(!clear.isClear, "something due means not clear")

    let j0 = s.fresh[0], j1 = s.fresh[1]
    same(j0.repostLine(now: now), "Reposted, first posted 63 days ago", "a repost says how old it really is")
    same(j0.ageLine(now: now), "First posted 63 days ago. Posted again 3 times since.", "and how often it came back")
    check(j0.isOld(now: now), "over a month is old")
    same(j1.repostLine(now: now), "Reposted, first posted: unknown", "nobody shows the date: unknown, never a guess")
    same(j0.cover, true, "the form asks for a cover letter")
    check(s.fresh[2].repostLine(now: now) == nil && s.fresh[2].cover == nil, "most jobs say nothing")

    let card = { (cover: Any) -> Card in
        var o: [String: Any] = ["id": "r9", "title": "Northbeam", "kind": "resume", "pdf": "/jobs/file/r9.pdf", "ok": ["pdf": true]]
        o["cover"] = cover
        return try! JSONDecoder().decode(Card.self, from: JSONSerialization.data(withJSONObject: o))
    }
    let c = card(["ok": false, "text": "Hi team,\n\nThanks."])
    same(c.left, 1, "a cover letter waits for his yes like the resume")
    same(Tap.coverOK(c)?.saw, "Hi team,\n\nThanks.", "his yes holds the exact words")
    same(card(["ok": true, "text": "Hi"]).left, 0, "approved, nothing left")
    same(card(["ok": false, "text": ""]).cover, nil, "an empty letter is no letter")
    check(Tap.coverOK(card(["ok": true, "text": "Hi"])) == nil, "nothing to approve twice")

    let iv = Tap.addInterview(company: " Tidewhistle ", who: "Marcus Lee", at: now + 86400, how: .phone, link: "ignored", now: now)
    same(iv?.body["co"], .text("Tidewhistle"), "the company")
    same(iv?.body["link"], .text(""), "a phone call has no link")
    check(Tap.addInterview(company: "", who: "", at: now + 86400, how: .video, link: "", now: now) == nil, "a company is needed")
    check(Tap.addInterview(company: "A", who: "", at: now - 4 * 86400, how: .video, link: "", now: now) == nil, "not long ago")
    check(Tap.addInterview(company: "A", who: "", at: now + 181 * 86400, how: .video, link: "", now: now) == nil, "not too far ahead")
}

/// Today v3: one pressing line, Next up, and the lanes.
func inboxCheck() {
    let s = state(fixture("today"))!, t = s.today(now: s.at), b = t.inbox(now: s.at)
    check(b.next != nil, "the top Yapping row is laid out as Next up")
    same(b.next?.talkStep, .approve, "the one with a draft ready")
    check(!b.talk.contains { $0.id == b.next?.id }, "and isn't a row too")
    same(b.waiting, b.talk.count + 1, "people waiting counts Next up")
    same(b.stopped.map(\.title), ["Copperwren"], "what the Mac couldn't finish")
    check(b.top != nil, "something pressing")
    var calm = Today(); calm.interview = nil; same(calm.inbox(now: s.at).top, nil, "nothing pressing: no line at all")
    calm.ready = t.ready; check(calm.inbox(now: s.at).top?.hasSuffix("ready for your yes to apply") == true || t.ready.isEmpty, "ready ones last")
    var due = t; due.due = [try! JSONDecoder().decode(Due.self, from: JSONSerialization.data(withJSONObject: ["id": "d", "co": "hollowoak", "name": "Hollow Oak", "kind": "code", "what": "Sign-in code", "code": "1", "at": (s.at.timeIntervalSince1970 + 12 * 60) * 1000]))]
    same(due.inbox(now: s.at).top, "Hollow Oak sign-in code: 12 min", "due within the hour beats everything"); check(due.inbox(now: s.at).hot, "and is warm")
    let acc = t.people.first { $0.kind == .accepted }!
    same(Inbox.badge(acc), .accepted, "an accept wears a person with a check")
    same(Inbox.why(acc).text, "Accepted. Hello drafted", "and says its hello is drafted")
}

/// The Lock Screen box and the scan card.
func lockCheck() {
    var ny = Calendar(identifier: .gregorian); ny.timeZone = TimeZone(identifier: "America/New_York")!
    let s = state(fixture("today"))!, iv = s.interview(now: s.at)!, at = iv.at
    let far = LockLine.of(iv, now: at - 14 * 86400, ny)!
    same(far.head, "Interview", "far off it just says Interview")
    same(far.big, "14 days", "how many days")
    same(far.foot, iv.company + " · " + Words.when(at, now: at - 14 * 86400, ny), "the company, the weekday and the time")
    check(far.foot.contains(" · Thu "), "with the short weekday")
    same(LockLine.of(iv, now: ny.date(byAdding: .day, value: -1, to: at)!, ny)?.big, "1 day", "one day, not 1 days")
    let morning = ny.date(bySettingHour: 9, minute: 0, second: 0, of: at)!
    let day = LockLine.of(iv, now: morning, ny)!
    same(day.head, "Interview today", "on the day")
    same(day.big, LockLine.left(at, now: morning), "a countdown")
    same(day.foot, iv.company + " · " + Words.clock(at, ny), "no weekday on the day")
    same(LockLine.left(at, now: at - 102 * 60), "1 hr 42 min", "hours and minutes")
    same(LockLine.left(at, now: at - 120 * 60), "2 hr", "whole hours")
    same(LockLine.left(at, now: at - 30), "1 min", "never 0 before it starts")
    same(day.place, .company(Company.key(iv.company)), "a tap opens that company")
    same(LockLine.of(iv, now: at + 60, ny), nil, "once it starts, it goes")
    same(LockLine.of(nil, now: at, ny), nil, "no interview, no box")
    let ch = LockLine.changes(iv, from: at - 3 * 86400, ny)
    check(ch.contains(ny.startOfDay(for: at)), "it turns into the countdown at midnight by itself")
    check(ch.contains(at), "and goes at the start")
    check(ch.contains(ny.date(byAdding: .day, value: -1, to: ny.startOfDay(for: at))!), "and counts the days down by itself")
    let near = LockLine.changes(iv, from: at - 600, ny)
    same(near.count, 11, "every minute on the day")
    check(LockLine.changes(iv, from: at - 30 * 86400, limit: 50, ny).count <= 50, "never more than it's allowed")

    var sc = Scan(); same(sc.card, nil, "no scan, no card")
    sc.status = .scanning; sc.step = "Glassdoor"; sc.steps = ["LinkedIn inbox", "Indeed", "ZipRecruiter", "LinkedIn jobs", "Glassdoor", "Job Bank"]; sc.of = 9
    same(sc.card?.line, "Looking at Glassdoor", "the board the Mac is on")
    same(sc.card?.count, "6 of 9", "boards seen of all of them")
    sc.status = .done; sc.found = 4
    same(sc.card?.title, "Scan done", "done"); same(sc.card?.line, "New jobs are on Today", "and where to look")
    sc.found = 0; same(sc.card?.line, "No new jobs this time", "no new jobs says so")
    sc.status = .stopped; same(sc.card, nil, "a stopped scan ends the card")
}

/// The Chrome gate: one row at the top of The Mac stopped, while the Mac waits for Chrome.
func chromeCheck() {
    let s = state(fixture("chrome"))!, t = s.today(now: s.at)
    check(s.chrome.waiting, "the Mac says it is waiting for Chrome")
    same(s.chrome.line, "The Claude extension in Chrome isn't connected. Work goes on by itself once it's back", "why, then that nothing is lost")
    same(ChromeGate.title, "Waiting for Chrome", "the row's name")
    let b = t.inbox(now: s.at, chrome: s.chrome)
    same(b.chrome, s.chrome, "one Chrome row")
    same(b.stuck, b.stopped.count + 1, "counted with what the Mac stopped")
    var calm = Today(); calm.interview = nil
    same(calm.inbox(now: s.at, chrome: s.chrome).top, "The Mac is stuck on Chrome", "alone, the line names Chrome")
    calm.making = t.making.filter(\.hasFailed)
    same(calm.inbox(now: s.at, chrome: s.chrome).top, "The Mac is stuck on Chrome and Copperwren", "with a stuck job, both")
    same(calm.inbox(now: s.at).top, "The Mac is stuck on Copperwren", "no gate, the job alone")
    same(t.inbox(now: s.at, chrome: ChromeGate(waiting: false, why: "x")).chrome, nil, "not waiting: no row")
    same(state(fixture("today"))!.chrome, ChromeGate(), "an older Mac that doesn't say: no gate")
    same(ChromeGate(waiting: true, why: "").line, "Work goes on by itself once it's back", "no why, just the promise")
    same(Tap.openChrome().path, "chrome", "Open Chrome goes to the Mac's /chrome")
    check(Tap.openChrome().mark != Tap.openChrome().mark, "each tap is its own")
}
