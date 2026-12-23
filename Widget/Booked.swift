import SwiftUI
import SygnalistCore

/// The booked interview, big, for when nothing else waits on him (2026-12-23 mockup, pictures 1, 3, 4, 5, 6).
enum Booked {
    /// The day and time on paper: a darker lilac than the strip's, so it reads on parchment.
    static let ink = Color(hex: 0x5B4F8A)
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .rounded) }
    static func clock(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .monospaced) }
    /// The compact card on top of the large one, with and without its last line.
    static func compactH(_ iv: Interview) -> CGFloat { compactLine(iv) == nil ? 64 : 86 }
    static let laterH: CGFloat = 46, gap: CGFloat = 7
    /// "With Sam · Lead with: 110 schools"
    static func compactLine(_ iv: Interview) -> String? {
        let l = [iv.who.map { "With " + $0 }, iv.lead.map { "Lead with: " + $0 }].compactMap { $0 }
        return l.isEmpty ? nil : l.joined(separator: " · ")
    }
    /// The card's name line: "Northwind", or "Northwind · today" on the day.
    static func title(_ iv: Interview, now: Date) -> String { iv.company + (iv.isToday(now: now) ? " · today" : "") }
}

/// The company's logo on its own paper, or the video icon when there is none.
struct BookedLogo: View {
    var logo: Data?
    var side: CGFloat
    var body: some View {
        ZStack {
            Look.card
            if let image = logo.flatMap(Image.init(data:)) { image.resizable().scaledToFit().padding(side * 0.07) }
            else { IconView(.video, size: side * 0.5).foregroundColor(Look.rust) }
        }
        .frame(width: side, height: side).clipShape(RoundedRectangle(cornerRadius: 7))
    }
}

/// How long until it: the days (over DAYS when stacked), a live clock on the day, NOW once it has begun.
struct TimeLeftFace: View {
    var at: Date
    var now: Date
    var days: CGFloat           // the days number
    var clock: CGFloat          // the live clock and NOW
    var stacked = true
    var body: some View {
        Group {
            switch TimeLeft.to(at, now: now) {
            case .days(let d) where stacked:
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(d)").font(Booked.clock(days))
                    Text(TimeLeft.unit(d)).font(Booked.clock(13))
                }
            case .days(let d): Text("\(d) " + TimeLeft.unit(d)).font(Booked.clock(days))
            case .live(let at): Text(timerInterval: now...at, countsDown: true).font(Booked.clock(clock)).multilineTextAlignment(.trailing)
            case .now: Text("NOW").font(Booked.clock(clock))
            }
        }
        .foregroundColor(Look.rust).lineLimit(1).fixedSize()
    }
}

/// Medium with nothing waiting: the interview fills the space under the strip. A tap opens its company, prep and all.
struct BookedMedium: View {
    var iv: Interview
    var logo: Data?
    var now: Date
    var body: some View {
        let today = iv.isToday(now: now)
        Link(destination: Place.company(Company.key(iv.company)).url) {
            HStack(spacing: 10) {
                BookedLogo(logo: logo, side: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Booked.title(iv, now: now)).font(Booked.font(17, .heavy)).foregroundColor(Look.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(today ? iv.time() + (iv.who.map { " · " + $0 } ?? "") : iv.dayAndTime())
                        .font(Booked.font(13, .semibold)).foregroundColor(Booked.ink).lineLimit(today ? 2 : 1).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    // On the day the story wraps instead of cutting off (the approved mockup, 2026-12-23).
                    if let third = today ? iv.lead.map({ "Lead with: " + $0 }) : iv.who.map({ "with " + $0 }) {
                        Text(third).font(Booked.font(13)).foregroundColor(Look.brown).lineLimit(today ? 2 : 1).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                TimeLeftFace(at: iv.at, now: now, days: 28, clock: 22)
            }
            .padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 12).fill(Look.parchment))
            .accessibilityElement(children: .combine)
        }
    }
}

/// Large with nothing waiting: the interview and its whole prep. Empty parts drop out.
struct BookedLarge: View {
    var iv: Interview
    var logo: Data?
    var now: Date
    var body: some View {
        let with = [iv.who.map { "With " + $0 }, iv.about].compactMap { $0 }.joined(separator: " · ")
        Link(destination: Place.company(Company.key(iv.company)).url) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    BookedLogo(logo: logo, side: 44)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Booked.title(iv, now: now)).font(Booked.font(20, .heavy)).foregroundColor(Look.ink).lineLimit(1).minimumScaleFactor(0.7)
                        Text(iv.isToday(now: now) ? iv.time() : iv.dayAndTime()).font(Booked.font(13, .semibold)).foregroundColor(Booked.ink).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    TimeLeftFace(at: iv.at, now: now, days: 34, clock: 22)
                }
                if !with.isEmpty { Text(with).font(Booked.font(13)).foregroundColor(Look.brown).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
                if !iv.storyTitles.isEmpty {
                    Text("Your stories").font(Booked.font(13, .heavy)).foregroundColor(Look.ink).padding(.top, 4)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(iv.storyTitles.enumerated()), id: \.offset) { _, t in
                            Text("• " + t).font(Booked.font(13)).foregroundColor(Look.ink).lineLimit(1).padding(.vertical, 3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .overlay(alignment: .top) { Rectangle().fill(Color.black.opacity(0.067)).frame(height: 1) }
                        }
                    }
                }
                if let ask = iv.ask.first {
                    Text("Ask them").font(Booked.font(13, .heavy)).foregroundColor(Look.ink).padding(.top, 4)
                    Text(ask).font(Booked.font(13)).foregroundColor(Look.ink).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 12).padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .topLeading).clipped()
            .background(RoundedRectangle(cornerRadius: 12).fill(Look.parchment))
            .accessibilityElement(children: .combine)
        }
    }
}

/// Large with more going on: the soonest interview, small, on top of the rest.
struct BookedCompact: View {
    var iv: Interview
    var logo: Data?
    var now: Date
    var body: some View {
        Link(destination: Place.company(Company.key(iv.company)).url) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 10) {
                    BookedLogo(logo: logo, side: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Booked.title(iv, now: now)).font(Booked.font(17, .heavy)).foregroundColor(Look.ink).lineLimit(1)
                        Text(iv.isToday(now: now) ? iv.time() : iv.dayAndTime()).font(Booked.font(13, .semibold)).foregroundColor(Booked.ink).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    TimeLeftFace(at: iv.at, now: now, days: 22, clock: 22, stacked: false)
                }
                if let line = Booked.compactLine(iv) {
                    Text(line).font(Booked.font(13)).foregroundColor(Look.brown).lineLimit(1).minimumScaleFactor(0.85)
                }
            }
            .padding(.vertical, 10).padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading).frame(height: Booked.compactH(iv))
            .background(RoundedRectangle(cornerRadius: 12).fill(Look.parchment))
            .accessibilityElement(children: .combine)
        }
    }
}

/// An interview after the soonest, as a row: the company, its day and time, the days left.
struct LaterRow: View {
    var iv: Interview
    var logo: Data?
    var now: Date
    var body: some View {
        Link(destination: Place.company(Company.key(iv.company)).url) {
            HStack(spacing: 8) {
                BookedLogo(logo: logo, side: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text(iv.company).font(Booked.font(15, .bold)).foregroundColor(Look.ink).lineLimit(1)
                    Text("Interview " + iv.dayAndTime()).font(Booked.font(13)).foregroundColor(Look.brown).lineLimit(1).minimumScaleFactor(0.85)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                TimeLeftFace(at: iv.at, now: now, days: 13, clock: 13, stacked: false)
            }
            .padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: Booked.laterH)
            .background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment))
            .accessibilityElement(children: .combine)
        }
    }
}

/// Large with nothing at all: the forest, and the weather big in its corner. No weather, nothing.
/// Medium draws it smaller: sky at 3, temperature 34.
struct BigWeather: View {
    var weather: Weather
    var time: TimeOfDay
    var sky: CGFloat = 4
    var temp: CGFloat = 48
    var body: some View {
        if let t = weather.tempC {
            HStack(spacing: sky == 4 ? 14 : 10) {
                PixelArt(pixels: Art.sky(weather.kind ?? "cloud", dark: time == .night || time == .dusk), scale: sky)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(Int(t.rounded()))°").font(Booked.font(temp, .heavy))
                    if let w = weather.word { Text(w).font(Booked.font(15, .semibold)) }
                }
                .foregroundColor(Look.cream).shadow(color: .black, radius: 1.5, x: 0, y: 1)
            }
            .padding(.horizontal, 4).padding(.bottom, 6)
            .accessibilityElement(children: .ignore).accessibilityLabel("\(Int(t.rounded())) degrees" + (weather.word.map { ", " + $0 } ?? ""))
        }
    }
}

extension Glance {
    /// The soonest interview and the ones after it. The next one counts first; a later one takes over once it has gone.
    var booked: (Interview, [Interview])? {
        guard let s = state else { return nil }
        let later = s.laterInterviews(now: at)
        if let iv = s.interview(now: at) { return (iv, later) }
        return later.first.map { ($0, Array(later.dropFirst())) }
    }
    func logoName(_ iv: Interview) -> String? { state?.logo(of: iv.company, at: at) }
    func logo(_ iv: Interview) -> Data? { logoName(iv).flatMap { logos[$0] } }

    /// What large shows, worked out once for the face and for which pictures to fetch.
    enum LargeLook {
        case rows([[Glimpse.Block]])                                            // as it always was
        case weather                                                            // nothing at all
        case booked(Interview)                                                  // only the interview
        case mixed(Interview, later: [Interview], pages: [[Glimpse.Block]])     // the interview, then the rest
    }
    static let largeRoom: CGFloat = 64 + 16
    var largeLook: LargeLook {
        guard let g = glimpse else { return .rows([]) }
        let blocks = g.large(scanning: scanning), waiting = blocks.map(\.piece) != [.empty("All clear", icon: "check")] && !blocks.isEmpty
        let room = Double(size.height - Glance.largeRoom)
        guard let b = booked else { return waiting ? .rows(Glimpse.pages(blocks, room: room)) : .weather }
        let (iv, later) = b
        if !waiting && later.isEmpty { return .booked(iv) }
        // Room for the compact card, the later rows, and when something waits at least its first section and row.
        let avail = room - Double(Booked.compactH(iv) + Booked.gap) - Double(Booked.gap - 4)
        let first = Glimpse.sectionH + Glimpse.gap + Glimpse.rowH + Double(Booked.gap)
        let fit = max(0, Int((avail - (waiting ? first : 0) + Double(Booked.gap)) / Double(Booked.laterH + Booked.gap)))
        let shown = Array(later.prefix(fit))
        let rest = avail - Double(shown.count) * Double(Booked.laterH + Booked.gap)
        return .mixed(iv, later: shown, pages: waiting ? Glimpse.pages(blocks, room: max(Glimpse.rowH, rest)) : [])
    }
}
