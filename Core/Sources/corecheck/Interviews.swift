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

    // The logo the cards use is the company's own row's.
    same(good.logo(of: iv.company, at: good.at), good.today(now: good.at).interviewLogo, "the same logo as the app's pinned interview")
    same(good.logo(of: "Nobody Here", at: good.at), nil, "none for a company it doesn't know")
}
