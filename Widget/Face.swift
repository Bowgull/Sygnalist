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
    var trouble: String?        // a tap that didn't make it
}

/// The weather, when the Mac last spoke, and the key that asks it again.
struct GlanceTop<Again: View>: View {
    var glance: Glance
    var again: Again
    var body: some View {
        HStack(spacing: 8) {
            if let s = glance.state {
                HStack(spacing: 5) {
                    PixelArt(pixels: Art.sky(s.weather.kind ?? "cloud", dark: s.timeOfDay == .night || s.timeOfDay == .dusk), scale: 1.5)
                    if let t = s.weather.tempC { Text("\(Int(t.rounded()))°").font(.system(size: 15, weight: .bold, design: .rounded)) }
                }
                .padding(.horizontal, 9).padding(.bottom, 2).frame(height: 34).background(KeyFace(fill: Look.plate, lip: 3))
            }
            Text(heard).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(glance.reached && glance.trouble == nil ? Look.cream : Look.ember).lineLimit(2).minimumScaleFactor(0.8)
                .shadow(color: .black, radius: 2).shadow(color: .black.opacity(0.8), radius: 1)
                .frame(maxWidth: .infinity, alignment: .leading)
            again
        }
    }
    private var heard: String {
        guard glance.hasAddress else { return "No Mac address in this copy" }
        if let t = glance.trouble { return t }
        let ago = glance.heard.map { Words.minutes($0, now: glance.at).replacingOccurrences(of: " ", with: "\u{A0}") }
        return glance.reached ? "Mac, " + (ago ?? "just now") : "Can't reach Mac" + (ago.map { ". Last heard " + $0 } ?? "")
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

/// Medium: the top of the feed, to look at. The one key asks the Mac again.
struct MediumFace<Again: View>: View {
    var glance: Glance
    @ViewBuilder var again: Again
    var body: some View {
        let s = glance.state, lines = s.map { $0.today(now: glance.at).feed(now: glance.at) } ?? []
        VStack(alignment: .leading, spacing: 6) {
            GlanceTop(glance: glance, again: again)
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
struct LargeFace<Again: View, Key: View>: View {
    static var rows: Int { 5 }
    var glance: Glance
    @ViewBuilder var again: Again
    @ViewBuilder var key: (Today.Act) -> Key
    var body: some View {
        let s = glance.state, all = s.map { $0.today(now: glance.at).feed(now: glance.at, acting: true) } ?? [], lines = all.prefix(Self.rows)
        VStack(alignment: .leading, spacing: 7) {
            GlanceTop(glance: glance, again: again)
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
/// The face of the refresh key.
struct AgainFace: View {
    var body: some View { IconView(.again, size: 18).foregroundColor(Look.goldInk).padding(.bottom, 2).frame(width: 44, height: 34).background(KeyFace(fill: Look.gold, lip: 4)) }
}
