import SwiftUI

/// The app's own line icons, drawn on a 24 by 24 grid.
enum Icon: String, CaseIterable {
    case x = "M6 6l12 12M18 6L6 18"
    case file = "M6 3h9l4 4v14H6zM14.5 3v4.5H19M9.5 12.5h6M9.5 16.5h4"
    case clock = "M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0M12 7.5V12l3 2"
    case company = "M4 21V6l7-3v18M11 21V9l9 3v9M2.5 21h19M7 9h1M7 13h1M7 17h1M14.5 14h1.5M14.5 17.5h1.5"
    case video = "M5.5 6.5h7.5a2.5 2.5 0 0 1 2.5 2.5v6a2.5 2.5 0 0 1 -2.5 2.5h-7.5a2.5 2.5 0 0 1 -2.5 -2.5v-6a2.5 2.5 0 0 1 2.5 -2.5zM15.5 10.5l5-3v9l-5-3z"
    case plus = "M12 5v14M5 12h14"
    case check = "M5 12.5l4.5 4.5L19 7.5"
    case trash = "M4.5 6.5h15M9.5 6.5V4h5v2.5M6.5 6.5l1 13.5h9l1-13.5M10 10.5v6M14 10.5v6"
    case pen = "M4 20l1-4.5L15.5 5l3.5 3.5L8.5 19zM13 7.5l3.5 3.5"
    case send = "M3.5 11.5L20.5 4l-6.5 16.5-3-6.5zM11 14l9.5-10"
    case next = "M9 6l6 6-6 6"
    case back = "M15 6l-6 6 6 6"
    case today = "M2 17h20M7 17a5 5 0 0 1 10 0M12 6v2.5M5 9.5l1.8 1.8M19 9.5l-1.8 1.8"
    case path = "M4 19a2 2 0 1 0 4 0a2 2 0 1 0 -4 0M16 5a2 2 0 1 0 4 0a2 2 0 1 0 -4 0M8 19h7a3.5 3.5 0 0 0 0-7H9a3.5 3.5 0 0 1 0-7h7"
    case find = "M4.5 10.5a6 6 0 1 0 12 0a6 6 0 1 0 -12 0M15 15l5 5"
    case more = "M5 12h.1M12 12h.1M19 12h.1"
    case out = "M9 5H5v14h14v-4M13 5h6v6M19 5l-9 9"
    case computer = "M2.5 4h19v12.5h-19zM12 16.5V20M7.5 20.5h9"
    case tick = "M7 4h10a3 3 0 0 1 3 3v10a3 3 0 0 1 -3 3h-10a3 3 0 0 1 -3 -3v-10a3 3 0 0 1 3 -3zM8 12l3 3 5-6"
    case mail = "M3 6h18v12H3zM3 7l9 7 9-7"
    case key = "M4 12a4 4 0 1 0 8 0a4 4 0 1 0 -8 0M12 12h9M18 12v4"
    case start = "M8 5l11 7-11 7z"
    case up = "M12 19V6M6 11l6-6 6 6"
    case again = "M19.5 12a7.5 7.5 0 1 1 -2.2 -5.300M19.500 3.500v4h-4"
    case pause = "M9 5v14M15 5v14"
    case talk = "M4 5h16v11H10l-5 4v-4H4z"
    case personYes = "M9 11a3.5 3.5 0 1 0 0-7a3.5 3.5 0 1 0 0 7zM2 21c0-4 3-6 7-6c4 0 7 2 7 6M16 12l2.5 2.5L23 10"
    case personAdd = "M9 11a3.5 3.5 0 1 0 0-7a3.5 3.5 0 1 0 0 7zM2 21c0-4 3-6 7-6c4 0 7 2 7 6M19 8v6M16 11h6"
    case replyBack = "M9 14l-5-5 5-5M4 9h10a6 6 0 0 1 0 12h-3"
    case go = "M5 12h14M13 6l6 6-6 6"
    case warn = "M12 8v5M12 17v.01M10.3 3.9L2.2 18a2 2 0 0 0 1.7 3h16.2a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z"
    case binoculars = "M2.3 15a4.2 4.2 0 1 0 8.4 0a4.2 4.2 0 1 0 -8.4 0M13.3 15a4.2 4.2 0 1 0 8.4 0a4.2 4.2 0 1 0 -8.4 0M9 7h6M5 13l2-7h3M19 13l-2-7h-3"
    // The Claude widget's own: a filled diamond for a row with no logo, and its people keys and labels.
    case diamond = "M12 2.5l8.5 9.5-8.5 9.5-8.5-9.5z"
    case personNo = "M9 11a3.5 3.5 0 1 0 0-7a3.5 3.5 0 1 0 0 7zM2 21c0-4 3-6 7-6c4 0 7 2 7 6M16 11h6"
    case minus = "M5 12h14"
    case handshake = "M2 11l3.5-3.5 3 1.5 3.5-2.5 3.5 2.5 3-1.5L22 11M5.5 7.5L2 11l6.5 6.5 1.5-1M18.5 7.5L22 11l-6 6-4-3M12 9.5l3.5 3.5M10 16.5l-2-2M12.5 17.5l-2-2"
    case wave = "M8 13V6.5a1.5 1.5 0 0 1 3 0V11M11 11V4.5a1.5 1.5 0 0 1 3 0V11M14 11V6.5a1.5 1.5 0 0 1 3 0V14a6 6 0 0 1 -6 6h-.5a6 6 0 0 1 -5 -2.7L3 13.5a1.5 1.5 0 0 1 2.5 -1.7L8 14M18.5 3.5c1 .8 1.8 1.8 2.2 3"
    case cog = "M8.5 12a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M5.6 18.4l2.1-2.1M16.3 7.7l2.1-2.1"
}

struct IconView: View {
    var icon: Icon
    @ScaledMetric private var size: CGFloat
    init(_ icon: Icon, size: CGFloat = 20) { self.icon = icon; _size = ScaledMetric(wrappedValue: size, relativeTo: .callout) }
    var body: some View {
        SVG(icon.rawValue).stroke(style: StrokeStyle(lineWidth: (icon == .more ? 4 : 2.2) * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// An SVG path on a 24 grid, scaled to fit.
struct SVG: Shape {
    private let drawn: Path
    init(_ d: String) { drawn = SVG.read(d) }
    func path(in r: CGRect) -> Path { drawn.applying(CGAffineTransform(translationX: r.minX, y: r.minY).scaledBy(x: r.width / 24, y: r.height / 24)) }

    static func read(_ d: String) -> Path {
        var p = Path(), at = CGPoint.zero, start = CGPoint.zero
        let re = try! NSRegularExpression(pattern: #"[a-zA-Z]|-?(?:\d+\.?\d*|\.\d+)"#)
        var parts = re.matches(in: d, range: NSRange(d.startIndex..., in: d)).map { String(d[Range($0.range, in: d)!]) }[...]
        var op: Character = "M"
        func n() -> CGFloat { CGFloat(Double(parts.popFirst() ?? "0") ?? 0) }
        while let first = parts.first {
            if first.first!.isLetter { op = Character(parts.removeFirst()) }
            let rel = op.isLowercase, base = rel ? at : .zero
            switch op.lowercased() {
            case "m": at = CGPoint(x: base.x + n(), y: base.y + n()); start = at; p.move(to: at); op = rel ? "l" : "L"
            case "l": at = CGPoint(x: base.x + n(), y: base.y + n()); p.addLine(to: at)
            case "h": at.x = base.x + n(); p.addLine(to: at)
            case "v": at.y = base.y + n(); p.addLine(to: at)
            case "a":
                let r = n(); _ = n(); _ = n(); let large = n() != 0, sweep = n() != 0
                let to = CGPoint(x: base.x + n(), y: base.y + n())
                arc(&p, from: at, to: to, r: r, large: large, sweep: sweep); at = to
            case "c":
                let c1 = CGPoint(x: base.x + n(), y: base.y + n()), c2 = CGPoint(x: base.x + n(), y: base.y + n())
                at = CGPoint(x: base.x + n(), y: base.y + n()); p.addCurve(to: at, control1: c1, control2: c2)
            case "q":
                let c1 = CGPoint(x: base.x + n(), y: base.y + n())
                at = CGPoint(x: base.x + n(), y: base.y + n()); p.addQuadCurve(to: at, control: c1)
            case "z": p.closeSubpath(); at = start
            default: return p
            }
        }
        return p
    }

    private static func arc(_ p: inout Path, from a: CGPoint, to b: CGPoint, r: CGFloat, large: Bool, sweep: Bool) {
        let dx = (b.x - a.x) / 2, dy = (b.y - a.y) / 2, half = hypot(dx, dy), r = max(r, half)
        let k = sqrt(max(0, r * r - half * half)) / max(half, 0.0001) * (large == sweep ? -1 : 1)
        let c = CGPoint(x: a.x + dx - dy * k, y: a.y + dy + dx * k)
        let from = atan2(a.y - c.y, a.x - c.x)
        var turn = atan2(b.y - c.y, b.x - c.x) - from
        if sweep, turn < 0 { turn += 2 * .pi } else if !sweep, turn > 0 { turn -= 2 * .pi }
        for i in 1...12 {
            let t = from + turn * CGFloat(i) / 12
            p.addLine(to: CGPoint(x: c.x + r * cos(t), y: c.y + r * sin(t)))
        }
    }
}
