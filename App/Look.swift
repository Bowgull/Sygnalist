import SwiftUI
import SygnalistCore

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// A cold night with warm light in it. One colour, one meaning: gold is his to do, leaf green is a person, navy is no.
/// Labels use none of the three.
enum Look {
    static let out = Color(hex: 0x120A05), night = Color(hex: 0x10132A), plate = Color(hex: 0x191C44)
    static let cream = Color(hex: 0xF3EAD5), lilac = Color(hex: 0xC9C3E6)
    static let gold = Color(hex: 0xFFC43C), goldInk = Color(hex: 0x2A1C00)
    static let leaf = Color(hex: 0xA9D6B4), leafInk = Color(hex: 0x0E3A1C)
    static let parchment = Color(hex: 0xF6E6C6), peek = Color(hex: 0xE6CFA2), ink = Color(hex: 0x2E2216), brown = Color(hex: 0x46361F)
    static let rust = Color(hex: 0x8A4A0C), plum = Color(hex: 0x4A2C6E), no = Color(hex: 0x2A2E5E), off = Color(hex: 0x4A4456)
    static let paper = Color(hex: 0xFFFBF0), card = Color(hex: 0xFBF6EA), ember = Color(hex: 0xFF9A6B), brass = Color(hex: 0xB8924C)
    static let yes = Color(hex: 0x1F6B37), lamp = Color(hex: 0xFFD98A)
    static let claude = Color(hex: 0xD9CFFF), claudeInk = Color(hex: 0x221A4A), claudeSays = Color(hex: 0xE9E3FF)
    static let wood = Color(hex: 0x6B4420), ribbon = Color(hex: 0xFFC233), ribbonInk = Color(hex: 0x4A2608)
    static let line = Color(hex: 0xC9C3E6).opacity(0.16)

    /// Arrives soft, leaves quick.
    static let arrive = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.3)
    static let leave = Animation.timingCurve(0.5, 0, 0.75, 0, duration: 0.18)
}

extension Font {
    /// The web app's sizes, as the text styles that sit on them, so every word grows with the phone's text size.
    static func rf(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let style: Font.TextStyle
        switch size {
        case 30...: style = .largeTitle
        case 25...: style = .title
        case 22...: style = .title2
        case 20...: style = .title3
        case 17...: style = .body
        case 16...: style = .callout
        case 15...: style = .subheadline
        default: style = .footnote
        }
        return .system(style, design: .rounded).weight(weight)
    }
}

/// Wood keys that go down when pressed. Only keys look like this.
struct KeyStyle: ButtonStyle {
    enum Kind { case gold, leaf, no, plum, paper, plate, claude, rust }
    var kind = Kind.plate
    var lit = false         // the one he picked: a gold ring
    var wide = false
    var square = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var still

    private var fill: Color {
        if !enabled { return Look.peek }
        if lit { return Color(hex: 0x4A2C16) }
        switch kind {
        case .gold: return Look.gold
        case .leaf: return Look.leaf
        case .no: return Look.no
        case .plum: return Look.plum
        case .paper: return Look.paper
        case .plate: return Look.plate
        case .claude: return Look.claude
        case .rust: return Color(hex: 0x8A2F1C)
        }
    }
    private var ink: Color {
        if !enabled { return Look.brown }
        switch kind {
        case .gold: return Look.goldInk
        case .leaf: return Look.leafInk
        case .paper: return Look.ink
        case .plum: return Color(hex: 0xF3EAFF)
        case .claude: return Look.claudeInk
        case .rust: return Color(hex: 0xFFE7D6)
        case .no, .plate: return Look.cream
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .font(.rf(16, .bold))
            .multilineTextAlignment(.center)
            .foregroundColor(ink)
            .padding(.horizontal, square ? 0 : 14)
            .padding(.vertical, 8)
            .frame(minWidth: 48, maxWidth: wide ? .infinity : nil, minHeight: 48)
            .offset(y: down ? 1 : -2)
            .background(KeyFace(fill: fill, lip: down ? 3 : 6, ring: lit && enabled))
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.75)
            .animation(still ? nil : .easeOut(duration: down ? 0.05 : 0.12), value: down)
    }
}

struct KeyFace: View {
    var fill: Color
    var lip: CGFloat = 6
    var ring = false
    var body: some View {
        RoundedRectangle(cornerRadius: 10).fill(Look.out)
            .overlay(RoundedRectangle(cornerRadius: 8).fill(fill).overlay { if ring { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(hex: 0xFFC860), lineWidth: 2) } }
                .padding(EdgeInsets(top: 2, leading: 2, bottom: lip, trailing: 2)))
            .shadow(color: ring ? Color(hex: 0xFFB84A).opacity(0.5) : .clear, radius: 8)
    }
}

/// A key that is busy: not a button, it only says so.
struct BusyKey: View {
    var text: String
    var body: some View {
        HStack(spacing: 8) { TalkBubble(); Text(text) }
            .font(.rf(16, .bold)).foregroundColor(Color(hex: 0xF3EAFF))
            .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 10).fill(Look.plum.opacity(0.75)))
            .accessibilityElement(children: .combine)
    }
}

/// A quiet word he can tap, under a card.
struct LinkStyle: ButtonStyle {
    var ink = Look.lilac
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.rf(15, .semibold)).foregroundColor(ink)
            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
/// A whole row that opens something.
struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Side by side, or stacked when the words are very big.
struct Side<Content: View>: View {
    var spacing: CGFloat = 12
    var alignment: VerticalAlignment = .center
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing)) : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

struct Sheet<Content: View>: View {
    var fill = Look.parchment
    var padding: CGFloat = 14
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(fill))
            .foregroundColor(Look.ink)
    }
}

struct Heading: View {
    var text: String
    var count: Int?
    init(_ text: String, _ count: Int? = nil) { self.text = text; self.count = count }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(text).font(.rf(22, .heavy)).foregroundColor(Look.cream)
            if let count { Text("\(count)").font(.rf(17, .bold)).foregroundColor(Look.lilac) }
        }
        .padding(.top, 28).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

struct Hairline: View { var body: some View { Rectangle().fill(Look.line).frame(height: 2) } }

extension View {
    @ViewBuilder func `if`<T: View>(_ yes: Bool, _ change: (Self) -> T) -> some View { if yes { change(self) } else { self } }
}

#if os(iOS)
import UIKit
#endif

/// A tick under the finger. Follows his Tap buzz setting.
@MainActor enum Buzz {
    static var on = true
    static func key() { play { $0.impactOccurred(intensity: 0.7) } }
    static func turn() {
        #if os(iOS)
        if on { UISelectionFeedbackGenerator().selectionChanged() }
        #endif
    }
    static func went() {
        #if os(iOS)
        if on { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        #endif
    }
    static func trouble() {
        #if os(iOS)
        if on { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        #endif
    }
    #if os(iOS)
    private static let hit = UIImpactFeedbackGenerator(style: .rigid)
    private static func play(_ f: (UIImpactFeedbackGenerator) -> Void) { if on { f(hit); hit.prepare() } }
    #else
    private struct Hit { func impactOccurred(intensity: Double) {} }
    private static func play(_ f: (Hit) -> Void) {}
    #endif
}
