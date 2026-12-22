import SwiftUI
import SygnalistCore
#if os(iOS)
import UIKit
import AVFoundation
#endif

// Today v3, as approved in the practice app: the forest behind the top, one pressing line, Due soon as a strip,
// Next up laid out, then the lanes. Every lane folds from its heading and remembers how he left it.

extension Inbox.Lane {
    var colour: Color {
        switch self { case .talk: return Color(hex: 0xFFC43C); case .add: return Color(hex: 0xC9C3E6); case .apply: return Color(hex: 0x8FD18B); case .stop: return Color(hex: 0xF08A5D) }
    }
    var icon: Icon {
        switch self { case .talk: return .talk; case .add: return .personAdd; case .apply: return .file; case .stop: return .warn }
    }
}
extension Inbox.Badge {
    var icon: Icon {
        switch self {
        case .message: return .talk; case .email: return .mail; case .accepted: return .personYes; case .invite: return .personAdd
        case .followup: return .replyBack; case .ready: return .go; case .resume: return .file; case .stopped: return .warn
        }
    }
}

/// Which lanes he folded. Kept across launches.
enum Folds {
    static func shut(_ k: String) -> Bool { (UserDefaults.standard.array(forKey: "shut") as? [String] ?? []).contains(k) }
    static func flip(_ k: String) {
        var l = UserDefaults.standard.array(forKey: "shut") as? [String] ?? []
        if let i = l.firstIndex(of: k) { l.remove(at: i) } else { l.append(k) }
        UserDefaults.standard.set(l, forKey: "shut")
    }
}

/// The time-of-day forest, the moon and cabin part, fading into the night behind the list.
struct SkyBand: View {
    var time: TimeOfDay
    var body: some View {
        GeometryReader { g in
            Forest.picture(time).map { $0.resizable().scaledToFill().frame(width: g.size.width, height: 300).clipped() }
                .overlay(LinearGradient(stops: [.init(color: Look.night.opacity(0.05), location: 0), .init(color: Look.night.opacity(0.15), location: 0.4), .init(color: Look.night, location: 0.97)],
                                        startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.22)], startPoint: .top, endPoint: .bottom))
        }
        .frame(height: 300).padding(.horizontal, -4).padding(.top, -8).padding(.bottom, -250)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The one most pressing thing. Nothing pressing, no line.
struct TopLine: View {
    var text: String
    var hot: Bool
    var body: some View {
        Text(text).font(.rf(20, .heavy)).foregroundColor(hot ? Color(hex: 0xFFB08A) : Look.cream)
            .shadow(color: Color(hex: 0x080A1E).opacity(0.9), radius: 3, y: 2)
            .padding(.horizontal, 2).padding(.top, 4).padding(.bottom, 16).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader).accessibilityIdentifier("top-line")
    }
}

/// A lane's heading: a coloured square, its name and count. A tap folds it.
struct LaneHeading: View {
    var key: String
    var title: String
    var count: Int
    var colour: Color
    var icon: Icon
    @Binding var shut: Bool
    var body: some View {
        Button { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { Folds.flip(key); shut.toggle() } } label: {
            HStack(spacing: 8) {
                IconView(icon, size: 16).foregroundColor(Color(hex: 0x1A1430)).frame(width: 28, height: 28).background(RoundedRectangle(cornerRadius: 9).fill(colour))
                Text(title).font(.rf(20, .heavy)).foregroundColor(Look.cream)
                Text("\(count)").font(.rf(17, .bold)).foregroundColor(colour)
                Spacer()
                IconView(.next, size: 16).foregroundColor(Look.cream.opacity(0.6)).rotationEffect(.degrees(shut ? 0 : 90))
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle()).padding(.top, 8).padding(.bottom, 6)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader).accessibilityValue(shut ? "Folded" : "Open").accessibilityIdentifier("lane-" + key)
    }
}

/// A logo with a small round badge for what kind of row it is.
struct BadgedLogo: View {
    var logo: String?
    var badge: Inbox.Badge
    var colour: Color
    var body: some View {
        Logo(named: logo)
            .overlay(alignment: .bottomTrailing) {
                IconView(badge.icon, size: 13).foregroundColor(Color(hex: 0x1A1430)).frame(width: 22, height: 22)
                    .background(Circle().fill(colour)).overlay(Circle().stroke(Look.parchment, lineWidth: 2.5)).offset(x: 5, y: 5)
            }
            .padding(.trailing, 4).accessibilityHidden(true)
    }
}

/// One row of a lane. A tap opens it; a swipe right is Later, left is Take out.
struct InboxRow: View {
    var id: String
    var logo: String?
    var badge: Inbox.Badge
    var colour: Color
    var name: String
    var why: String
    var bad = false
    var lit = false
    var ago: String?
    var later: Tap?
    var out: Tap?
    var lines = 1
    var tap: () -> Void
    @Environment(\.dynamicTypeSize) private var size
    @EnvironmentObject private var store: Store
    var body: some View {
        Swipe(later: later, out: out) {
            Button(action: tap) {
                HStack(spacing: 12) {
                    BadgedLogo(logo: logo, badge: badge, colour: colour)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(name).font(.rf(17, .bold)).foregroundColor(lit ? Color(hex: 0x2A1C00) : Look.ink)
                        Text(why).font(.rf(15, bad ? .semibold : .regular)).foregroundColor(bad ? Color(hex: 0xA3211B) : Look.brown).lineLimit(size.isAccessibilitySize ? 3 : lines)
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    if let ago { Text(ago).font(.rf(14, .bold)).foregroundColor(Color(hex: 0x8A7A5C)) } else { IconView(.next, size: 16).foregroundColor(Look.brown) }
                }
                .padding(.horizontal, 12).frame(minHeight: 64)
                .background(RoundedRectangle(cornerRadius: 14).fill(Look.parchment).shadow(color: lit ? Look.gold.opacity(0.28) : .clear, radius: 9))
                .overlay(alignment: .leading) { if lit { RoundedRectangle(cornerRadius: 2).fill(Look.gold).frame(width: 4).padding(.vertical, 6) } }
            }
            .buttonStyle(RowStyle())
            .accessibilityElement(children: .combine).accessibilityIdentifier("row-" + id)
            .accessibilityAction(named: "Later") { if let later { store.tap(later) } }
            .accessibilityAction(named: "Take out") { if let out { store.tap(out) } }
        }
        .padding(.bottom, 10)
    }
}

/// A row he just swiped away: what happens to it, and ten seconds to take it back.
struct GoneRow: View {
    var logo: String?
    var name: String
    var tap: Tap
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Logo(named: logo)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.rf(17, .bold))
                    Text(tap.text("what") == "later" ? "Back tomorrow at 7" : "Off your list").font(.rf(15)).foregroundColor(Look.brown)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Countdown(tap: tap, word: tap.text("what") == "later" ? "Later" : "Gone")
        }
        .foregroundColor(Look.ink).padding(12).background(RoundedRectangle(cornerRadius: 14).fill(Look.parchment.opacity(0.85))).padding(.bottom, 10)
    }
}

/// Follows the finger sideways over a gold Later side or a grey Take out side. Past a third of the width it goes.
/// The pan is UIKit's, so it only starts on a sideways drag, beats the page swipe between the tabs and leaves scrolling alone.
struct Swipe<Content: View>: View {
    var later: Tap?
    var out: Tap?
    @ViewBuilder var content: Content
    @EnvironmentObject private var store: Store
    @State private var dx: CGFloat = 0
    @State private var width: CGFloat = 360
    var body: some View {
        let far = abs(dx) > width / 3
        ZStack {
            HStack {
                if dx > 0 { Text("Later") }
                Spacer()
                if dx < 0 { Text("Take out") }
            }
            .font(.rf(16, .bold)).foregroundColor(dx > 0 ? Look.goldInk : Look.cream).opacity(dx == 0 ? 0 : far ? 1 : 0.55)
            .padding(.horizontal, 20).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 14).fill(dx > 0 ? Look.gold : Look.off))
            .accessibilityHidden(true)
            content.offset(x: dx)
                .overlay { if later != nil || out != nil { Pan(width: $width, moved: { d in dx = (d > 0 && later == nil) || (d < 0 && out == nil) ? 0 : d }, ended: end) } }
        }
        .background(GeometryReader { g in Color.clear.onAppear { width = g.size.width } })
    }
    private func end(_ d: CGFloat) {
        guard abs(d) > width / 3, let t = d > 0 ? later : out else {
            withAnimation(UIStill.on ? nil : .spring(response: 0.26, dampingFraction: 0.85)) { dx = 0 }; return
        }
        withAnimation(UIStill.on ? nil : .easeIn(duration: 0.2)) { dx = d > 0 ? width : -width }
        DispatchQueue.main.asyncAfter(deadline: .now() + (UIStill.on ? 0 : 0.2)) { Buzz.went(); store.tap(t); dx = 0 }
    }
}

#if os(iOS)
/// A see-through layer that adds one pan to the view under it. It only begins on a sideways drag inside its own frame,
/// and the page swipe between the tabs waits for it to fail.
struct Pan: UIViewRepresentable {
    @Binding var width: CGFloat
    var moved: (CGFloat) -> Void
    var ended: (CGFloat) -> Void
    func makeUIView(context: Context) -> Catcher { let v = Catcher(); v.coach = context.coordinator; return v }
    func updateUIView(_ v: Catcher, context: Context) { context.coordinator.parent = self }
    func makeCoordinator() -> Coach { Coach(self) }

    static func dismantleUIView(_ v: Catcher, coordinator: Coach) { v.drop() }

    /// Its pan sits on the window, the one view every touch passes through; it only begins inside this view's frame.
    final class Catcher: UIView {
        weak var coach: Coach?
        private var pan: UIPanGestureRecognizer?
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }     // taps go to the row
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window else { drop(); return }
            guard pan == nil, let coach else { return }
            let p = UIPanGestureRecognizer(target: coach, action: #selector(Coach.pan(_:)))
            p.delegate = coach; coach.view = self; window.addGestureRecognizer(p); pan = p
        }
        func drop() { if let pan { pan.view?.removeGestureRecognizer(pan) }; pan = nil }
    }
    final class Coach: NSObject, UIGestureRecognizerDelegate {
        var parent: Pan
        weak var view: UIView?
        init(_ p: Pan) { parent = p }
        @objc func pan(_ g: UIPanGestureRecognizer) {
            let dx = g.translation(in: view).x
            switch g.state {
            case .changed: parent.moved(dx)
            case .ended, .cancelled, .failed: parent.ended(g.state == .ended ? dx : 0)
            default: break
            }
        }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let v = view, let w = v.window, let p = g as? UIPanGestureRecognizer, v.bounds.contains(p.location(in: v)) else { return false }
            // Only when the row is what's under the finger: not under a pushed page, a tray, or the other tab.
            guard let hit = w.hitTest(p.location(in: w), with: nil) else { return false }
            var up: UIView? = v
            while let x = up, x !== hit { up = x.superview }
            guard up != nil else { return false }
            let s = p.velocity(in: v)
            return abs(s.x) > abs(s.y) * 1.2
        }
        // The tab pager waits for a row swipe to fail.
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            (other.view as? UIScrollView)?.isPagingEnabled == true
        }
    }
}

/// A soft wooden tock when something is cleared. Ambient, so the silent switch mutes it; Sounds off in Settings stops it.
enum Tock {
    private static let engine = AVAudioEngine(), player = AVAudioPlayerNode()
    private static var ready = false
    static var on: Bool { UserDefaults.standard.object(forKey: "sounds") as? Bool ?? true }
    /// Audio starts slowly (seconds on a cold simulator), so it never runs on the main thread.
    private static let queue = DispatchQueue(label: "tock", qos: .userInitiated)
    static func play() {
        guard on else { return }
        queue.async { sound() }
    }
    private static func sound() {
        do {
            if !ready {
                try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
                engine.attach(player); engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
                try engine.start(); ready = true
            }
            try AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try engine.start() }
            player.scheduleBuffer(buffer, at: nil); player.play()
        } catch {}
    }
    /// A triangle wave falling 520 to 260 Hz, soft attack, gone in 0.16 s.
    private static let buffer: AVAudioPCMBuffer = {
        let rate = 44100.0, n = AVAudioFrameCount(rate * 0.18)
        let f = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!, b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: n)!
        b.frameLength = n
        var phase = 0.0, low = 0.0
        for i in 0..<Int(n) {
            let t = Double(i) / rate, hz = 520 * pow(0.5, min(t, 0.09) / 0.09)
            phase += hz / rate
            let tri = 4 * abs(phase - (phase + 0.5).rounded(.down)) - 1
            let env = t < 0.006 ? t / 0.006 : exp(-(t - 0.006) * 34)
            low += (tri - low) * 0.18                       // a soft low-pass, so it's wood and not a beep
            b.floatChannelData![0][i] = Float(low * env * 0.22)
        }
        return b
    }()
}
#else
struct Pan: View {
    @Binding var width: CGFloat
    var moved: (CGFloat) -> Void
    var ended: (CGFloat) -> Void
    var body: some View { Color.clear.allowsHitTesting(false) }
}
enum Tock { static var on: Bool { UserDefaults.standard.object(forKey: "sounds") as? Bool ?? true }; static func play() {} }
#endif
