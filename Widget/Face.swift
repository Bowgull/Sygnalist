import SwiftUI
import SygnalistCore

/// What the widget knows at one moment.
struct Glance {
    var at: Date
    var state: MacState?
    var heard: Date?            // the last time the Mac answered
    var reached = true
    var hasAddress = true
    var logos: [String: Data] = [:]
    var key = ScanKey()         // where the Scan key's two taps stand
    var seen: MacState?         // as the Mac said it, before the taps still waiting
    var taps: [Tap] = []        // waiting for the Mac: their rows show lit
    var pager = Pager()         // which page this size is on, and small's side
    var size = CGSize(width: 364, height: 170)

    /// The rows as the Claude widget drew them.
    var glimpse: Glimpse? { (seen ?? state).map { Glimpse(state: $0, taps: taps, now: at) } }
    /// The Mac is scanning, and can be reached.
    var scanning: Bool { state?.scan.isRunning == true && !ScanKeyFace(glance: self, height: 0).off }
}

/// The top strip, as the Claude widget had it: the temperature, the interview plate only when one is booked, the Scan key.
/// With the interview big under it, no plate; with the weather big, only the Scan key.
struct GlanceTop<Scan: View>: View {
    var glance: Glance
    var height: CGFloat
    var scan: Scan
    var plate = true
    var weather = true
    var body: some View {
        HStack(spacing: 6) {
            if weather, let s = glance.state, let t = s.weather.tempC {
                HStack(spacing: 4) {
                    SkyGlyph(kind: s.weather.kind ?? "cloud", dark: s.timeOfDay == .night || s.timeOfDay == .dusk)
                    Text("\(Int(t.rounded()))°").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundColor(Look.cream).fixedSize()
                }
                .frame(width: 66, height: height).background(KeyFace(fill: Look.plate, lip: 2))
            }
            if plate, let iv = glance.state?.interview(now: glance.at) {
                Link(destination: Place.company(Company.key(iv.company)).url) { InterviewPlate(iv: iv, now: glance.at).frame(maxWidth: .infinity).frame(height: height) }
            } else { Spacer(minLength: 0) }
            scan
        }
        .frame(height: height)
    }
}

/// The booked interview: the company, its day and time, and how long until it (a live countdown on the day).
struct InterviewPlate: View {
    var iv: Interview
    var now: Date
    var body: some View {
        let days = Words.days(from: now, to: iv.at)
        VStack(alignment: .leading, spacing: 3) {
            Text(iv.company).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(Look.cream).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 5) {
                Text(InterviewPlate.when(iv, now: now, short: true)).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundColor(Look.lilac).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if iv.at <= now { Text("NOW") }
                    else if days > 0 { Text("\(days) " + (days == 1 ? "DAY" : "DAYS")) }
                    else { Text(timerInterval: now...iv.at, countsDown: true) }
                }
                .font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundColor(Look.gold).lineLimit(1).fixedSize()
            }
        }
        .padding(.horizontal, 8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(KeyFace(fill: Look.plate, lip: 2)).accessibilityElement(children: .combine)
    }
}

extension InterviewPlate {
    /// "Thu 3 PM", the weekday only when it isn't today. Short: "Thu 3pm".
    static func when(_ iv: Interview, now: Date, short: Bool) -> String {
        let day = Words.days(from: now, to: iv.at) > 0 ? iv.at.formatted(.dateTime.weekday(.abbreviated)) + " " : ""
        let time = Words.clock(iv.at).replacingOccurrences(of: ":00", with: "")
        return day + (short ? time.replacingOccurrences(of: " AM", with: "am").replacingOccurrences(of: " PM", with: "pm") : time)
    }
}

/// The Scan key: binoculars and a word, two taps for anything to happen.
struct ScanKeyFace: View {
    var glance: Glance
    var height: CGFloat
    var body: some View {
        let (word, fill, ink) = look
        HStack(spacing: 6) {
            if word.count <= 6, ink != .white { Binoculars(size: 17) }
            Text(word).font(.system(size: 13, weight: .bold, design: .rounded)).multilineTextAlignment(.center).lineLimit(2).fixedSize()
        }
        .foregroundColor(ink).padding(.leading, 6).padding(.trailing, 10).padding(.bottom, 2)
        .frame(width: 98, height: height).background(KeyFace(fill: fill, lip: 4))
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
    /// Can't reach the Mac when nothing good has come for half an hour.
    var off: Bool { !glance.hasAddress || glance.state == nil || (!glance.reached && glance.at.timeIntervalSince(glance.heard ?? .distantPast) > 29 * 60) }
    var face: SygnalistCore.ScanKey.Face { glance.key.face(glance.state?.scan ?? SygnalistCore.Scan(), now: glance.at) }
    var label: String { face == .stop ? "Stop the scan" : off && ![.stopping, .scanning, .ask, .askResume].contains(face) ? "Can't reach Mac" : face.word }
    private var look: (String, Color, Color) {
        switch face {
        case .stopping: return ("Stopping", Look.plum, Color(hex: 0xF3EAFF))
        case .ask: return ("Start\nscan?", Look.leaf, Look.leafInk)
        case .askResume: return ("Resume\nscan?", Look.leaf, Look.leafInk)
        case _ where off: return ("Can't reach\nMac", Look.off, .white)
        case .stop: return ("Stop", Look.rust, .white)
        case .scanning: return ("Scanning", Look.gold, Look.goldInk)
        case .resume: return ("Resume", Look.gold, Look.goldInk)
        case .scan: return ("Scan", Look.gold, Look.goldInk)
        }
    }
}

/// Medium (2026-12-20, look only): everything in his order, one row per page, with a key to turn the pages.
struct MediumFace: View {
    var glance: Glance
    var keys: Keys
    var body: some View {
        let rh = floor(glance.size.height - 64 - 18 - 24 - 2), rows = glance.glimpse?.medium(scanning: glance.scanning) ?? []
        let at = glance.pager.at("medium", of: rows.count)
        if glance.glimpse != nil, rows.isEmpty, let iv = glance.booked?.0 {
            // Nothing waits: the interview fills it (2026-12-23).
            VStack(spacing: 6) {
                GlanceTop(glance: glance, height: 40, scan: keys.scan(40), plate: false)
                BookedMedium(iv: iv, logo: glance.logo(iv), now: glance.at)
            }
            .padding(.top, 16).padding(.horizontal, 16).padding(.bottom, 18)
            .foregroundColor(Look.cream).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else if rows.isEmpty {
            // Nothing booked, nothing waiting (2026-12-23): the forest, the weather big at the bottom, only the Scan key.
            VStack(spacing: 0) {
                GlanceTop(glance: glance, height: 40, scan: keys.scan(40), plate: false, weather: false).padding(.top, 16).padding(.horizontal, 16)
                Spacer(minLength: 0)
                if let s = glance.state { BigWeather(weather: s.weather, time: s.timeOfDay, sky: 3, temp: 34).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.bottom, 12) }
            }
            .foregroundColor(Look.cream).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
        VStack(spacing: 0) {
            GlanceTop(glance: glance, height: 40, scan: keys.scan(40)).padding(.top, 16).padding(.horizontal, 16)
            VStack(spacing: 2) {
                if let g = glance.glimpse {
                    MediumRow(row: rows[at], g: g, h: rh, glance: glance)
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        if rows.count > 1 { keys.page(rows.count, PageKeyFace(at: at, of: rows.count)) }
                    }
                    .frame(height: 24, alignment: .top)
                }
            }
            .padding(.top, 8).padding(.horizontal, 16).padding(.bottom, 18)
        }
        .foregroundColor(Look.cream).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}

struct MediumRow: View {
    var row: Glimpse.Row
    var g: Glimpse
    var h: CGFloat
    var glance: Glance
    var body: some View {
        switch row {
        case .trail: TrailRow(scan: glance.state?.scan ?? g.scan, h: h, now: glance.at, logos: glance.logos)
        case .work:
            if let w = g.working { OnItRow(work: w.0, more: w.more, h: h, now: glance.at, logos: glance.logos) }
        case .need(let x): NeedRow(x: x, h: h, logos: glance.logos)
        case .failed(let p): MakingLine(p: p, h: h, now: glance.at, logos: glance.logos)
        case .job(let j): FreshRow(job: j, h: h)
        }
    }
}

/// Large (2026-12-20): the same sections as the app, packed into pages. A row opens that thing; only the keys act here.
struct LargeFace: View {
    var glance: Glance
    var keys: Keys
    var body: some View {
        let look = glance.largeLook
        VStack(spacing: 0) {
            switch look {
            case .rows(let pages):
                GlanceTop(glance: glance, height: 44, scan: keys.scan(44)).padding(.top, 16).padding(.horizontal, 16)
                LargePage(glance: glance, keys: keys, pages: pages).padding(.top, 4)
            case .weather:
                // Nothing at all (2026-12-23): the forest shows through, the weather big at the bottom.
                GlanceTop(glance: glance, height: 44, scan: keys.scan(44), plate: false, weather: false).padding(.top, 16).padding(.horizontal, 16)
                Spacer(minLength: 0)
                if let s = glance.state { BigWeather(weather: s.weather, time: s.timeOfDay).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.bottom, 16) }
            case .booked(let iv):
                GlanceTop(glance: glance, height: 44, scan: keys.scan(44), plate: false).padding(.top, 16).padding(.horizontal, 16)
                BookedLarge(iv: iv, logo: glance.logo(iv), now: glance.at)
                    .padding(.top, Booked.gap).padding(.horizontal, 16)
                Spacer(minLength: 16)   // the card ends after its prep; the forest shows under it
            case .mixed(let iv, let later, let pages):
                GlanceTop(glance: glance, height: 44, scan: keys.scan(44), plate: false).padding(.top, 16).padding(.horizontal, 16)
                VStack(spacing: Booked.gap) {
                    BookedCompact(iv: iv, logo: glance.logo(iv), now: glance.at)
                    ForEach(Array(later.enumerated()), id: \.offset) { _, l in LaterRow(iv: l, logo: glance.logo(l), now: glance.at) }
                }
                .padding(.top, Booked.gap).padding(.horizontal, 16)
                if !pages.isEmpty { LargePage(glance: glance, keys: keys, pages: pages).padding(.top, Booked.gap) } else { Spacer(minLength: 0) }
            }
        }
        .foregroundColor(Look.cream).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// One page of large's sections, with the page key on its first section.
struct LargePage: View {
    var glance: Glance
    var keys: Keys
    var pages: [[Glimpse.Block]]
    var body: some View {
        let at = glance.pager.at("large", of: pages.count), page = pages.isEmpty ? [] : pages[at], first = page.firstIndex { $0.isSection }
        VStack(alignment: .leading, spacing: Glimpse.gap) {
            if let g = glance.glimpse {
                ForEach(page.indices, id: \.self) { i in
                    LargeBlock(block: page[i], g: g, glance: glance, keys: keys,
                               more: i == first && pages.count > 1 ? keys.page(pages.count, PageKeyFace(at: at, of: pages.count)) : nil)
                }
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct LargeBlock: View {
    var block: Glimpse.Block
    var g: Glimpse
    var glance: Glance
    var keys: Keys
    var more: AnyView?
    var body: some View {
        let h = CGFloat(block.h), logos = glance.logos
        switch block.piece {
        case .section(let words, let count, let scan):
            HStack(spacing: 6) {
                HeadTag(words: words, count: count)
                if scan, let s = glance.state?.scan { StepMini(scan: s, logos: logos) }
                Spacer(minLength: 0)
                if let more { more }
            }
            .frame(height: h, alignment: .top)
        case .group(let x, let count):
            let pick = (x.card.pick ?? 0) == 0 ? 2 : x.card.pick ?? 2
            HStack(spacing: 6) {
                Text(x.title).font(Old.font(13, .bold)).foregroundColor(Look.cream).fixedSize()
                Text(count < 2 ? "1 to add" : pick < 2 ? "pick 1" : "pick 1 or 2").font(Old.font(13)).foregroundColor(Look.lilac).fixedSize()
            }
            .padding(.leading, 4).frame(maxWidth: .infinity, alignment: .leading).frame(height: h)
        case .need(let x, let plain): NeedRow(x: x, h: h, plain: plain, logos: logos)
        case .invite(let x): InviteLine(x: x, g: g, keys: keys, logos: logos)
        case .person(let x, let p): PeopleLine(x: x, p: p, g: g, keys: keys, logos: logos)
        case .slip(let x, let sub, let bad, let dark):
            Opens(place: .card(x.id)) {
                Bubble(h: h, fill: dark ? Look.plate : Look.parchment) {
                    Mark(logo: x.logo.flatMap { logos[$0] }, dark: dark)
                    VStack(alignment: .leading, spacing: 1) {
                        Words1(text: x.title, weight: .semibold, ink: dark ? Look.cream : Look.ink)
                        Text(sub).font(Old.font(13, bad ? .bold : .regular)).lineSpacing(0)
                            .foregroundColor(bad ? Look.rust : dark ? (sub == "Applying" ? Old.coral : Look.lilac) : Look.brown)
                            .lineLimit(h > CGFloat(Glimpse.rowH) ? 2 : 1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        case .prep(let p): MakingLine(p: p, h: h, dark: true, now: glance.at, logos: logos)
        case .job(let j): JobLine(job: j, g: g, keys: keys, logos: logos)
        case .empty(let words, let icon): EmptyRow(h: h, icon: icon == "binoculars" ? .binoculars : .check, words: words)
        }
    }
}

/// A new job: its logo with the board's badge, the role, pay, place and age, then Make resume and Skip.
/// A tapped one stays where it is, lit, until the Mac has it.
struct JobLine: View {
    var job: Glimpse.JobRow
    var g: Glimpse
    var keys: Keys
    var logos: [String: Data]
    var body: some View {
        let h = CGFloat(Glimpse.jobH), d = g.did(job), lit = d == "skip" ? "Skipped" : d == "apply" ? "Getting it ready" : nil
        HStack(spacing: 8) {
            Opens(place: .job(job.id)) {
                Bubble(h: h, fill: d.map(Old.lit) ?? Look.parchment) {
                    ZStack(alignment: .bottomTrailing) {
                        Group {
                            if let image = job.logo.flatMap({ logos[$0] }).flatMap(Image.init(data:)) {
                                image.resizable().scaledToFit().frame(width: 26, height: 26).background(Look.card).clipShape(RoundedRectangle(cornerRadius: 7))
                            } else { IconView(.company, size: 20).foregroundColor(Look.rust).frame(width: 26, height: 26) }
                        }
                        .frame(width: 30, height: 30, alignment: .topLeading)
                        if let badge = Glimpse.board(job.source).flatMap({ logos[$0] }).flatMap(Image.init(data:)) {
                            badge.resizable().scaledToFit().frame(width: 13, height: 13).background(Color.white).clipShape(RoundedRectangle(cornerRadius: 3))
                                .accessibilityLabel("Found on " + job.source)
                        }
                    }
                    .frame(width: 30, height: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Words1(text: job.company, weight: .semibold, ink: Look.ink)
                        if let lit { Words1(text: lit, weight: .bold, ink: Look.goldInk) } else if !job.role.isEmpty { Words1(text: Short.role(job.role, 16), ink: Look.brown) }
                        Meta(job: job, room: 14)
                    }
                }
            }
            if let d, let lit { DoneSlot(h: h, words: lit, what: d) } else {
                keys.act(Today.Act(kind: .resume, tap: .apply(job.job)), RowKeyFace(kind: .resume, h: h, label: "Make a resume for " + job.company))
                keys.act(Today.Act(kind: .skip, tap: .skip(job.job)), RowKeyFace(kind: .skip, h: h, label: "Skip " + job.company))
            }
        }
        .frame(height: h)
    }
}

/// One person at a company, with Add and Pass. A tapped one waits lit until the Mac has it.
struct PeopleLine: View {
    var x: Glimpse.Need
    var p: Glimpse.Person
    var g: Glimpse
    var keys: Keys
    var logos: [String: Data]
    var body: some View {
        let h = CGFloat(Glimpse.rowH), nope = g.tapped("no", x.id, person: p.n), wait = nope || p.isBusy || g.tapped("add", x.id, person: p.n)
        HStack(spacing: 8) {
            Opens(place: .card(x.id)) {
                Bubble(h: h, fill: wait ? Old.lit(nope ? "no" : "add") : Look.parchment) {
                    Mark(logo: x.logo.flatMap { logos[$0] })
                    VStack(alignment: .leading, spacing: 1) {
                        Words1(text: p.name, weight: .semibold, ink: Look.ink)
                        Words1(text: nope ? "Not them" : wait ? "Adding" : Short.part(p.role), weight: wait ? .bold : .regular, ink: wait ? Look.goldInk : Look.brown)
                    }
                }
            }
            if wait { DoneSlot(h: h, words: (nope ? "Passed on " : "Adding ") + p.name, what: nope ? "no" : "add") } else {
                if let add = Tap.person(x.card, p.n, add: true) { keys.act(Today.Act(kind: .add, tap: add), RowKeyFace(kind: .add, h: h, label: "Add " + p.name + ", " + x.title)) }
                if let no = Tap.person(x.card, p.n, add: false) { keys.act(Today.Act(kind: .pass, tap: no), RowKeyFace(kind: .pass, h: h, label: "Pass on " + p.name + ", " + x.title)) }
            }
        }
        .frame(height: h)
    }
}

/// Someone who wants to connect, with Accept and Pass.
struct InviteLine: View {
    var x: Glimpse.Need
    var g: Glimpse
    var keys: Keys
    var logos: [String: Data]
    var body: some View {
        let h = CGFloat(Glimpse.rowH), nope = g.tapped("pass", x.id), wait = nope || g.tapped("accept", x.id) || (!x.sendState.isEmpty && x.sendState != "failed")
        HStack(spacing: 8) {
            Opens(place: .card(x.id)) {
                Bubble(h: h, fill: wait ? Old.lit(nope ? "pass" : "accept") : Look.parchment) {
                    Mark(logo: x.logo.flatMap { logos[$0] })
                    VStack(alignment: .leading, spacing: 1) {
                        Words1(text: x.who, weight: .semibold, ink: Look.ink)
                        Words1(text: nope ? "Passed" : wait ? "Accepting" : "Invite · " + (x.card.coName ?? x.line), weight: wait ? .bold : .regular, ink: wait ? Look.goldInk : Look.brown)
                    }
                }
            }
            if wait { DoneSlot(h: h, words: (nope ? "Passed on " : "Accepting ") + x.who, what: nope ? "pass" : "accept") } else {
                if let yes = Tap.invite(x.card, accept: true) { keys.act(Today.Act(kind: .accept, tap: yes), RowKeyFace(kind: .accept, h: h, label: "Accept " + x.who)) }
                if let no = Tap.invite(x.card, accept: false) { keys.act(Today.Act(kind: .pass, tap: no), RowKeyFace(kind: .pass, h: h, label: "Pass on " + x.who)) }
            }
        }
        .frame(height: h)
    }
}

/// Small: a flip key between Needs you and New jobs, one card per page, the interview first.
struct SmallFace: View {
    var glance: Glance
    var keys: Keys
    var body: some View {
        let g = glance.glimpse, iv = glance.state?.interview(now: glance.at), new = glance.pager.new["small"] ?? false
        let list = g?.small(new: new, interview: iv != nil) ?? [], at = glance.pager.at("small", of: list.count), rh = glance.size.height - 64
        let word = new ? "New \(g?.fresh.count ?? 0)" : "Needs \((g?.needs.count ?? 0) + (iv == nil ? 0 : 1))"
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                keys.flip(FlipKeyFace(word: word))
                Spacer(minLength: 0)
                if list.count > 1 { keys.page(list.count, PageKeyFace(at: at, of: list.count, width: max(40, min(56, glance.size.width - 32 - 78 - 4)))) }
            }
            .frame(height: 32)
            if list.isEmpty {
                SmallCard(h: rh) {
                    IconView(g == nil || new ? .binoculars : .check, size: 20).foregroundColor(Look.rust)
                    Text(g == nil ? "Opening" : new ? "No new jobs" : "All clear").font(Old.font(15, .semibold)).foregroundColor(Look.ink).padding(.top, 6)
                }
            } else { SmallSlip(slip: list[at], iv: iv, h: rh, now: glance.at) }
        }
        .padding(16).foregroundColor(Look.cream).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct SmallCard<Content: View>: View {
    var h: CGFloat
    var fill = Look.parchment
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 2) { content; Spacer(minLength: 0) }
            .padding(.vertical, 6).padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading).frame(height: h, alignment: .top)
            .background(ContainerRelativeShape().fill(fill))
    }
}

struct SmallSlip: View {
    var slip: Glimpse.Slip
    var iv: Interview?
    var h: CGFloat
    var now: Date
    var body: some View {
        switch slip {
        case .interview:
            if let iv {
                let days = Words.days(from: now, to: iv.at)
                SmallCard(h: h, fill: Look.plate) {
                    name(iv.join, iv.company, Look.cream, .bold)
                    Group {
                        if iv.at <= now { Text("NOW") } else if days > 0 { Text("\(days) " + (days == 1 ? "DAY" : "DAYS")) } else { Text(timerInterval: now...iv.at, countsDown: true) }
                    }
                    .font(.system(size: 15, weight: .bold, design: .monospaced)).foregroundColor(Look.gold).lineLimit(1)
                    Words1(text: InterviewPlate.when(iv, now: now, short: false), ink: Look.lilac)
                }
            }
        case .need(let x):
            SmallCard(h: h) {
                name(Place.card(x.id).url, x.head, Look.ink)
                Words1(text: x.line, ink: Look.brown, lines: 4)
            }
        case .prep(let p):
            SmallCard(h: h) {
                name(Place.today.url, p.title, Look.ink)
                Words1(text: p.step == .making ? p.doing : p.step == .failed ? "Couldn't do it" : "In line", weight: .bold, ink: p.step == .failed ? Look.rust : Look.brown, lines: 2)
                if p.step == .making { Bar(from: begun(p.started, now), typical: p.typical, tint: Look.plum) }
            }
        case .job(let j):
            SmallCard(h: h) {
                name(Place.job(j.id).url, j.company, Look.ink)
                Words1(text: j.pay.isEmpty ? "Pay not listed" : j.pay, weight: .bold, ink: Look.rust)
                Words1(text: j.place, ink: Look.brown)
            }
        }
    }
    /// Only the name line opens it, so the slip is not one big button.
    @ViewBuilder private func name(_ url: URL?, _ words: String, _ ink: Color, _ weight: Font.Weight = .semibold) -> some View {
        let line = Text(words).font(Old.font(15, weight)).foregroundColor(ink).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading).frame(height: 32)
        if let url { Link(destination: url) { line } } else { line }
    }
}

extension Glance {
    /// The pictures the page on show needs, logos first. Only these are fetched.
    func pictures(_ size: String) -> [String] {
        guard let g = glimpse else { return [] }
        switch size {
        case "medium":
            let rows = g.medium(scanning: scanning)
            if rows.isEmpty { return booked.flatMap { logoName($0.0) }.map { [$0] } ?? [] }
            return g.pictures(rows[pager.at(size, of: rows.count)])
        case "large":
            func page(_ pages: [[Glimpse.Block]]) -> [String] { pages.isEmpty ? [] : pages[pager.at(size, of: pages.count)].flatMap { g.pictures($0) } }
            switch largeLook {
            case .rows(let pages): return page(pages)
            case .weather: return []
            case .booked(let iv): return [logoName(iv)].compactMap { $0 }
            case .mixed(let iv, let later, let pages): return ([iv] + later).compactMap(logoName) + page(pages)
            }
        default: return []
        }
    }
}

/// The forest in its wood frame, by the time of day.
struct WideForest: View {
    var time: TimeOfDay
    var tall = false
    var square = false          // small: the tall one, cut to fit
    var body: some View {
        #if os(iOS)
        if square, let i = UIImage(named: "tall-\(time.rawValue).jpg") { Image(uiImage: i).resizable().scaledToFill() }
        else if let i = UIImage(named: tall ? "tall-\(time.rawValue).jpg" : "wide-\(time.rawValue).png") { Image(uiImage: i).resizable() } else { Look.night }
        #else
        Look.night
        #endif
    }
}
