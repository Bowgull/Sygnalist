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
}

/// Medium: the top of the feed, to look at. The one key asks the Mac again.
struct MediumFace<Again: View>: View {
    var glance: Glance
    @ViewBuilder var again: Again
    var body: some View {
        let s = glance.state, lines = s.map { $0.today(now: glance.at).feed(now: glance.at) } ?? []
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if let s {
                    HStack(spacing: 5) {
                        PixelArt(pixels: Art.sky(s.weather.kind ?? "cloud", dark: s.timeOfDay == .night || s.timeOfDay == .dusk), scale: 1.5)
                        if let t = s.weather.tempC { Text("\(Int(t.rounded()))°").font(.system(size: 15, weight: .bold, design: .rounded)) }
                    }
                    .padding(.horizontal, 9).padding(.bottom, 2).frame(height: 34).background(KeyFace(fill: Look.plate, lip: 3))
                }
                Text(heard).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(glance.reached ? Look.cream : Look.ember).lineLimit(2).minimumScaleFactor(0.8)
                    .shadow(color: .black, radius: 2).shadow(color: .black.opacity(0.8), radius: 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                again
            }
            if lines.isEmpty { note(s == nil ? "" : "You're clear.") } else {
                ForEach(lines.prefix(2)) { row($0) }
                if lines.count == 1 { Spacer(minLength: 0) }
            }
        }
        .foregroundColor(Look.cream).padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var heard: String {
        guard glance.hasAddress else { return "No Mac address in this copy" }
        let ago = glance.heard.map { Words.minutes($0, now: glance.at).replacingOccurrences(of: " ", with: "\u{A0}") }
        return glance.reached ? "Mac, " + (ago ?? "just now") : "Can't reach Mac" + (ago.map { ". Last heard " + $0 } ?? "")
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 22, weight: .heavy, design: .rounded)).shadow(color: .black, radius: 3).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func row(_ l: Today.Line) -> some View {
        HStack(spacing: 8) {
            ZStack {
                Look.card
                if let image = l.logo.flatMap({ glance.logos[$0] }).flatMap(Image.init(data:)) { image.resizable().scaledToFit() } else { IconView(l.id == "interview" ? .video : .company, size: 18).foregroundColor(Look.rust) }
            }
            .frame(width: 30, height: 30).clipShape(RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 0) {
                Text(l.title).font(.system(size: 15, weight: .bold, design: .rounded))
                Text(l.line).font(.system(size: 13, design: .rounded)).foregroundColor(Look.brown)
            }
            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundColor(Look.ink).padding(.horizontal, 8).frame(maxWidth: .infinity, maxHeight: 46)
        .background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment)).accessibilityElement(children: .combine)
    }
}

/// The forest in its wood frame, by the time of day.
struct WideForest: View {
    var time: TimeOfDay
    var body: some View {
        #if os(iOS)
        if let i = UIImage(named: "wide-\(time.rawValue).png") { Image(uiImage: i).resizable() } else { Look.night }
        #else
        Look.night
        #endif
    }
}
/// The face of the refresh key.
struct AgainFace: View {
    var body: some View { IconView(.again, size: 18).foregroundColor(Look.goldInk).padding(.bottom, 2).frame(width: 44, height: 34).background(KeyFace(fill: Look.gold, lip: 4)) }
}
