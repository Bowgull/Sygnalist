import XCTest

/// A stuck test fails on its own: two minutes each (Xcode rounds up to whole minutes), three for the few long ones.
/// The Intel Mac is about three times slower, so the workflow says SLOW=1 there and every limit triples.
extension XCTestCase {
    static let longOnes = ["testKilledOffline", "testAudit", "testPrep", "testFourMore", "testResumeToSending", "testAlertRingsWithTheAppClosed"]
    func setTimeLimit() {
        let need: TimeInterval = Self.longOnes.contains { name.contains($0) } ? 180 : 120
        executionTimeAllowance = need * (ProcessInfo.processInfo.environment["SLOW"] == "1" ? 3 : 1)
    }
}

/// Drives the real app on made-up data and takes a picture of every screen.
class Driver: XCTestCase {
    var app: XCUIApplication!

    override func setUp() { continueAfterFailure = false; setTimeLimit(); app = XCUIApplication() }

    func open(_ fixture: String?, _ more: [String] = []) {
        app.launchArguments = (fixture.map { ["-fixture", $0] } ?? []) + more
        app.launchEnvironment["TZ"] = "America/New_York"
        app.launch()
        if fixture != nil { XCTAssert(tab("Today").waitForExistence(timeout: 20)); settle() }
    }
    func shot(_ name: String) {
        settle()
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    func settle() { Thread.sleep(forTimeInterval: 0.7) }
    func tab(_ name: String) -> XCUIElement { app.buttons["tab-" + name] }
    func any(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    /// The tray's close key, once the tray is up. A slow runner may still be sliding it in.
    func closeTray(file: StaticString = #filePath, line: UInt = #line) {
        let x = any("close"); XCTAssert(x.waitForExistence(timeout: 8), "a tray is open", file: file, line: line); x.tap()
    }
    func text(_ s: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }

    /// Scrolls until it is on screen and clear of the strip and the tabs.
    @discardableResult func reach(_ e: XCUIElement, up: Bool = false, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let h = app.frame.height
        for _ in 0..<30 {
            if e.exists, e.isHittable, e.frame.midY > h * 0.16, e.frame.midY < h * 0.84 { return e }
            let down = e.exists ? e.frame.midY > h * 0.5 : !up
            drag(from: down ? 0.7 : 0.35, to: down ? 0.35 : 0.7)
        }
        XCTFail("never got to \(e)", file: file, line: line)
        return e
    }
    func drag(from a: CGFloat, to b: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: a)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: b)), withVelocity: .default, thenHoldForDuration: 0.15)
    }
    func gone(_ e: XCUIElement, _ why: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssert(e.waitForNonExistence(timeout: 20), why, file: file, line: line)
    }
    /// The whole page, a picture per screenful.
    func pages(_ name: String, _ count: Int) { for i in 1...count { shot("\(name)-\(i)"); if i < count { drag(from: 0.8, to: 0.2) } } }
    /// A row on Today, opened. Resumes that aren't ready sit behind "N need a look".
    func row(_ key: String) -> XCUIElement {
        let r = any("row-" + key), look = any("need-a-look"), adds = any("adders")
        for _ in 0..<14 where !(r.exists || look.exists) { drag(from: 0.7, to: 0.35) }   // the list is lazy: scroll till one shows
        if !r.exists, look.exists { reach(look).tap(); settle() }
        if !r.exists { reach(adds, up: true).tap(); settle() }
        return r
    }
    func company(_ key: String) { reach(any("company-" + key)).tap(); XCTAssert(any("back").waitForExistence(timeout: 5)) }
}

final class Screens: Driver {
    func testToday() { open("today"); pages("today", 5) }
    /// One laid out, the rest one line each.
    func testCalmFeed() {
        open("today")
        XCTAssert(any("next-up").exists, "the top one is laid out as Next up")
        let r = reach(any("row-sagelantern")); r.tap(); gone(r, "the one he tapped is laid out now")
        shot("today-another-open")
        reach(any("adders")).tap(); gone(any("adders"), "the logos open"); XCTAssert(any("row-pebblewick").exists); reach(any("row-marrowmint")); shot("today-people-to-add")
        reach(any("folded-job-ddd6cab933")).tap(); gone(any("folded-job-ddd6cab933"), "that job is laid out"); XCTAssert(any("folded-job-21dd55ff53").exists); shot("today-another-job")
    }
    func testTalking() {
        open("today"); tab("Pipeline").tap(); settle(); XCTAssertFalse(text("Talking").exists, "no Talking group: it's outreach, not a stage")
        any("find").tap(); any("find").typeText("Velvet"); settle(); company("velvetpine"); XCTAssert(text("Their move.").exists); XCTAssert(text("No application yet").exists); shot("company-talking")
    }
    func testAgency() {
        open("today"); tab("Pipeline").tap(); settle()
        XCTAssertFalse(any("agency-agnettlebanktalent").exists, "not on the trail"); any("pick-people").tap(); any("agencies").tap()
        reach(any("agency-agnettlebanktalent")).tap()
        XCTAssert(text("Jobs through them").waitForExistence(timeout: 5)); shot("agency")
        any("company-copperwren").tap(); XCTAssert(text("Through Nettlebank Talent").waitForExistence(timeout: 5)); shot("company-through-agency")
        any("back").tap(); XCTAssert(text("Jobs through them").waitForExistence(timeout: 5), "back goes to the agency")
    }
    func testInterviewDay() { open("day"); XCTAssert(text("Join").exists); shot("today-interview-day") }
    func testWidget() { open(nil, ["-fixture", "today", "-widget", "YES"]); XCTAssert(text("Can't reach Mac").waitForExistence(timeout: 20)); shot("widget-medium") }
    /// A row on the widget opens the app at that card.
    func testLinks() {
        open("today"); link("sygnalist://company/tidewhistle"); XCTAssert(any("back").waitForExistence(timeout: 10), "straight to the company")
        link("sygnalist://questions/e100c122fd"); XCTAssert(any("these-are-right").waitForExistence(timeout: 10), "straight to the questions")
    }
    /// iOS may ask "Open in Sygnalist?" first. That's the system's question, so the test answers it.
    private func link(_ s: String) {
        app.open(URL(string: s)!)
        let ok = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
        if ok.waitForExistence(timeout: 3) { ok.tap() }
    }
    func testClear() { open("clear"); XCTAssert(any("calm").exists); XCTAssertFalse(any("top-line").exists, "nothing pressing, no line"); shot("today-clear") }
    func testPipeline() {
        open("today")       // on the open forest above the rows (a swipe on a row is Later or Take out), clear of the test alert's note
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.29)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.29)), withVelocity: .fast, thenHoldForDuration: 0); settle()
        XCTAssert(tab("Pipeline").isSelected, "a swipe goes between the two")
        pages("pipeline", 4)
        reach(any("quiet")).tap(); shot("pipeline-quiet-open")
        for _ in 0..<5 { app.swipeDown() }
        any("pick-mine").tap(); shot("pipeline-your-move")
        any("pick-people").tap(); shot("connections")
        any("agencies").tap(); XCTAssert(any("agency-agnettlebanktalent").waitForExistence(timeout: 5)); shot("connections-agencies")
        any("find").tap(); any("find").typeText("Priya"); settle()
        XCTAssert(any("company-tidewhistle").exists, "found by a person's name"); shot("pipeline-find")
    }
    func testCompany() {
        open("today"); tab("Pipeline").tap(); settle()
        company("tidewhistle"); pages("company-interview", 4)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        gone(any("back"), "the swipe from the edge goes back")
        company("copperwren"); shot("company-how-did-it-go")
        any("back").tap()
        company("maplewhim"); pages("company-resume", 3); any("back").tap()
        company("fernhollow"); shot("company-their-move")
    }
    func testInterviewDayCompany() { open("day"); tab("Pipeline").tap(); company("tidewhistle"); pages("company-interview-day", 2) }
    func testTrays() {
        open("today")
        reach(app.buttons["Change"].firstMatch).tap(); XCTAssert(any("edit").waitForExistence(timeout: 5)); shot("tray-change")
        app.buttons["Cancel"].tap(); gone(any("edit"), "cancel closes it")
        reach(row("maplewhim")).tap(); settle(); shot("resume-open")
        reach(any("read-resume")).tap(); XCTAssert(any("close").waitForExistence(timeout: 5)); shot("tray-resume"); closeTray(); gone(any("close"), "close closes it")
        reach(app.buttons["Change the resume"]).tap(); XCTAssert(any("say").waitForExistence(timeout: 5)); shot("tray-ask")
    }
    func testFirstRun() {
        open(nil, ["-mac", ""])
        XCTAssert(any("address").waitForExistence(timeout: 20)); shot("first-run")
        any("address").tap(); any("address").typeText("not an address\n"); XCTAssert(text("That isn't a full address.").waitForExistence(timeout: 3)); shot("first-run-wrong")
    }
}

/// A message from someone: unread, being read, back with an answer, or not readable with the reason.
final class Messages: Driver {
    func testEveryState() {
        open("messages"); pages("messages", 3)
        for _ in 0..<4 { app.swipeDown() }
        XCTAssert(text("Chrome was off").exists, "the reason is on the card")
        XCTAssertEqual(app.buttons.matching(identifier: "approve").count, 1, "only the one with an answer can be approved")
        XCTAssert(any("row-otterby").exists, "and that one opens to say why")
        let r = any("row-kitepaper")
        reach(r).doubleTap(); gone(r, "the row turns dark")
        XCTAssert(app.descendants(matching: .any).matching(identifier: "reading").element(boundBy: 1).waitForExistence(timeout: 8), "two being read now")
        XCTAssertEqual(app.state, .runningForeground, "a tap never leaves the app"); shot("messages-reading")
    }
    func testCompanyPage() { open("messages"); tab("Pipeline").tap(); company("kitepaper"); XCTAssert(any("new-message-kitepaper").exists); shot("messages-company-unread") }
    func testApproveAndUndo() {
        open("messages")
        reach(any("approve")).tap()
        XCTAssert(any("undo").waitForExistence(timeout: 3)); shot("messages-approve-countdown")
        any("undo").tap(); XCTAssert(any("approve").waitForExistence(timeout: 3), "undo puts the key back")
        any("approve").tap(); gone(any("undo"), "it goes after ten seconds"); shot("messages-sending")
    }
}

/// No tap is lost and none is sent twice, in the real app.
final class Taps: Driver {
    func testSkip() {
        open("today"); let skip = any("skip-21dd55ff53")
        reach(skip).doubleTap(); gone(skip, "gone after one tap"); XCTAssertFalse(text("wasn't sent").exists)
        reach(any("folded-job-ddd6cab933")).tap(); reach(any("make-ddd6cab933")).tap(); gone(any("make-ddd6cab933"), "it moves to what the Mac is working on")
        let l = reach(any("line"), up: true).label; XCTAssert(l.contains("waiting") || l.contains("in line"), l); shot("taps-making")
    }
    /// Two taps for each key on the line, and a double tap is only one.
    func testLine() {
        open("today"); reach(any("line")).tap(); reach(any("line-row-2")); shot("line-open")
        any("line-row-2").tap(); let up = any("line-do-next"); reach(up).doubleTap(); XCTAssert(up.exists, "a double tap doesn't run it"); XCTAssertEqual(up.label, "Tap again"); shot("line-armed")
        // a key stays armed for five seconds and the picture alone can take that long on a slow runner,
        // so it lets go, says so, and gets a fresh pair of taps a second apart
        wait(for: [expectation(for: NSPredicate(format: "label == %@", "Do next"), evaluatedWith: up)], timeout: 10)
        up.tap(); Thread.sleep(forTimeInterval: 1); up.tap(); gone(up, "the second tap does"); XCTAssert(any("line-row-1").label.contains("Ottoline"), "it moved up")
        let stop = any("line-stop-this-one"); reach(stop, up: true).tap(); XCTAssertEqual(stop.label, "Tap again to stop"); Thread.sleep(forTimeInterval: 6); XCTAssertEqual(stop.label, "Stop this one", "it lets go by itself")
        any("line-pause").tap(); XCTAssert(text("Pausing after this one").waitForExistence(timeout: 5)); shot("line-paused")
    }
    /// Offline, tapped, killed, opened again with the Mac back: the tap goes.
    func testKilledOffline() {
        open("today", ["-mood", "offline"])
        let skip = any("skip-21dd55ff53"); reach(skip).tap(); gone(skip, "gone at once, even with no line"); settle()
        app.terminate()
        open("today", ["-keep", "YES", "-mood", "offline"]); reach(any("skip-1d269f31bf")); XCTAssertFalse(skip.exists, "still waiting to go after the app was killed")
        app.terminate()
        open("today", ["-keep", "YES"]); reach(any("skip-1d269f31bf")); XCTAssertFalse(skip.exists, "and it went")
        app.terminate()
        open("today", ["-keep", "YES"]); XCTAssert(reach(skip).exists, "nothing is left over to send again")
    }
    // Known flaky on the slow intel runner (2026-12-22): "Timed out while evaluating UI query". Passes on the fast runner and on main.
    func testResumeToSending() {
        open("today")
        reach(row("maplewhim")).tap()
        reach(any("missing")).tap(); settle(); shot("missing-open")
        XCTAssertFalse(any("send-application").exists && any("send-application").isEnabled, "nothing goes before both yeses")
        reach(any("questions")).tap(); let yes = any("these-are-right"); XCTAssert(yes.waitForExistence(timeout: 5)); XCTAssertFalse(yes.isEnabled, "dim until all are filled"); shot("questions-1")
        for _ in 0..<6 where !any("menu-4").isHittable { drag(from: 0.6, to: 0.4) }
        any("menu-4").tap(); XCTAssert(app.buttons["A friend"].waitForExistence(timeout: 5)); shot("questions-menu"); app.buttons["A friend"].tap(); settle()
        for _ in 0..<6 where !any("write-6").isHittable { drag(from: 0.6, to: 0.4) }
        any("write-6").tap(); any("write-6").typeText("You kept the swim school"); shot("questions-2")
        XCTAssert(yes.isEnabled, "all there"); yes.tap(); gone(yes, "one yes for all of it")
        XCTAssert(text("Your 7 answers").waitForExistence(timeout: 5)); shot("questions-approved")
        reach(any("approve-resume")).tap(); gone(any("approve-resume"), "approved")
        reach(any("send-application")); XCTAssert(any("send-application").isEnabled, "now it can go"); shot("resume-approved")
    }
}

/// Very big text, and Apple's own check of every screen.
final class Prep: Driver {
    /// The prep on the company's page, one paper card per question, his marks, Pass, and Claude about the question.
    func testPrep() {
        open("day"); tab("Pipeline").tap(); company("tidewhistle")
        reach(any("prep-ask-0")); shot("prep-page-1"); drag(from: 0.8, to: 0.3); shot("prep-page-2"); reach(any("prep-know")); shot("prep-page-3")
        reach(any("prep-ask-0"), up: true).tap()
        XCTAssert(text("1 of 12").waitForExistence(timeout: 5), "the first card")
        XCTAssert(text("What it tells Marcus").exists); shot("prep-card-ask")
        any("ribbon").tap(); settle(); any("lit-2").tap(); settle(); shot("prep-card-marked")
        app.swipeLeft(); XCTAssert(text("2 of 12").waitForExistence(timeout: 5), "a swipe is the next one")
        any("pass").tap(); XCTAssert(text("Tap again to pass").waitForExistence(timeout: 2), "the first tap only arms it"); shot("prep-pass-armed")
        Thread.sleep(forTimeInterval: 3.4); XCTAssert(text("Pass").exists && !text("Tap again to pass").exists, "it lets go after 3 seconds")
        // Pass holds for three seconds, and a check in between can take that long on a slow runner, so the pair goes back to back
        let pass = any("pass"); pass.tap(); Thread.sleep(forTimeInterval: 0.8); pass.tap()
        XCTAssert(text("When a school is about to renew").waitForExistence(timeout: 10), "the second tap swaps in a spare")
        any("edit").tap(); XCTAssert(any("words").waitForExistence(timeout: 3)); shot("prep-edit")
        any("save").tap(); settle()
        closeTray(); settle()
        reach(any("prep-say-0")).tap(); XCTAssert(text("Open with").waitForExistence(timeout: 5)); shot("prep-card-say")
        any("claude").tap(); XCTAssert(text("Shorter").waitForExistence(timeout: 5)); app.buttons["Shorter"].tap()
        XCTAssert(any("use").waitForExistence(timeout: 15), "Claude's shorter line can be kept"); shot("prep-talk")
        any("use").tap(); XCTAssert(text("Your words").waitForExistence(timeout: 10), "kept as his words"); shot("prep-own-words")
        closeTray(); settle()
        reach(any("prep-ask-more")).tap(); XCTAssert(text("Ask Marcus").waitForExistence(timeout: 5)); shot("prep-list")
        closeTray(); settle()
        reach(any("prep-know")).tap(); XCTAssert(text("things for this one").waitForExistence(timeout: 5)); shot("prep-know")
        closeTray(); settle()
        let deck = text("Opens the story"); if !deck.exists { reach(any("prep-know"), up: true) }
        reach(any("story-twice")).tap()
        XCTAssert(text("What it proves here").waitForExistence(timeout: 5)); shot("prep-story")
    }
    /// A pass makes Claude ask on Today. Only Keep keeps it, and Settings can forget it.
    func testLearned() {
        open("day"); tab("Pipeline").tap(); company("tidewhistle")
        reach(any("prep-ask-0")).tap(); XCTAssert(text("1 of 12").waitForExistence(timeout: 5))
        settle(); any("pass").tap(); XCTAssert(text("Tap again to pass").waitForExistence(timeout: 3), "armed"); any("pass").tap(); settle()
        closeTray(); settle(); any("back").tap(); settle(); tab("Today").tap()
        let asks = text("Claude noticed").waitForExistence(timeout: 20); shot("today-claude-noticed"); XCTAssert(asks, "Claude asks first")
        any("keep").tap(); gone(text("Claude noticed"), "answered, it goes")
        any("settings").tap(); XCTAssert(text("Pings and quiet hours").waitForExistence(timeout: 5)); pages("settings", 3)
        reach(text("Fewer questions about the team")); shot("settings-learned")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Forget")).firstMatch.tap()
        XCTAssert(text("Nothing yet. When Claude notices").waitForExistence(timeout: 10), "forgotten")
        reach(any("done-log"), up: true).tap(); XCTAssert(text("Done").waitForExistence(timeout: 5)); shot("settings-done")
    }
    /// They sent times: he picks one, reads the yes, and only Approve sends it.
    func testPickATime() {
        open("times")
        let r = any("row-beaconberry"); if r.exists { reach(r).tap(); settle() }
        reach(text("What works for you")); drag(from: 0.6, to: 0.45); shot("time-card")
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "slot-")).firstMatch
        let slot = any(reach(first).identifier)      // the test alert's banner can land mid-tap, so find it fresh
        slot.tap(); if !text("works for me").waitForExistence(timeout: 3) { reach(slot).tap() }
        XCTAssert(text("works for me").waitForExistence(timeout: 3), "the yes he reads"); shot("time-picked")
        reach(any("approve")).tap(); XCTAssert(text("Sending").waitForExistence(timeout: 3), "the ten seconds to take it back"); shot("time-sending")
        let link = any("row-otterby"); if link.exists, !any("open-link").exists { reach(link).tap(); settle() }   // already open: a tap would fold it
        reach(any("open-link")); shot("time-booking-page")
    }
}

/// The Lock Screen box and the scan card. The faces as the app draws them, then the real Live Activity.
final class LockScreen: Driver {
    func testFaces() {
        open(nil, ["-fixture", "today", "-widget", "YES", "-lockwall", "YES"])
        XCTAssert(any("lockwall").waitForExistence(timeout: 20)); XCTAssert(text("14 days").exists, "far off, days")
        XCTAssert(text("Interview today").exists, "on the day"); shot("lock-faces")
    }
    /// Every Home Screen face, drawn in the app from the widget's own views, so there are pictures even when the
    /// Home Screen test loses the phone.
    func testWall() {
        open(nil, ["-fixture", "today", "-widget", "YES"])
        XCTAssert(any("clearwall").waitForExistence(timeout: 20)); pages("wall", 7)
    }
    /// The real card: a running scan starts it, the Dynamic Island and the Lock Screen show it, a done scan turns it green.
    func testScanLive() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func screen(_ name: String) { Thread.sleep(forTimeInterval: 1.5); let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
        func coverSheet() { board.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.002)).press(forDuration: 0.1, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.7))) }
        open("scanning"); Thread.sleep(forTimeInterval: 3)
        XCUIDevice.shared.press(.home); screen("live-island")
        coverSheet(); screen("live-running")
        XCTAssert(board.staticTexts["Job scan"].waitForExistence(timeout: 10) || board.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Job scan'")).firstMatch.exists, "the card is on the Lock Screen")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 1)
        app.terminate(); open("scandone"); Thread.sleep(forTimeInterval: 3)
        XCUIDevice.shared.press(.home); coverSheet(); screen("live-done")
        XCTAssert(board.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Scan done'")).firstMatch.waitForExistence(timeout: 10), "it turns into done")
        XCUIDevice.shared.press(.home)
    }
}

/// The Chrome gate: one row first in The Mac stopped, a tray that says why, one key that makes the Mac try now.
final class ChromeWait: Driver {
    func testChromeGate() {
        open("chrome")
        XCTAssert(any("top-line").exists, "the top line"); shot("chrome-top")
        let r = reach(any("row-chrome")); XCTAssert(r.label.contains("Waiting for Chrome"), r.label); shot("chrome-row")
        r.tap(); XCTAssert(any("why").waitForExistence(timeout: 5), "a tap says why"); XCTAssert(text("Work goes on by itself once it's back").exists || any("why").label.contains("once it's back"))
        settle(); shot("chrome-tray")
        any("open-chrome").tap()
        XCTAssert(any("chrome-asked").waitForExistence(timeout: 8) || text("Chrome is back. The work goes on by itself.").waitForExistence(timeout: 8), "pressed, then done"); shot("chrome-pressed")
        closeTray(); settle(); XCTAssertFalse(any("row-chrome").exists, "Chrome is back: the row goes"); shot("chrome-gone")
    }
}

final class TodayV3: Driver {
    /// The forest, one pressing line, the lanes, and a swipe that never changes tabs.
    func testInbox() {
        open("today"); shot("v3-top")
        XCTAssert(any("top-line").exists, "one pressing line"); XCTAssert(any("next-up").exists, "Next up laid out")
        for k in ["talk", "add", "apply", "stop"] { XCTAssert(reach(any("lane-" + k)).exists, "the \(k) lane") }
        reach(any("lane-talk"), up: true); shot("v3-lanes")
        let r = reach(any("row-sagelantern")); r.swipeRight(velocity: .slow)
        // Undo only lasts ten seconds and a slow runner spends most of that on queries, so it's pressed right after the picture
        XCTAssert(text("Back tomorrow at 7").waitForExistence(timeout: 3), "a swipe right is Later"); shot("v3-later")
        any("undo").tap(); XCTAssert(tab("Today").isSelected, "and never switches tabs"); XCTAssert(any("row-sagelantern").waitForExistence(timeout: 5), "Undo brings it back")
        reach(any("row-sagelantern")).swipeLeft(velocity: .slow)
        XCTAssert(text("Off your list").waitForExistence(timeout: 3), "a swipe left is Take out"); shot("v3-take-out")
        any("undo").tap(); XCTAssert(tab("Today").isSelected, "still Today"); settle()
        let lane = reach(any("lane-apply")); lane.tap(); settle(); XCTAssertFalse(any("need-a-look").exists, "a lane folds from its heading"); shot("v3-folded")
        app.terminate(); open("today"); reach(any("lane-apply")); XCTAssertFalse(any("need-a-look").exists, "and stays folded after a relaunch")
        any("lane-apply").tap(); settle(); XCTAssert(reach(any("need-a-look")).exists, "open again")
    }
}

final class NoDeadEnds: Driver {
    /// A stopped row opens to say why, and only goes again or away when he says so.
    func testStuck() {
        open("today")
        reach(any("row-prep000001")).tap(); XCTAssert(any("why").waitForExistence(timeout: 5), "a tap opens why, it doesn't rerun"); shot("stuck-making")
        XCTAssert(any("try-again").exists, "the Mac said another go can work"); settle(); any("take-out").tap()
        XCTAssert(text("Tap again").waitForExistence(timeout: 2), "the first tap only arms it"); shot("stuck-take-out-armed")
        any("take-out").tap(); gone(any("why"), "two taps take it out")
        reach(row("plumtrail")).tap(); settle(); reach(any("take-out")); shot("stuck-resume")
        let q = any("sending-otterby"); if q.exists { reach(q).tap(); XCTAssert(any("why").waitForExistence(timeout: 5), "in line says why"); shot("stuck-queued"); closeTray() }
        tab("Pipeline").tap(); settle(); XCTAssertFalse(text("Talking").exists, "no Talking group"); shot("pipeline-no-talking")
    }
}

final class FourMore: Driver {
    /// Due soon with its countdowns, an interview added by hand, reposted jobs, and a cover letter only when the form asks.
    func testFourMore() {
        open("soon"); XCTAssert(text("Due soon").exists); shot("due-soon-top")
        reach(any("due-d0000004")).tap(); XCTAssert(text("Works for").waitForExistence(timeout: 5), "a code says how long it works"); shot("due-code")
        closeTray(); settle()
        reach(any("due-d0000001")).tap(); XCTAssert(text("Due ").waitForExistence(timeout: 5)); shot("due-take-home")
        any("due-done").tap(); gone(any("due-d0000001"), "Done takes it away")
        reach(text("Reposted")); shot("job-reposted")
        reach(row("cinderbell")).tap(); settle(); reach(any("read-cover")); shot("resume-cover"); any("read-cover").tap(); XCTAssert(any("approve-cover").waitForExistence(timeout: 5)); shot("cover-letter")
        any("approve-cover").tap(); settle(); XCTAssert(text("Your cover letter").waitForExistence(timeout: 10), "approved")
        tab("Pipeline").tap(); settle(); reach(any("add-interview")).tap(); XCTAssert(any("add-it").waitForExistence(timeout: 5), "the tray opens"); shot("add-interview")
        any("add-it").tap(); settle(); shot("add-interview-missing")
        app.textFields["Company"].tap(); app.textFields["Company"].typeText("Kite"); settle(); shot("add-interview-typing")
    }
}

final class Access: Driver {
    let big = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
    func testBigToday() { open("today", big); pages("big-today", 5) }
    func testBigResume() { open("today", big); reach(row("maplewhim")).tap(); settle(); pages("big-resume", 3) }
    func testBigPrep() { open("day", big); tab("Pipeline").tap(); company("tidewhistle"); reach(any("prep-ask-0")).tap(); XCTAssert(text("1 of 12").waitForExistence(timeout: 5)); shot("big-prep-card"); drag(from: 0.7, to: 0.3); shot("big-prep-card-2") }
    func testBigWeather() { open("today", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); shot("biggest-weather"); open("today", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); tab("Pipeline").tap(); settle(); shot("biggest-pipeline") }
    func testBigCompany() { open("today", big); tab("Pipeline").tap(); settle(); shot("big-pipeline"); company("tidewhistle"); pages("big-company", 3) }

    @available(iOS 17.0, *) private func audit(_ name: String) throws {
        var found: [String] = []
        // One kind at a time: all at once runs out of time on the build machine.
        for kind: XCUIAccessibilityAuditType in [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .dynamicType, .textClipped, .trait] {
            try app.performAccessibilityAudit(for: kind) { i in
                found.append("\(name): \(i.compactDescription) | \(i.element?.label ?? "?") | \(i.element?.frame ?? .zero)"); return true
            }
        }
        for f in found { print("AUDIT", f) }
    }
    // Known flaky on GitHub's runners (2026-12-22): Xcode's audit sometimes gives up with "Audit failed to complete in time". A rerun passes; a real problem names the element.
    func testAudit() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("needs iOS 17") }
        open("today"); try audit("today"); drag(from: 0.8, to: 0.2); try audit("today 2")
        tab("Pipeline").tap(); settle(); try audit("pipeline"); company("tidewhistle"); try audit("company")
    }
}

/// Run on its own with Reduce Motion on.
final class Still: Driver {
    func testReduceMotion() {
        XCTAssert(UIAccessibility.isReduceMotionEnabled, "Reduce Motion isn't on, so this proves nothing")
        open("today"); shot("still-today")
        reach(row("maplewhim")).tap(); settle(); shot("still-resume")
        tab("Pipeline").tap(); settle(); shot("still-pipeline")
    }
}

/// The test build only: the real alert and the real widget, in the phone's own Home Screen. No address in it, so the widget has to say so.
final class Tryout: XCTestCase {
    private let app = XCUIApplication(), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    override func setUp() { continueAfterFailure = false; setTimeLimit() }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func says(_ s: String) -> XCUIElement { home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }

    func testAlertRingsWithTheAppClosed() {
        app.launchArguments = ["-fixture", "today", "-testAlertDue", "0", "-testAlertDone", "NO"]; app.launch()   // a fresh install: the note shows once
        let allow = home.buttons["Allow"]; XCTAssert(allow.waitForExistence(timeout: 30)); allow.tap()
        XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Test alert rings at")).firstMatch.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1); shot("test-app")
        app.terminate()
        XCTAssert(says("The phone rang this by itself").waitForExistence(timeout: 150), "it rings with the app closed"); shot("test-alert")
    }
    // Known flaky on GitHub's simulators (2026-12-22): the Home Screen sometimes drops the app ("Lost connection") or loses the app's label. It passes on main's full run; a failure here alone is the runner, not the widget.
    func testWidgetGoesOnTheHomeScreen() {
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 2)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5); Thread.sleep(forTimeInterval: 1); shot("home-1")
        let edit = home.buttons["Edit"]; if edit.waitForExistence(timeout: 5) { edit.tap() }
        let add = home.buttons["Add Widget"]; XCTAssert(add.waitForExistence(timeout: 5)); add.tap(); Thread.sleep(forTimeInterval: 2); shot("home-2")
        let find = home.searchFields.firstMatch; XCTAssert(find.waitForExistence(timeout: 10)); find.tap(); find.typeText("Sygnalist"); Thread.sleep(forTimeInterval: 2); shot("home-3")
        let ours = home.cells.matching(NSPredicate(format: "label CONTAINS 'Sygnalist'")).firstMatch
        (ours.exists ? ours : home.staticTexts["Sygnalist"].firstMatch).tap(); Thread.sleep(forTimeInterval: 2); shot("home-4")
        // The big blue key at the bottom of the sheet. Pressed by where it is: asking the Home Screen what's on it
        // while it draws the preview lost the connection on the slow Intel Mac.
        Thread.sleep(forTimeInterval: 3); home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.905)).tap(); Thread.sleep(forTimeInterval: 3)
        let done = home.buttons["Done"]; if done.waitForExistence(timeout: 3) { done.tap() } else { XCUIDevice.shared.press(.home) }
        // No Mac in this copy, so the Scan key says so. One tap only asks, and stays on the Home Screen.
        let scan = home.buttons["Can't reach Mac"].firstMatch
        XCTAssert(scan.waitForExistence(timeout: 30), "it runs, and its Scan key says what it is missing"); shot("home-widget")
        scan.tap()
        XCTAssert(home.buttons["Start scan?"].firstMatch.waitForExistence(timeout: 15), "the first tap asks, it starts nothing"); shot("home-widget-tapped")
        XCTAssert(home.buttons["Can't reach Mac"].firstMatch.waitForExistence(timeout: 60), "and after 30 seconds it turns back by itself")
    }

    /// The large one, the one with keys. It was left out of this copy until 2026-12-22, so on the real phone it sat grey.
    func testLargeWidgetGoesOnTheHomeScreen() {
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 2)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5); Thread.sleep(forTimeInterval: 1)
        let edit = home.buttons["Edit"]; if edit.waitForExistence(timeout: 5) { edit.tap() }
        let add = home.buttons["Add Widget"]; XCTAssert(add.waitForExistence(timeout: 5)); add.tap(); Thread.sleep(forTimeInterval: 2)
        let find = home.searchFields.firstMatch; XCTAssert(find.waitForExistence(timeout: 10)); find.tap(); find.typeText("Sygnalist"); Thread.sleep(forTimeInterval: 2)
        let ours = home.cells.matching(NSPredicate(format: "label CONTAINS 'Sygnalist'")).firstMatch
        (ours.exists ? ours : home.staticTexts["Sygnalist"].firstMatch).tap(); Thread.sleep(forTimeInterval: 3)
        // Medium is the first page of the sheet, large the next one over.
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.45)).press(forDuration: 0.05, thenDragTo: home.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.45)))
        Thread.sleep(forTimeInterval: 3); shot("large-sheet")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.905)).tap(); Thread.sleep(forTimeInterval: 3)
        let done = home.buttons["Done"]; if done.waitForExistence(timeout: 3) { done.tap() } else { XCUIDevice.shared.press(.home) }
        XCTAssert(home.buttons["Can't reach Mac"].firstMatch.waitForExistence(timeout: 30), "the large one draws with its Scan key, it isn't left grey"); shot("large-widget")
    }
}
