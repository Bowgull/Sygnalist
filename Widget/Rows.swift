import SwiftUI
import SygnalistCore

/// The Claude widget's rows, piece by piece. Its colours that Look doesn't have live here.
enum Old {
    static let coral = Color(hex: 0xFF9A7A), blue = Color(hex: 0x1E5E8A), sorry = Color(hex: 0xFFB3A0)
    /// A tapped row, in its key's colour.
    static func lit(_ what: String) -> Color {
        switch what {
        case "apply": return Color(hex: 0xF6D77A)
        case "add", "accept": return Color(hex: 0xBFE6C8)
        default: return Color(hex: 0xD9CDB3)
        }
    }
    static func font(_ size: CGFloat = 13, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .rounded) }
}

/// What the widget's keys do. The widget makes them real buttons; the app's wall only draws their faces.
struct Keys {
    var scan: (CGFloat) -> AnyView
    var act: (Today.Act, RowKeyFace) -> AnyView = { AnyView($1) }
    var page: (Int, PageKeyFace) -> AnyView = { AnyView($1) }
    var flip: (FlipKeyFace) -> AnyView = { AnyView($0) }
}

/// One line of words, the Claude widget's way: never more than a line unless asked.
struct Words1: View {
    var text: String
    var size: CGFloat = 13
    var weight: Font.Weight = .regular
    var ink: Color
    var lines = 1
    var body: some View {
        Text(text).font(Old.font(size, weight)).foregroundColor(ink).lineLimit(lines).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A row: a paper slip the whole width of its room.
struct Bubble<Content: View>: View {
    var h: CGFloat
    var fill = Look.parchment
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 8) { content }
            .padding(.leading, 10).padding(.trailing, 8)
            .frame(maxWidth: .infinity, alignment: .leading).frame(height: h)
            .background(RoundedRectangle(cornerRadius: 10).fill(fill))
    }
}

/// A row that opens its thing in the app.
struct Opens<Content: View>: View {
    var place: Place?
    @ViewBuilder var content: Content
    var body: some View {
        if let place { Link(destination: place.url) { content } } else { content }
    }
}

/// The company's logo, or a diamond when there is none.
struct Mark: View {
    var logo: Data?
    var dark = false
    var body: some View {
        if let image = logo.flatMap(Image.init(data:)) {
            image.resizable().scaledToFit().frame(width: 22, height: 22).background(Look.card).clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            SVG(Icon.diamond.rawValue).fill(dark ? Look.lilac : Old.blue).frame(width: 17, height: 17).frame(width: 22)
        }
    }
}

/// What kind of thing a row is, on a small tag. People are green.
struct Chip: View {
    var kind: Card.Kind
    var body: some View {
        let (word, fill, ink, icon) = look
        HStack(spacing: 4) {
            if let icon { IconView(icon, size: 13) }
            Text(word).font(Old.font(13, .bold))
        }
        .foregroundColor(ink).padding(.horizontal, icon == nil ? 8 : 7).frame(height: 20)
        .background(RoundedRectangle(cornerRadius: 6).fill(fill)).fixedSize()
    }
    private var look: (String, Color, Color, Icon?) {
        switch kind {
        case .resume: return ("Resume", Color(hex: 0xFF8040), Color(hex: 0x2E1200), nil)
        case .prep: return ("Prep", Look.gold, Look.goldInk, nil)
        case .people: return ("People", Color(hex: 0xC4F2FF), Color(hex: 0x0F2A3A), nil)
        case .followup: return ("Follow up", Color(hex: 0xCFE2FF), Color(hex: 0x13233A), nil)
        case .reply: return ("Reply", Color(hex: 0xFF8040), Color(hex: 0x2E1200), nil)
        case .accepted: return ("Said yes", Color(hex: 0xBFE6C8), Look.leafInk, .handshake)
        case .invite: return ("Invite", Color(hex: 0xBFE6C8), Look.leafInk, .wave)
        case .other: return ("To do", Color(hex: 0xCFE2FF), Color(hex: 0x13233A), nil)
        }
    }
}

/// A clock counting up from when it started.
struct Since: View {
    var from: Date
    var ink: Color
    var body: some View {
        Text(timerInterval: from...from.addingTimeInterval(3 * 3600), countsDown: false)
            .font(Old.font(13, .bold)).monospacedDigit().foregroundColor(ink).fixedSize()
    }
}

/// A bar aimed at how long the last one took. Only the clock and the bar move between redraws.
struct Bar: View {
    var from: Date
    var typical: TimeInterval
    var tint: Color
    var body: some View {
        ProgressView(timerInterval: from...from.addingTimeInterval(max(1, typical)), countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
            .progressViewStyle(.linear).tint(tint).frame(maxWidth: .infinity)
    }
}

/// When it began, or now when the Mac's time is over an hour old.
func begun(_ at: Date?, _ now: Date) -> Date { at.map { $0 > now - 3600 ? $0 : now } ?? now }

/// Pay in rust, then place and age, all on one line.
struct Meta: View {
    var job: Glimpse.JobRow
    var room = 24
    var body: some View {
        let m = Short.meta(pay: job.pay, place: job.place, posted: job.posted, room: room)
        HStack(spacing: 0) {
            Text(m.pay).font(Old.font(13, .bold)).foregroundColor(Look.rust).minimumScaleFactor(0.7).layoutPriority(1)
            Text(m.rest).font(Old.font(13)).foregroundColor(Look.brown).minimumScaleFactor(0.7)
        }
        .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A board in the scan: its logo, or an icon for the ones with none.
struct StepMark: View {
    var name: String
    var side: CGFloat
    var logos: [String: Data]
    var body: some View {
        if let image = Glimpse.board(name).flatMap({ logos[$0] }).flatMap(Image.init(data:)) {
            image.resizable().scaledToFit().frame(width: side, height: side).background(Color.white).clipShape(RoundedRectangle(cornerRadius: 5))
        } else {
            IconView(name == "Job emails" ? .mail : name == "Company pages" ? .company : .binoculars, size: side - 4).foregroundColor(Old.blue).frame(width: side, height: side)
        }
    }
}

/// A key on a row, as the Claude widget had them: Make resume on paper, Add and Accept leaf green, Skip and Pass navy.
struct RowKeyFace: View {
    var kind: Today.Act.Kind
    var h: CGFloat
    var label: String
    var body: some View {
        let (icon, word, fill, ink) = look
        Group {
            if kind == .resume {
                VStack(spacing: 0) { Text("Make"); Text("resume") }.font(Old.font(13, .bold)).fixedSize()
            } else {
                VStack(spacing: 1) {
                    IconView(icon, size: 15)
                    Text(word).font(Old.font(13, .bold)).lineLimit(1).minimumScaleFactor(0.85).fixedSize()
                }
            }
        }
        .foregroundColor(ink).padding(.bottom, 2)
        .frame(width: kind == .resume ? 64 : 52, height: h).background(KeyFace(fill: fill, lip: 4))
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
    private var look: (Icon, String, Color, Color) {
        switch kind {
        case .add: return (.personAdd, "Add", Look.leaf, Look.leafInk)
        case .accept: return (.personYes, "Accept", Look.leaf, Look.leafInk)
        case .skip: return (.x, "Skip", Look.plate, Look.lilac)
        case .pass: return (.personNo, "Pass", Look.plate, Look.lilac)
        default: return (.file, "Resume", Look.paper, Look.ink)
        }
    }
}

/// Where a row's two keys were once tapped: one plate the width of both, so nothing moves.
struct DoneSlot: View {
    var h: CGFloat
    var words: String
    var what: String
    var body: some View {
        let no = ["skip", "no", "pass"].contains(what)
        IconView(no ? .minus : .check, size: 20)
            .foregroundColor(what == "add" || what == "accept" ? Look.leaf : what == "apply" ? Look.gold : Look.lilac)
            .frame(width: 112, height: h).background(RoundedRectangle(cornerRadius: 10).fill(Look.plate))
            .accessibilityElement(children: .ignore).accessibilityLabel(words)
    }
}

/// One key turns the page and comes back round after the last.
struct PageKeyFace: View {
    var at: Int
    var of: Int
    var width: CGFloat = 56
    var body: some View {
        HStack(spacing: 4) {
            Text("\(at + 1)/\(of)").font(Old.font(13, .bold)).monospacedDigit().foregroundColor(Look.cream).lineLimit(1).minimumScaleFactor(0.7)
            IconView(.next, size: 13).foregroundColor(Look.gold)
        }
        .padding(.bottom, 2).frame(width: width, height: 32).background(KeyFace(fill: Look.plate, lip: 4))
        .accessibilityElement(children: .ignore).accessibilityLabel("Next page, \(at + 1) of \(of)")
    }
}

/// Small's key: Needs you or New jobs, with how many.
struct FlipKeyFace: View {
    var word: String
    var body: some View {
        Text(word).font(Old.font(13, .bold)).foregroundColor(Look.cream).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 4).padding(.bottom, 2).frame(width: 78, height: 32).background(KeyFace(fill: Look.plate, lip: 4))
    }
}

/// A gold word on a small indigo tag, with its count.
struct HeadTag: View {
    var words: String
    var count: Int
    var body: some View {
        HStack(spacing: 6) {
            Text(words).foregroundColor(Look.gold)
            if count > 0 { Text("\(count)").foregroundColor(Look.lilac) }
        }
        .font(Old.font(13, .bold)).padding(.horizontal, 8).frame(height: 22)
        .background(RoundedRectangle(cornerRadius: 8).fill(Look.plate)).fixedSize()
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

/// The scan's board and how far along, beside New jobs.
struct StepMini: View {
    var scan: Scan
    var logos: [String: Data]
    var body: some View {
        HStack(spacing: 5) {
            if let step = scan.step { StepMark(name: step, side: 16, logos: logos) } else { IconView(.binoculars, size: 15).foregroundColor(Look.cream) }
            Text(scan.step == nil ? "Starting" : "\(max(1, scan.steps.count)) of \(scan.of)").font(Old.font(13, .bold)).monospacedDigit().foregroundColor(Look.lilac)
        }
        .padding(.horizontal, 7).frame(height: 22).background(RoundedRectangle(cornerRadius: 8).fill(Look.plate)).fixedSize()
        .accessibilityElement(children: .ignore).accessibilityLabel(scan.step.map { "Now on " + $0 } ?? "Starting the scan")
    }
}

/// A thing waiting on him: its logo, its name with what kind it is, and its line.
struct NeedRow: View {
    var x: Glimpse.Need
    var h: CGFloat
    var plain = false
    var logos: [String: Data]
    var body: some View {
        Opens(place: .card(x.id)) {
            Bubble(h: h) {
                Mark(logo: x.logo.flatMap { logos[$0] })
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(x.head).font(Old.font(13, .semibold)).foregroundColor(Look.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        if !plain { Chip(kind: x.kind) }
                    }
                    Words1(text: x.line, ink: Look.brown, lines: h >= 52 ? 2 : 1)
                }
            }
        }
    }
}

/// A job being made: its logo, what is being made with a clock, and a bar. The others wait In line.
struct MakingLine: View {
    var p: Glimpse.Prep
    var h: CGFloat
    var dark = false
    var now: Date
    var logos: [String: Data]
    var body: some View {
        let on = p.step == .making, failed = p.step == .failed, from = begun(p.started, now)
        Opens(place: .today) {
            Bubble(h: h, fill: dark ? Look.plate : on ? Look.parchment : Look.peek) {
                Mark(logo: p.logo.flatMap { logos[$0] }, dark: dark)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Words1(text: p.title, weight: .semibold, ink: dark ? Look.cream : Look.ink)
                        if on { Since(from: from, ink: dark ? Old.coral : Look.rust) }
                    }
                    Words1(text: on ? p.doing : failed ? "Couldn't do it" : "In line", weight: on ? .bold : .regular,
                           ink: dark ? (on ? Old.coral : failed ? Old.sorry : Look.lilac) : failed ? Look.rust : Look.brown)
                    if on { Bar(from: from, typical: p.typical, tint: dark ? Old.coral : Look.plum) }
                }
            }
        }
    }
}

/// Medium's row while the Mac works: the one thing it is on, and how many wait behind it.
struct OnItRow: View {
    var work: Glimpse.Work
    var more: Int
    var h: CGFloat
    var now: Date
    var logos: [String: Data]
    var body: some View {
        let from = begun(work.started, now), bar = work.on ? work.typical : nil
        Opens(place: .today) {
            Bubble(h: h) {
                Mark(logo: work.logo.flatMap { logos[$0] })
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Words1(text: work.title, weight: .semibold, ink: Look.ink)
                        if more > 0 { Text("\(more) more in line").font(Old.font(13, .semibold)).foregroundColor(Look.brown).fixedSize() }
                    }
                    HStack(spacing: 6) {
                        Words1(text: work.on ? work.doing : "Up next: " + work.doing.lowercased().replacingOccurrences(of: "linkedin", with: "LinkedIn"), weight: .bold, ink: Look.rust)
                        if bar != nil { Since(from: from, ink: Look.rust) }
                    }
                    if let bar { Bar(from: from, typical: bar, tint: Look.plum) }
                }
            }
        }
    }
}

/// Medium's row while it scans: the board it is on, what it kept, the boards in a row, and a bar.
struct TrailRow: View {
    var scan: Scan
    var h: CGFloat
    var now: Date
    var logos: [String: Data]
    var body: some View {
        let from = begun(scan.started, now), done = Set(scan.steps)
        Bubble(h: h) {
            if let step = scan.step {
                StepMark(name: step, side: 22, logos: logos).frame(width: 30, height: 30).background(RoundedRectangle(cornerRadius: 8).fill(Look.gold))
            } else { IconView(.binoculars, size: 17).foregroundColor(Look.rust).frame(width: 30) }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Words1(text: (scan.step ?? "Starting") + (scan.found > 0 ? " · \(scan.found) found" : ""), weight: .semibold, ink: Look.ink)
                    Since(from: from, ink: Look.rust)
                }
                ZStack {
                    if let art = logos[Glimpse.trailArt].flatMap(Image.init(data:)) { art.resizable().scaledToFit() }
                    HStack(spacing: 4) {
                        ForEach(Glimpse.steps, id: \.self) { b in
                            let here = b == scan.step, past = done.contains(b) && !here
                            ZStack {
                                if here {
                                    RoundedRectangle(cornerRadius: 5).strokeBorder(Look.gold, lineWidth: 2)
                                    if Glimpse.board(b) == nil { RoundedRectangle(cornerRadius: 4).fill(Look.gold).frame(width: 10, height: 10) }
                                } else if !past { Rectangle().fill(Look.parchment.opacity(0.7)) }
                            }
                            .frame(width: 16, height: 16)
                        }
                    }
                }
                .frame(width: 216, height: 16).accessibilityLabel("Boards")
                Bar(from: from, typical: scan.timed ? min(2400, max(180, scan.typical)) : 8 * 60, tint: Look.plum).accessibilityLabel("Scan under way")
            }
        }
    }
}

/// A new job on medium, to look at: the company, pay, place and age.
struct FreshRow: View {
    var job: Glimpse.JobRow
    var h: CGFloat
    var body: some View {
        Opens(place: .job(job.id)) {
            Bubble(h: h) {
                VStack(alignment: .leading, spacing: 2) {
                    Words1(text: job.company, weight: .semibold, ink: Look.ink)
                    Meta(job: job)
                }
            }
        }
    }
}

/// Nothing here: an icon and a word.
struct EmptyRow: View {
    var h: CGFloat
    var icon: Icon
    var words: String
    var body: some View {
        Bubble(h: h) {
            IconView(icon, size: 17).foregroundColor(Look.rust)
            Words1(text: words, weight: .semibold, ink: Look.ink)
        }
    }
}
