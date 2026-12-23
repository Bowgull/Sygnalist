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
}

/// The top strip, as the Claude widget had it: the temperature, the interview plate only when one is booked, the Scan key.
struct GlanceTop<Scan: View>: View {
    var glance: Glance
    var height: CGFloat
    var scan: Scan
    var body: some View {
        HStack(spacing: 6) {
            if let s = glance.state, let t = s.weather.tempC {
                HStack(spacing: 4) {
                    PixelArt(pixels: Art.sky(s.weather.kind ?? "cloud", dark: s.timeOfDay == .night || s.timeOfDay == .dusk), scale: 1.5)
                    Text("\(Int(t.rounded()))°").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundColor(Look.cream).fixedSize()
                }
                .frame(width: 66, height: height).background(KeyFace(fill: Look.plate, lip: 2))
            }
            if let iv = glance.state?.interview(now: glance.at) {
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
        let cal = Calendar.current, days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: iv.at)).day ?? 0
        let time = Words.clock(iv.at).replacingOccurrences(of: ":00", with: "").replacingOccurrences(of: " AM", with: "am").replacingOccurrences(of: " PM", with: "pm")
        let day = days > 0 ? iv.at.formatted(.dateTime.weekday(.abbreviated)) + " " : ""
        VStack(alignment: .leading, spacing: 3) {
            Text(iv.company).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(Look.cream).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 5) {
                Text(day + time).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundColor(Look.lilac).lineLimit(1).minimumScaleFactor(0.7)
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

/// The Scan key: binoculars and a word, two taps for anything to happen.
struct ScanKeyFace: View {
    var glance: Glance
    var height: CGFloat
    var body: some View {
        let (word, fill, ink) = look
        HStack(spacing: 6) {
            if word.count <= 6, ink != .white { IconView(.binoculars, size: 17) }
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

/// One line of the feed. The row opens the app at that thing, the keys act right here.
struct GlanceRow<Keys: View>: View {
    var line: Today.Line
    var logo: Data?
    var lines = 1
    @ViewBuilder var keys: Keys
    var body: some View {
        HStack(spacing: 6) {
            Link(destination: line.place.url) {
                HStack(spacing: 8) {
                    ZStack {
                        Look.card
                        if let image = logo.flatMap(Image.init(data:)) { image.resizable().scaledToFit() } else { IconView(line.id == "interview" ? .video : .company, size: 18).foregroundColor(Look.rust) }
                    }
                    .frame(width: 30, height: 30).clipShape(RoundedRectangle(cornerRadius: 7))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(line.title).font(.system(size: 15, weight: .bold, design: .rounded)).lineLimit(1)
                        Text(line.line).font(.system(size: 13, design: .rounded)).foregroundColor(Look.brown).lineLimit(lines).minimumScaleFactor(0.85)
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }
                .foregroundColor(Look.ink).padding(.horizontal, 8).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment)).accessibilityElement(children: .combine)
            }
            keys
        }
    }
}

/// Medium: the top of the feed, to look at. Its one key is Scan.
struct MediumFace<Key: View>: View {
    var glance: Glance
    @ViewBuilder var scan: Key
    var body: some View {
        let s = glance.state, lines = (s.map { $0.today(now: glance.at).feed(now: glance.at) } ?? []).filter { $0.id != "interview" }
        VStack(alignment: .leading, spacing: 6) {
            GlanceTop(glance: glance, height: 40, scan: scan)
            if lines.isEmpty { AllClear(shown: s != nil) } else {
                ForEach(lines.prefix(2)) { l in GlanceRow(line: l, logo: l.logo.flatMap { glance.logos[$0] }) { EmptyView() }.frame(maxHeight: 46) }
                if lines.count == 1 { Spacer(minLength: 0) }
            }
        }
        .foregroundColor(Look.cream).padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// Large: the same list, further down, with a key for whatever one tap can settle.
struct LargeFace<Scan: View, Key: View>: View {
    static var rows: Int { 5 }
    var glance: Glance
    @ViewBuilder var scan: Scan
    @ViewBuilder var key: (Today.Act) -> Key
    var body: some View {
        let s = glance.state, all = (s.map { $0.today(now: glance.at).feed(now: glance.at, acting: true) } ?? []).filter { $0.id != "interview" }, lines = all.prefix(Self.rows)
        VStack(alignment: .leading, spacing: 7) {
            GlanceTop(glance: glance, height: 44, scan: scan)
            if lines.isEmpty { AllClear(shown: s != nil) } else {
                ForEach(lines) { l in
                    GlanceRow(line: l, logo: l.logo.flatMap { glance.logos[$0] }, lines: 2) { ForEach(l.acts, id: \.tap.mark) { key($0) } }.frame(maxHeight: 54)
                }
                if all.count > lines.count { Text("\(all.count - lines.count) more").font(.system(size: 13, weight: .bold, design: .rounded)).shadow(color: .black, radius: 2).frame(maxWidth: .infinity) }
                Spacer(minLength: 0)
            }
        }
        .foregroundColor(Look.cream).padding(.horizontal, 16).padding(.top, 15).padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct AllClear: View {
    var shown: Bool
    var body: some View { Text(shown ? "You're clear." : "").font(.system(size: 22, weight: .heavy, design: .rounded)).shadow(color: .black, radius: 3).frame(maxWidth: .infinity, maxHeight: .infinity) }
}

/// A small key: an icon over its word. Warm goes, cool passes.
struct ActFace: View {
    var act: Today.Act
    var body: some View {
        let no = act.isNo, gold = act.kind == .apply, paper = act.kind == .resume
        VStack(spacing: 1) {
            IconView(icon, size: 17)
            Text(act.word).font(.system(size: 12, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundColor(no ? Look.cream : gold ? Look.goldInk : paper ? Look.ink : Color(hex: 0x0E3A1C)).padding(.horizontal, 3).padding(.bottom, 3).frame(width: 54).frame(maxHeight: .infinity)
        .background(KeyFace(fill: no ? Look.no : gold ? Look.gold : paper ? Color(hex: 0xFFFBF0) : Color(hex: 0xA9D6B4), lip: 4))
    }
    private var icon: Icon {
        switch act.kind {
        case .open: return .mail
        case .approve, .apply: return .send
        case .add: return .plus
        case .accept: return .check
        case .resume: return .file
        case .pass, .skip: return .x
        }
    }
}

/// The forest in its wood frame, by the time of day.
struct WideForest: View {
    var time: TimeOfDay
    var tall = false
    var body: some View {
        #if os(iOS)
        if let i = UIImage(named: tall ? "tall-\(time.rawValue).jpg" : "wide-\(time.rawValue).png") { Image(uiImage: i).resizable() } else { Look.night }
        #else
        Look.night
        #endif
    }
}
