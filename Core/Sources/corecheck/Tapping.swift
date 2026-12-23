import Foundation
import SygnalistCore

/// A pretend Mac that keeps count. It can lose the question, lose the answer, or say no.
final class PretendMac: Wire, @unchecked Sendable {
    enum Mood { case fine, offline, losesAnswer, down, says(Int) }
    private let lock = NSLock()
    private var _mood = Mood.fine, _got: [(path: String, body: [String: Any], mark: String)] = [], _data: Data
    var during: (@Sendable () async -> Void)?
    init(_ data: Data) { _data = data }
    var mood: Mood { get { lock.withLock { _mood } } set { lock.withLock { _mood = newValue } } }
    var data: Data { get { lock.withLock { _data } } set { lock.withLock { _data = newValue } } }
    /// Every tap that reached it.
    var got: [(path: String, body: [String: Any], mark: String)] { lock.withLock { _got } }
    var mac: Mac { Mac(address: "https://mac.example/jobs", wire: self)! }

    func send(_ r: URLRequest) async throws -> (Data, Int) {
        let mood = mood
        if case .offline = mood { throw URLError(.notConnectedToInternet) }
        guard r.httpMethod == "POST" else {
            if case .down = mood { throw URLError(.timedOut) }
            return (data, 200)
        }
        if case .down = mood { throw URLError(.timedOut) }
        await during?()
        let body = (try? JSONSerialization.jsonObject(with: r.httpBody ?? Data())) as? [String: Any] ?? [:]
        lock.withLock { _got.append((r.url!.lastPathComponent, body, r.value(forHTTPHeaderField: "X-Tap") ?? "")) }
        if case .losesAnswer = mood { throw URLError(.networkConnectionLost) }
        if case .says(let code) = mood { return (Data(), code) }
        return (Data(), 200)
    }
}

func scratch() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("corecheck-" + UUID().uuidString).appendingPathComponent("taps.json") }
func after(_ s: TimeInterval) -> @Sendable () -> Date { let d = Date() + s; return { d } }

func showsAtOnce() {
    let s = state(fixture("today"))!, now = Date()
    let reply = s.needs.first { $0.kind == .reply }!, invite = s.needs.first { $0.kind == .invite }!, people = s.needs.first { $0.kind == .people }!, maple = s.needs.first { $0.title == "Maplewhim" }!
    let held = Tap.approve(reply, at: now)!
    same(s.applying([held], now: now), s, "one he can still take back changes nothing yet")
    same(s.applying([held], now: now + 11).needs.first { $0.id == reply.id }?.send?.state, "queued", "then it shows as sending")
    let job = s.fresh[0], a = s.applying([.apply(job)], now: now)
    check(!a.fresh.contains(job) && a.preparing.contains { $0.id == job.id && $0.status == "queued" }, "a job he picked is in line")
    same(s.applying([.skip(job)], now: now).fresh.count, s.fresh.count - 1, "a skipped one is gone")
    let one = s.applying([Tap.person(people, 0, add: true)!], now: now)
    same(one.needs.first { $0.id == people.id }?.people?.map { $0.state! }, ["queued", "ready"], "one person asked, the other still there")
    check(!s.applying([Tap.person(people, 0, add: false)!, Tap.person(people, 1, add: false)!], now: now).needs.contains { $0.id == people.id }, "nobody left: the card goes")
    check(!s.applying([Tap.invite(invite, accept: false)!], now: now).needs.contains { $0.id == invite.id }, "passed on")
    var sheet = Questions(maple); sheet.pick(4, "A friend"); sheet.type(6, "You kept the swim school")
    let ans = s.applying([Tap.okAnswers(sheet)!], now: now).needs.first { $0.id == maple.id }!
    check(ans.blankAnswers == 0 && ans.ok?.answers == true && ans.answers![3].a == "No" && ans.answers![3].guess == nil, "one yes takes every answer on the sheet, guesses too")
    var again = Questions(ans); again.type(0, "5 years"); check(Tap.okAnswers(again) == nil, "the next yes waits until the Mac has these")
    let copper = s.company("copperwren", at: s.at)!
    let next = s.applying([.round(copper, .next)], now: now).company("copperwren", at: s.at)!
    same([next.number, next.rounds.count], [2, 2], "the number ticks up"); same(next.now, .open, "with no time yet")
    same(s.applying([.round(copper, .next), .round(copper, .next)], now: now).company("copperwren", at: s.at)!.rounds.count, 2, "a double tap adds one")
    same(s.applying([.round(copper, .wait)], now: now).company("copperwren", at: s.at)!.now, .wait, "their move")
    same(s.applying([.note(copper, 1, "Went fine")], now: now).company("copperwren", at: s.at)!.rounds[0].note, "Went fine", "notes")
    same(s.applying([.time(next, at: s.at + 86400, who: "Dana")], now: now).company("copperwren", at: s.at)!.rounds[0].who, "Dana", "a time")
    let off = s.applying([Tap.moveOff(s.company("tidewhistle", at: s.at)!, at: now - 11)], now: now)
    check(off.company("tidewhistle", at: s.at) == nil && off.today(now: s.at).interview == nil && !off.needs.contains { $0.home == "tidewhistle" }, "not moving on: all of it leaves")
    var was = s; was.needs = s.needs.filter { $0.title == "Otterby" }
    var is_ = s; is_.needs = []
    same(is_.landed(since: was).map(\.title), ["Otterby"], "an application that went out")
}

func outbox() async {
    let s = state(fixture("today"))!, job = s.fresh[0], job2 = s.fresh[1]
    let reply = s.needs.first { $0.kind == .reply }!, people = s.needs.first { $0.kind == .people }!, ready = s.needs.first { $0.title == "Cinderbell" }!

    do { // A double tap is one tap.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch())
        let first = try! await box.add(.skip(job)), second = try! await box.add(.skip(job))
        check(first && !second, "the second is not taken")
        async let a = box.flush(to: mac.mac); async let b = box.flush(to: mac.mac)
        let news = await [a, b]
        same(news.flatMap(\.done).count, 1, "one done"); same(mac.got.count, 1, "one sent, even with two flushes at once")
    }
    do { // The connection is dead: it waits, in order, through the app being killed, and goes once.
        let mac = PretendMac(fixture("today")), file = scratch(), box = Outbox(file: file)
        _ = try! await box.add(.skip(job)); _ = try! await box.add(.apply(job2))
        mac.mood = .offline
        same(await box.flush(to: mac.mac), Outbox.News(), "nothing to tell"); same(await box.waiting.count, 2, "both still here")
        let reborn = Outbox(file: file)
        same(await reborn.waiting.map(\.path), ["skip", "apply"], "and after a restart")
        mac.mood = .fine
        same(await reborn.flush(to: mac.mac).done.map(\.path), ["skip", "apply"], "then they go, in order")
        same(await Outbox(file: file).waiting.count, 0, "and are gone from the phone"); same(mac.got.count, 2, "once each")
    }
    do { // It ran, but the answer got lost.
        let mac = PretendMac(fixture("today")), file = scratch(), box = Outbox(file: file)
        _ = try! await box.add(.apply(job))
        mac.mood = .losesAnswer
        same(await box.flush(to: mac.mac).done.count, 0, "not sure yet")
        mac.mood = .says(404)                                   // the Mac's own check: that job is already taken
        let news = await Outbox(file: file).flush(to: mac.mac)
        same([news.done.count, news.refused.count], [1, 0], "a no to the second try means the first one landed")
        same(mac.got.map(\.mark).count, 2, "same tap"); same(Set(mac.got.map(\.mark)).count, 1, "same mark")
    }
    do { // The yes is for the words he read.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch())
        _ = try! await box.add(Tap.approve(reply)!)
        same(await box.flush(to: mac.mac).done.count, 0, "ten seconds to take it back"); same(mac.got.count, 0, "nothing sent")
        mac.data = edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { var c = $0; if c["wrote"] != nil { c["draft"] = "Something else" }; return c } }
        let news = await box.flush(to: mac.mac, now: after(11))
        same(news.changed.map(\.path), ["approve"], "the message changed: he is told"); same(mac.got.count, 0, "and it was not sent")
        _ = try! await box.add(Tap.approve(reply)!)
        mac.data = fixture("today")
        same(await box.flush(to: mac.mac, now: after(11)).done.count, 1, "the same words: sent"); same(mac.got.map(\.path), ["approve"], "once")
    }
    do { // A sent message whose answer got lost is never sent again.
        let mac = PretendMac(fixture("today")), file = scratch(), box = Outbox(file: file)
        _ = try! await box.add(Tap.approve(reply)!)
        mac.mood = .losesAnswer
        _ = await box.flush(to: mac.mac, now: after(11))
        mac.mood = .fine
        mac.data = edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).filter { $0["kind"] as? String != "reply" } }
        same(await Outbox(file: file).flush(to: mac.mac, now: after(12)).done.count, 1, "its card is gone, so it went"); same(mac.got.count, 1, "sent once")
    }
    do { // Undo.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch()), tap = Tap.applyForMe(ready)!
        _ = try! await box.add(tap)
        same(try? await box.takeBack(tap.mark), true, "taken back")
        _ = await box.flush(to: mac.mac, now: after(11)); same(mac.got.count, 0, "nothing sent")
        _ = try! await box.add(tap); _ = await box.flush(to: mac.mac, now: after(11))
        same(try? await box.takeBack(tap.mark), false, "too late once it left")
        // Undo in the moment the Mac is being asked.
        let late = Tap.approve(reply)!; _ = try! await box.add(late)
        mac.mood = .down; _ = await box.flush(to: mac.mac, now: after(11))
        same(try? await box.takeBack(late.mark), true, "still his while the Mac can't be reached")
    }
    do { // One he can still take back holds up its own card and nothing else.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch())
        _ = try! await box.add(Tap.approve(reply)!); _ = try! await box.add(Tap.change(reply, to: "New words")!); _ = try! await box.add(.skip(job))
        _ = await box.flush(to: mac.mac)
        same(mac.got.map(\.path), ["skip"], "the skip goes, the change waits its turn")
    }
    do { // The wrong person is never asked.
        let mac = PretendMac(edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { c in var c = c; if let p = c["people"] as? [Any] { c["people"] = Array(p.reversed()) }; return c } })
        let box = Outbox(file: scratch())
        _ = try! await box.add(Tap.person(people, 0, add: true)!)
        same(await box.flush(to: mac.mac).changed.count, 1, "the list moved: he is told"); same(mac.got.count, 0, "nobody asked")
    }
    do { // The line: a lost answer never takes out or stops the wrong thing.
        let l = state(fixture("today"))!.line!, mac = PretendMac(fixture("today")), box = Outbox(file: scratch())
        _ = try! await box.add(.line(.stop, l.rows[0])); mac.mood = .losesAnswer; _ = await box.flush(to: mac.mac); same(mac.got.count, 1, "it went once"); mac.mood = .fine
        mac.data = edited("today") { o in var x = o["line"] as! [String: Any]; var r = Array((x["rows"] as! [[String: Any]]).dropFirst()); r[0]["t0"] = 1_907_436_000_000.0; x["rows"] = r; o["line"] = x }
        same(await box.flush(to: mac.mac).done.count, 1, "it had stopped"); same(mac.got.count, 1, "the next one is left alone")
        mac.mood = .offline; _ = try! await box.add(.line(.pause)); _ = try! await box.add(.line(.start)); same(await box.waiting.map { $0.body["what"] }, [.text("start")], "only the last of pause and start waits")
        same(Tap.line(.next, l.rows[2]).body, ["what": .text("next"), "id": .text("send-add0001")], "what the Mac reads"); same(Tap.line(.pause).body, ["what": .text("pause")], "and for pause")
    }
    do { // Their questions: one yes, and only to the list he saw.
        let m = state(fixture("today"))!, card = m.needs.first { $0.title == "Maplewhim" }!
        var sheet = Questions(card); sheet.pick(4, "LinkedIn"); sheet.type(6, "Mine"); let tap = Tap.okAnswers(sheet)!
        let mac = PretendMac(fixture("today")), file = scratch(), box = Outbox(file: file)
        _ = try! await box.add(tap); same(await Outbox(file: file).waiting.first?.body["texts"], .list(sheet.texts), "the answers are written down")
        mac.data = edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { var c = $0; if c["title"] as? String == "Maplewhim" { c["sha"] = ["pdf": "p", "answers": "other"] }; return c } }
        same(await box.flush(to: mac.mac).changed.count, 1, "the form changed since: nothing goes"); same(mac.got.count, 0, "nothing at all")
        mac.data = fixture("today"); _ = try! await box.add(Tap.okAnswers(sheet)!); mac.mood = .losesAnswer; _ = await box.flush(to: mac.mac)
        mac.mood = .fine
        mac.data = edited("today") { o in o["needs"] = (o["needs"] as! [[String: Any]]).map { var c = $0
            if c["title"] as? String == "Maplewhim" { c["sha"] = ["pdf": "p", "answers": "new"]; c["ok"] = ["pdf": false, "answers": true]; c["answers"] = zip(card.answers!, sheet.texts).map { ["q": $0.q, "a": $1] } }; return c } }
        same(await box.flush(to: mac.mac).done.count, 1, "it had landed: done"); same(mac.got.count, 1, "and not sent twice")
        same(mac.got[0].body["texts"] as? [String], sheet.texts, "in the Mac's order"); same(mac.got[0].body["seen"] as? String, card.sha?.answers, "for that list")
    }
    do { // Open on a message: once, however he taps and whatever the line does.
        let m = state(fixture("messages"))!, card = m.needs.first { $0.who == "Owen Castlebury" }!
        let mac = PretendMac(fixture("messages")), file = scratch(), box = Outbox(file: file)
        _ = try! await box.add(Tap.open(card)!); same(try! await box.add(Tap.open(card)!), false, "a double tap is one")
        mac.mood = .offline; _ = await box.flush(to: mac.mac); same(await Outbox(file: file).waiting.count, 1, "a dead line keeps it")
        mac.mood = .losesAnswer; _ = await box.flush(to: mac.mac)
        mac.mood = .says(409)                                   // the Mac is already reading it
        let news = await Outbox(file: file).flush(to: mac.mac)
        same([news.done.count, news.bad.count], [1, 0], "a no to the second try is fine"); same(Set(mac.got.map(\.mark)).count, 1, "one mark")
        same(mac.got[0].path, "retry", "to the Mac"); same(mac.got[0].body["id"] as? String, card.id, "for that card")
    }
    do { // A question he asked is not asked twice.
        let mac = PretendMac(fixture("today")), file = scratch(), box = Outbox(file: file), tap = Tap.ask("Is it remote?", card: nil, company: "Fernhollow")!
        _ = try! await box.add(tap); mac.mood = .losesAnswer; _ = await box.flush(to: mac.mac); mac.mood = .fine
        mac.data = edited("today") { o in o["talks"] = ["fernhollow": [["who": "you", "text": "Is it remote?", "at": Date().timeIntervalSince1970 * 1000]]] }
        same(await Outbox(file: file).flush(to: mac.mac).done.count, 1, "it is in the talk"); same(mac.got.count, 1, "asked once")
        let box2 = Outbox(file: scratch()); _ = try! await box2.add(tap); mac.mood = .losesAnswer; _ = await box2.flush(to: mac.mac); mac.mood = .fine
        mac.data = fixture("today"); _ = await box2.flush(to: mac.mac); same(mac.got.count, 3, "not in the talk: asked again")
    }
    do { // A double "next interview" ticks once.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch()), c = s.company("copperwren", at: s.at)!
        // The pretend state was written for its own day, so the interview is long over by the real clock.
        _ = try! await box.add(.round(c, .next)); mac.mood = .losesAnswer; _ = await box.flush(to: mac.mac); mac.mood = .fine
        mac.data = edited("today") { o in
            var p = o["pipeline"] as! [String: Any], st = p["stages"] as! [String: [Any]]
            st["interview"] = [["company": "Copperwren", "at": 1890000000000, "rounds": [["at": 1890000000000, "went": 1], ["at": 0]]]]; p["stages"] = st; o["pipeline"] = p }
        same(await box.flush(to: mac.mac).done.count, 1, "already at 2"); same(mac.got.count, 1, "ticked once")
    }
    do { // Too old, both ways, and a scan sooner.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch())
        _ = try! await box.add(.scan()); _ = try! await box.add(.skip(job))
        let hour = await box.flush(to: mac.mac, now: after(3600))
        same([hour.late.map(\.path), hour.done.map(\.path)], [["scan"], ["skip"]], "an hour later the scan is dropped and the skip is not")
        _ = try! await box.add(.skip(job2)); same(await box.flush(to: mac.mac, now: after(25 * 3600)).late.count, 1, "a day later he is told")
        _ = try! await box.add(.skip(job2)); mac.mood = .losesAnswer; _ = await box.flush(to: mac.mac)
        same(await box.flush(to: mac.mac, now: after(25 * 3600)).unsure.count, 1, "one that may have run is said to be unsure")
    }
    do { // Typing.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch()), c = s.company("copperwren", at: s.at)!
        for t in ["W", "We", "Went well"] { _ = try! await box.add(.note(c, 1, t)) }
        _ = try! await box.add(.note(c, 2, "Other"))
        _ = await box.flush(to: mac.mac)
        same(mac.got.map { $0.body["text"] as? String }, ["Went well", "Other"], "only the last words of each note go")
        do { _ = try await box.add(.prepOrder("copperwren", .say, Array(0..<20000))); check(false, "too long is refused out loud") } catch { check(true, "") }
        same(await box.waiting.count, 0, "and not kept as if it were fine")
    }
    do { // What he is told when the phone can't write, and when its file is damaged.
        let nowhere = Outbox(file: URL(fileURLWithPath: "/dev/null/taps.json"))
        do { _ = try await nowhere.add(.skip(job)); check(false, "a tap that can't be written down is not taken") } catch { check(true, "") }
        let file = scratch(); try! FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try! Data("[{\"mark\":".utf8).write(to: file)
        let box = Outbox(file: file); same(await box.waiting.count, 0, "a damaged file starts empty")
        check(FileManager.default.fileExists(atPath: file.path + ".bad"), "and is kept aside")
        _ = try! await box.add(.skip(job)); same(await Outbox(file: file).waiting.count, 1, "and works again")
    }
    do { // The Mac isn't sure who is asking: nothing ran, so the tap waits.
        let mac = PretendMac(fixture("today")), box = Outbox(file: scratch()); _ = try! await box.add(.skip(job))
        mac.mood = .says(403); _ = await box.flush(to: mac.mac); same(await box.waiting.map(\.tried), [false], "403 waits")
        mac.mood = .says(409); same(await box.flush(to: mac.mac).refused.count, 1, "409 is a no")
        _ = try! await box.add(.skip(job)); mac.mood = .says(502); _ = await box.flush(to: mac.mac); same(await box.waiting.map(\.tried), [true], "502 may have run")
    }
    // The app is killed at every point of a send: before it, during it, after it. The Mac's own check makes a repeat harmless.
    for lost in [false, true] {
        let mac = PretendMac(fixture("today")), file = scratch(), box = Outbox(file: file); _ = try! await box.add(.skip(job))
        let seen = Seen(); mac.during = { seen.file = try? Data(contentsOf: file) }
        if lost { mac.mood = .losesAnswer }
        _ = await box.flush(to: mac.mac)
        let atKill = scratch(); try! FileManager.default.createDirectory(at: atKill.deletingLastPathComponent(), withIntermediateDirectories: true); try! seen.file!.write(to: atKill)
        same(await Outbox(file: atKill).waiting.map(\.tried), [true], "while it is on its way the phone already knows it may have run")
    }
    // The last good answer.
    let file = scratch(), shelf = Shelf(file: file)
    check(shelf.read() == nil, "nothing kept yet"); try! shelf.keep(fixture("today"))
    check((try? shelf.keep(Data("<html>".utf8))) == nil, "a bad answer is not kept"); same(shelf.read()?.needs.count, s.needs.count, "the good one stays")
}
final class Seen: @unchecked Sendable { var file: Data? }

func theLine() async {
    for bad in ["", "   ", "http://mac.example/jobs", "mac", "https://", "https://a:b@mac.example", "https://mac.example/jobs?x=1", "ftp://mac.example", "https://mac.example/#x", "java script:1"] {
        check(Mac(address: bad) == nil, "not an address: \(bad)")
    }
    for good in ["mac.example", " https://mac.example ", "https://mac.example/jobs/", "HTTPS://mac.example/jobs"] {
        same(Mac(address: good)?.address.path, "/jobs", "an address: \(good)")
    }
    same([Mac.picturePath("/jobs/logo/abc1.png?v=3"), Mac.picturePath("/jobs/file/ab-1.pdf"), Mac.picturePath("/jobs/art/trail.png?v=1")], ["logo/abc1.png", "file/ab-1.png", "art/trail.png"], "pictures it may fetch")
    for bad in ["https://elsewhere.example/a.png", "/jobs/art/other.png", "/jobs/art/trail.png/x", "/jobs/logo/../state", "/jobs/state", "/jobs/logo/A.png/x", "/jobs/file/a b.pdf", "//x/jobs/logo/a.png", "/jobs/logo/a.png\n"] {
        check(Mac.picturePath(bad) == nil, "and nothing else: \(bad)")
    }
    let mac = PretendMac(Data("<html>".utf8))
    let page = try? await mac.mac.state()
    check(page == nil, "a sign-in page is not a state")
}

/// The widget's Scan key: two taps to start, two to stop, and it turns back by itself.
func scanKeyCheck() {
    let t = Date(timeIntervalSince1970: 1_800_000_000)
    var idle = Scan(), key = ScanKey()
    same(key.face(idle, now: t), .scan, "plain Scan")
    var r = key.press(idle, now: t)
    same(r.tap, nil, "the first tap only asks")
    key = r.key
    same(key.face(idle, now: t + 10), .ask, "it asks")
    same(key.face(idle, now: t + 31), .scan, "after 30 seconds it is plain Scan again")
    same(key.turnsBack, t + 30, "and redraws then")
    same(key.press(idle, now: t + 31).tap, nil, "a tap after that only asks again")
    r = key.press(idle, now: t + 10)
    same(r.tap?.path, "scan", "the second tap starts it")
    same(r.tap?.body.isEmpty, true, "a plain scan, not a resume")
    same(r.key, ScanKey(), "and the key forgets")
    idle.status = .stopped
    same(ScanKey().face(idle, now: t), .resume, "a stopped scan offers Resume")
    same(ScanKey(sure: t).face(idle, now: t + 5), .askResume, "and asks Resume scan?")
    same(ScanKey(sure: t).press(idle, now: t + 5).tap?.text("resume"), nil, "resume rides as a flag")
    same(ScanKey(sure: t).press(idle, now: t + 5).tap?.body["resume"], .flag(true), "resume picks it back up")
    var running = Scan(); running.status = .scanning
    same(ScanKey().face(running, now: t), .scanning, "it says Scanning")
    r = ScanKey().press(running, now: t)
    same(r.tap, nil, "one tap while scanning stops nothing")
    same(r.key.face(running, now: t + 60), .stop, "it arms Stop")
    same(r.key.face(running, now: t + 121), .scanning, "for 2 minutes")
    same(r.key.press(running, now: t + 60).tap?.path, "stop", "the second tap stops it")
    running.stopping = true
    same(ScanKey(arm: t).face(running, now: t), .stopping, "Stopping while it winds down")
    same(ScanKey(arm: t).press(running, now: t).tap, nil, "a tap then does nothing")
    same(ScanKey(sure: t + 60).face(Scan(), now: t), .scan, "a clock that went back never leaves it asking")
    // A waiting tap shows at once.
    let s = state(fixture("today"))!
    let started = s.applying([Tap.scan()], now: Date() + 1).scan
    same(started.isRunning, true, "a scan tap shows Scanning before the Mac answers")
    var on = s; on.scan.status = .scanning
    same(on.applying([Tap.stopScan()], now: Date() + 1).scan.stopping, true, "a stop tap shows Stopping")
}
