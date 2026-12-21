import SwiftUI
import SygnalistCore

/// A station board: little flaps with a split across the middle.
struct Flap: View {
    enum Size { case small, number, big }
    var text: String
    var size = Size.small
    @ScaledMetric(relativeTo: .title) private var grow: CGFloat = 1
    var body: some View {
        // Grows with his text, as far as the board still fits a phone.
        let g = size == .small ? 1 : min(grow, size == .big ? 1.25 : 1.6)
        let (w, h, f, gap): (CGFloat, CGFloat, CGFloat, CGFloat) = size == .small ? (13, 22, 15, 5) : size == .number ? (24, 32, 22, 8) : (28, 48, 34, 10)
        HStack(spacing: 2) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, ch in
                if ch == " " { Color.clear.frame(width: gap * g, height: h * g) } else {
                    Text(String(ch)).font(.system(size: f * g, weight: .bold, design: .monospaced)).foregroundColor(Color(hex: 0xFFD36B))
                        .frame(width: w * g, height: h * g)
                        .background(VStack(spacing: 0) {
                            Color(hex: 0x3A2110); Color(hex: 0x120803).frame(height: size == .small ? 1 : 2); Color(hex: 0x2F1A0B)
                        })
                        .clipShape(RoundedRectangle(cornerRadius: size == .small ? 2 : 4))
                }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(Words.spoken(text))
    }
}

/// A company's own mark. A building sits in its place until it is here, or when there is none.
struct Logo: View {
    var named: String?
    var size: CGFloat = 40
    @EnvironmentObject private var store: Store
    @State private var image: Image?
    var body: some View {
        ZStack {
            Look.card
            if let image { image.resizable().scaledToFit() } else { IconView(.company, size: size * 0.6).foregroundColor(Look.rust) }
        }
        .frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.24))
        .accessibilityHidden(true)
        .task(id: named) { image = store.pictureNow(named); if image == nil { image = await store.picture(named) } }
    }
}

struct Face: View {
    var name: String
    var said = false        // they said yes, or wrote
    private static let hues: [UInt32] = [0x7A4B8C, 0x2F6B62, 0x8A4A2C, 0x35588F, 0x7C5A17, 0x8A3550]
    var body: some View {
        Text(Words.initials(name)).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundColor(.white)
            .frame(width: 44, height: 44)
            .background(Circle().fill(Color(hex: Face.hues[name.unicodeScalars.reduce(0) { $0 + Int($1.value) } % Face.hues.count])))
            .overlay { if said { Circle().stroke(Look.leaf, lineWidth: 2).padding(-3) } }
            .padding(.horizontal, said ? 3 : 0)
            .accessibilityHidden(true)
    }
}

/// What someone said, or what he will say. An outline until it is sent.
struct Say: View {
    enum Who { case them, me, draft }
    var text: String
    var who: Who
    var small = false
    var body: some View {
        let shape = SayShape(mine: who != .them)
        Text(text).font(.rf(small ? 15 : 16)).textSelection(.enabled)
            .foregroundColor(who == .them ? Look.ink : who == .me ? Look.leafInk : Look.cream)
            .padding(.horizontal, 13).padding(.vertical, 9)
            .background { if who == .draft { shape.stroke(Look.leaf, lineWidth: 2) } else { shape.fill(who == .them ? Look.cream : Look.leaf) } }
            .frame(maxWidth: .infinity, alignment: who == .them ? .leading : .trailing)
            .padding(who == .them ? .trailing : .leading, small ? 0 : 34)
            .padding(.top, 10)
            .accessibilityLabel((who == .them ? "They wrote: " : who == .me ? "You wrote: " : "Not sent yet: ") + text)
    }
}
/// Round, with one corner tucked in towards whoever is talking.
struct SayShape: Shape {
    var mine: Bool
    func path(in r: CGRect) -> Path {
        let big = min(16, r.height / 2, r.width / 2), tuck: CGFloat = 4
        let bl = mine ? big : tuck, br = mine ? tuck : big
        var p = Path()
        p.move(to: CGPoint(x: r.minX + big, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: big)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: br)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: bl)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: big)
        p.closeSubpath()
        return p
    }
}

/// Where a job is: one light and a plain word. No box and no fill, because only keys look like keys.
struct TagView: View {
    var tag: Tag
    var onPaper = true
    var part: Double = 0
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var still

    private var icon: Icon? {
        switch tag {
        case .pc: return .computer
        case .site: return .out
        case .captcha: return .tick
        case .code: return .mail
        case .signin: return .key
        case .paused: return .pause
        case .before, .sent: return .check
        case .closed: return .x
        default: return nil
        }
    }
    private var ink: Color {
        switch tag {
        case .ready: return Color(hex: 0x0A5A6B)
        case .pc, .captcha, .code, .signin: return Color(hex: 0x25304F)
        case .site: return Color(hex: 0x4B4F6B)
        case .stop: return onPaper ? Color(hex: 0xA3211B) : Color(hex: 0xFF9AA2)
        case .make, .go: return Color(hex: 0xFFC2B3)
        case .line: return Look.lilac
        case .sent: return Look.cream
        case .check, .paused, .before, .closed: return onPaper ? Color(hex: 0x5E4320) : Look.cream
        }
    }

    var body: some View {
        HStack(spacing: 7) { light; Text(tag.word).font(.rf(16, .heavy)).fixedSize() }
            .foregroundColor(ink)
            .overlay(alignment: .bottom) {
                if tag == .make {
                    GeometryReader { g in
                        ZStack(alignment: .leading) { Color(hex: 0x3A3868); Color(hex: 0xFF8268).frame(width: g.size.width * part) }
                    }
                    .frame(height: 4).clipShape(Capsule()).offset(y: 8)
                }
            }
    }

    @ViewBuilder private var light: some View {
        if let icon { IconView(icon, size: 22) } else {
            switch tag {
            case .ready:
                Circle().fill(Color(hex: 0x0E7C92)).frame(width: 14, height: 14).background(Circle().fill(Color(hex: 0x0E7C92).opacity(0.24)).padding(-4))
            case .go:
                Circle().fill(Color(hex: 0xFF8268)).frame(width: 14, height: 14)
                    .shadow(color: Color(hex: 0xFF8268).opacity(still || breathe ? 0.9 : 0.3), radius: still || breathe ? 8 : 2)
                    .onAppear { if !still { withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { breathe = true } } }
            case .stop: RoundedRectangle(cornerRadius: 3).frame(width: 14, height: 14)
            case .make: Circle().trim(from: 0, to: 0.75).stroke(Color(hex: 0xFF8268), lineWidth: 2.5).frame(width: 12, height: 12)
            default: Circle().stroke(onPaper ? Color(hex: 0x7A5A30) : Color(hex: 0xA9A4CC), lineWidth: 2.5).frame(width: 12, height: 12)
            }
        }
    }
}

/// "Sending in 7", and Undo.
struct Countdown: View {
    var tap: Tap
    var word: String
    @EnvironmentObject private var store: Store
    var body: some View {
        Side {
            TimelineView(.periodic(from: tap.due, by: 1)) { t in
                let s = max(0, Int(tap.due.timeIntervalSince(t.date).rounded(.up)))
                Text("\(word) in \(s)").monospacedDigit().font(.rf(16, .bold)).foregroundColor(Color(hex: 0xF3EAFF))
                    .frame(maxWidth: .infinity, minHeight: 48).background(RoundedRectangle(cornerRadius: 10).fill(Look.plum.opacity(0.85)))
            }
            Button { store.undo(tap) } label: { HStack(spacing: 6) { IconView(.x); Text("Undo") } }.buttonStyle(KeyStyle(kind: .no))
                .accessibilityIdentifier("undo")
        }
    }
}

/// A link out to a page. https only.
struct OutLink<Label: View>: View {
    var url: String?
    @ViewBuilder var label: Label
    var body: some View {
        if let url, let u = URL(string: url), u.scheme == "https", u.host != nil { Link(destination: u) { label } }
    }
}

/// The forest, by the time of day, going dark where there is something to read.
struct Forest: View {
    var time: TimeOfDay
    enum Dark { case list, page, clear }
    var dark: Dark
    var body: some View {
        GeometryReader { g in
            ZStack {
                Look.night
                Forest.picture(time).map { $0.resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped() }
                LinearGradient(stops: stops(g.size.height), startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea().accessibilityHidden(true)
    }
    private func stops(_ h: CGFloat) -> [Gradient.Stop] {
        let deep = Color(hex: 0x07081A), night = Color(hex: 0x0C0E26), y = { (p: CGFloat) in p / max(h, 1) }
        switch dark {
        case .clear: return [.init(color: deep.opacity(0.42), location: 0), .init(color: deep.opacity(0), location: y(90))]
        case .list: return [.init(color: deep.opacity(0.35), location: 0), .init(color: deep.opacity(0), location: y(60)), .init(color: night.opacity(0.82), location: y(140)),
                            .init(color: night.opacity(0.93), location: y(210)), .init(color: night.opacity(0.95), location: 1)]
        case .page: return [.init(color: deep.opacity(0.35), location: 0), .init(color: night.opacity(0.3), location: y(40)), .init(color: night.opacity(0.88), location: y(122)),
                            .init(color: night.opacity(0.94), location: y(180)), .init(color: night.opacity(0.95), location: 1)]
        }
    }
    static func picture(_ time: TimeOfDay) -> Image? {
        #if os(iOS)
        return UIImage(named: "forest-\(time.rawValue).jpg").map(Image.init(uiImage:))
        #else
        return NSImage(contentsOfFile: "App/Art/forest-\(time.rawValue).jpg").map(Image.init(nsImage:))
        #endif
    }
}
