import Foundation
import SygnalistCore

/// The interviews after the next one, and how the widget's interview cards count down to them.
func laterCheck() {
    var ny = Calendar(identifier: .gregorian); ny.timeZone = TimeZone(identifier: "America/New_York")!
    let good = state(fixture("today"))!, nextAt = good.next!.at
    func ms(_ d: Date) -> Double { d.timeIntervalSince1970 * 1000 }
    same(good.later, [], "no later key: no later interviews")

    let two = nextAt + 2 * 86400, one = nextAt + 86400
    let s = state(edited("today") { o in
        o["later"] = [["company": "Northwind", "role": "Onboarding Lead", "at": ms(two), "who": "Sam"],
                      ["company": "Bad Time", "at": "soon"],              // no time: drops out, as next does
                      ["at": ms(one)],                                    // no company
                      7, NSNull(),
                      ["company": "Tidepool", "at": ms(one), "stories": "x", "ask": 3]]
    })
    check(s != nil, "a broken later never loses the answer")
    same(s?.later.map(\.company), ["Tidepool", "Northwind"], "the readable ones, soonest first")
    same(s?.later.last?.who, "Sam", "with who")
    same(s?.later.last?.role, "Onboarding Lead", "and the role")
    same(s?.later.first.map { $0.stories + $0.ask }, [], "no stories or asks is none")
    same(state(edited("today") { o in o["later"] = "nope" })?.later, [], "later that isn't a list is none")
    same(state(edited("today") { o in o["later"] = NSNull() })?.later, [], "nor is null")
    let many = state(edited("today") { o in o["later"] = (1...8).map { ["company": "Co \($0)", "at": ms(nextAt + Double($0) * 86400)] } })!
    same(many.later.count, 5, "five at most")
    same(s!.laterInterviews(now: two + 3599).map(\.company), ["Northwind"], "one stays until an hour after it starts")
    same(s!.laterInterviews(now: two + 3600), [], "then it goes")

    // How the cards count down: days, then a live clock on the day, then NOW.
    same(TimeLeft.to(nextAt, now: nextAt - 13 * 86400, ny), .days(13), "days off")
    same(TimeLeft.to(nextAt, now: nextAt - 13 * 86400, ny).words, "13 DAYS", "in words")
    same(TimeLeft.to(nextAt, now: ny.date(byAdding: .day, value: -1, to: nextAt)!, ny).words, "1 DAY", "one day, not 1 days")
    let morning = ny.startOfDay(for: nextAt) + 60
    same(TimeLeft.to(nextAt, now: morning, ny), .live(nextAt), "on the day, a live clock")
    same(TimeLeft.to(nextAt, now: morning, ny).words, nil, "that only the view draws")
    same(TimeLeft.to(nextAt, now: nextAt, ny), .now, "once it starts, NOW")
    same(TimeLeft.to(nextAt, now: nextAt + 1800, ny).words, "NOW", "and through its hour")

    // What the cards say.
    let iv = good.next!
    same(Interview.title(ofStory: "110 schools: how none left"), "110 schools", "a story's title is before the colon")
    same(Interview.title(ofStory: "The bakery chain that almost left"), "The bakery chain that almost left", "no colon, all of it")
    same(Interview.title(ofStory: " Live twice as fast : the rollout: part 2"), "Live twice as fast", "only the first colon")
    same(iv.lead, "The bakery chain that almost left", "lead with the first story")
    same(s?.later.first?.lead, nil, "no stories, nothing to lead with")
    same(iv.storyTitles.count, 3, "every story's title")
    let jan5 = ny.date(from: DateComponents(year: 2027, month: 1, day: 5, hour: 11, minute: 30))!
    var at = good.next!; at.at = jan5
    same(at.dayAndTime(ny), "Tue Jan 5 · 11:30 AM", "the day and time")
    at.at = ny.date(from: DateComponents(year: 2027, month: 1, day: 7, hour: 14))!
    same(at.dayAndTime(ny), "Thu Jan 7 · 2:00 PM", "minutes always")
    same(at.time(ny), "2:00 PM", "the time alone")
    check(iv.isToday(now: morning, ny) && !iv.isToday(now: morning - 120, ny), "today is the calendar day")

    // The widget turns by itself: at the midnight of the day, at the start, and an hour after.
    let turns = s!.interviewTurns(after: nextAt - 3 * 86400, ny)
    check(turns.contains(ny.startOfDay(for: nextAt)), "into today at midnight")
    check(turns.contains(nextAt) && turns.contains(nextAt + 3600), "to NOW at the start, and gone an hour later")
    check(turns.contains(ny.startOfDay(for: one)) && turns.contains(two + 3600), "the later ones too")
    same(turns, turns.sorted(), "in order")
    check(s!.interviewTurns(after: nextAt + 10, ny).allSatisfy { $0 > nextAt + 10 }, "only ones still to come")
    same(state(fixture("clear"))!.interviewTurns(after: good.at, ny), [], "no interview, no turns")

    // Weather words for the big weather.
    same(["clear", "cloud", "fog", "rain", "snow", "storm"].map { Weather(kind: $0).word }, ["Clear", "Cloudy", "Fog", "Rain", "Snow", "Storm"], "a word for every sky")
    same(Weather().word, "Cloudy", "no kind is drawn as cloud")
    same(Weather(kind: "hail").word, nil, "a sky the widget doesn't know says nothing")
    let calm = state(fixture("clear"))!
    check(Glimpse(state: calm, taps: [], now: calm.at).medium(scanning: false).isEmpty && calm.interview(now: calm.at) == nil && calm.later.isEmpty,
          "nothing booked, nothing waiting: medium has no rows, so it shows the forest and the weather")
    same(calm.weather.word, "Clear", "with the sky in a word")

    // The logo the cards use is the company's own row's.
    same(good.logo(of: iv.company, at: good.at), good.today(now: good.at).interviewLogo, "the same logo as the app's pinned interview")
    same(good.logo(of: "Nobody Here", at: good.at), nil, "none for a company it doesn't know")
}

/// How often the widget asks the Mac, and when the app tells it to redraw.
func refreshCheck() {
    var ny = Calendar(identifier: .gregorian); ny.timeZone = TimeZone(identifier: "America/New_York")!
    let s = state(fixture("today"))!, iv = s.next!.at
    func at(_ day: Date, _ h: Int, _ m: Int = 0) -> Date { ny.date(bySettingHour: h, minute: m, second: 0, of: day)! }
    let before = ny.date(byAdding: .day, value: -3, to: iv)!
    same(Refresh.wait(nil, now: before, ny), Refresh.normal, "nothing heard yet: the normal wait")
    same(Refresh.wait(s, now: at(before, 14), ny), 20 * 60, "a plain day: 20 min")
    same(Refresh.wait(s, now: at(before, 22, 59), ny), 20 * 60, "22:59 is still day")
    same(Refresh.wait(s, now: at(before, 23), ny), 30 * 60, "23:00 is night: 30 min")
    same(Refresh.wait(s, now: at(before, 3), ny), 30 * 60, "the middle of the night")
    same(Refresh.wait(s, now: at(before, 6, 59), ny), 30 * 60, "06:59 is still night")
    same(Refresh.wait(s, now: at(before, 7), ny), 20 * 60, "07:00 is day again")
    let scanning = state(edited("today") { o in o["scan"] = ["status": "scanning"] })!
    same(Refresh.wait(scanning, now: at(before, 14), ny), 5 * 60, "a scan running: 5 min")
    same(Refresh.wait(scanning, now: at(before, 2), ny), 5 * 60, "even at night")
    same(Refresh.wait(s, now: at(iv, 8), ny), 5 * 60, "the interview's day: 5 min")
    same(Refresh.wait(s, now: at(iv, 2), ny), 30 * 60, "but its night stays quiet")
    same(Refresh.wait(s, now: iv + 3599, ny), 5 * 60, "until an hour after it starts")
    same(Refresh.wait(s, now: iv + 3600, ny), 20 * 60, "then back to normal")
    let laterDay = ny.date(byAdding: .day, value: 2, to: iv)!
    let two = state(edited("today") { o in o["later"] = [["company": "Northwind", "at": laterDay.timeIntervalSince1970 * 1000]] })!
    same(Refresh.wait(two, now: at(laterDay, 9), ny), 5 * 60, "a later interview's day too")
    check(s.sameNews(as: state(edited("today") { o in o["at"] = (o["at"] as! Double) + 60_000 })), "only the answer's time moved: same news")
    check(!s.sameNews(as: scanning), "a scan started: news")
    check(!s.sameNews(as: nil), "nothing before: news")
}
