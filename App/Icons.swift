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

/// The old widget's Scan key glyph: the filled binoculars it had (Phosphor "binoculars", fill, MIT), on its 256 grid.
struct Binoculars: View {
    var size: CGFloat = 17
    static let d = "M237.22,151.9l0-.1a1.42,1.42,0,0,0-.07-.22,48.46,48.46,0,0,0-2.31-5.3L193.27,51.8a8,8,0,0,0-1.67-2.44,32,32,0,0,0-45.26,0A8,8,0,0,0,144,55V80H112V55a8,8,0,0,0-2.34-5.66,32,32,0,0,0-45.26,0,8,8,0,0,0-1.67,2.44L21.2,146.28a48.46,48.46,0,0,0-2.31,5.3,1.72,1.72,0,0,0-.07.21s0,.08,0,.11a48,48,0,0,0,90.32,32.51,47.49,47.49,0,0,0,2.9-16.59V96h32v71.83a47.49,47.49,0,0,0,2.9,16.59,48,48,0,0,0,90.32-32.51Zm-143.15,27a32,32,0,0,1-60.2-21.71l1.81-4.13A32,32,0,0,1,96,167.88V168h0A32,32,0,0,1,94.07,178.94ZM203,198.07A32,32,0,0,1,160,168h0v-.11a32,32,0,0,1,60.32-14.78l1.81,4.13A32,32,0,0,1,203,198.07Z"
    var body: some View {
        SVG(Self.d, grid: 256).fill(style: FillStyle(eoFill: true)).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// The old widget's weather glyph in the top strip (Phosphor fill icons, MIT, 256 grid): sun by day, moon by night.
struct SkyGlyph: View {
    var kind: String
    var dark: Bool
    var size: CGFloat = 17
    static let paths: [String: String] = [
        "sun": "M120,40V16a8,8,0,0,1,16,0V40a8,8,0,0,1-16,0Zm8,24a64,64,0,1,0,64,64A64.07,64.07,0,0,0,128,64ZM58.34,69.66A8,8,0,0,0,69.66,58.34l-16-16A8,8,0,0,0,42.34,53.66Zm0,116.68-16,16a8,8,0,0,0,11.32,11.32l16-16a8,8,0,0,0-11.32-11.32ZM192,72a8,8,0,0,0,5.66-2.34l16-16a8,8,0,0,0-11.32-11.32l-16,16A8,8,0,0,0,192,72Zm5.66,114.34a8,8,0,0,0-11.32,11.32l16,16a8,8,0,0,0,11.32-11.32ZM48,128a8,8,0,0,0-8-8H16a8,8,0,0,0,0,16H40A8,8,0,0,0,48,128Zm80,80a8,8,0,0,0-8,8v24a8,8,0,0,0,16,0V216A8,8,0,0,0,128,208Zm112-88H216a8,8,0,0,0,0,16h24a8,8,0,0,0,0-16Z",
        "moon": "M235.54,150.21a104.84,104.84,0,0,1-37,52.91A104,104,0,0,1,32,120,103.09,103.09,0,0,1,52.88,57.48a104.84,104.84,0,0,1,52.91-37,8,8,0,0,1,10,10,88.08,88.08,0,0,0,109.8,109.8,8,8,0,0,1,10,10Z",
        "cloud": "M160.06,40A88.1,88.1,0,0,0,81.29,88.67h0A87.48,87.48,0,0,0,72,127.73,8.18,8.18,0,0,1,64.57,136,8,8,0,0,1,56,128a103.66,103.66,0,0,1,5.34-32.92,4,4,0,0,0-4.75-5.18A64.09,64.09,0,0,0,8,152c0,35.19,29.75,64,65,64H160a88.09,88.09,0,0,0,87.93-91.48C246.11,77.54,207.07,40,160.06,40Z",
        "cloud-fog": "M168,232a8,8,0,0,1-8,8H104a8,8,0,0,1,0-16h56A8,8,0,0,1,168,232Zm-40-32a8,8,0,0,0-8-8H72a8,8,0,0,0,0,16h48A8,8,0,0,0,128,200Zm56-8H160a8,8,0,0,0,0,16h24a8,8,0,0,0,0-16Zm47.87-96.45a76,76,0,0,0-151.78.73A8.18,8.18,0,0,1,72,104l-.6,0A8.14,8.14,0,0,1,64,95.39a92.48,92.48,0,0,1,2.33-16.51,4,4,0,0,0-5-4.78A52.09,52.09,0,0,0,24,124.36C24.2,153.07,48.12,176,76.84,176H156A76.08,76.08,0,0,0,231.87,95.55Z",
        "cloud-rain": "M158.66,196.44l-32,48a8,8,0,1,1-13.32-8.88l32-48a8,8,0,0,1,13.32,8.88ZM231.87,87.55a76,76,0,0,0-151.78.73A8.18,8.18,0,0,1,72,96l-.6,0A8.14,8.14,0,0,1,64,87.39a92.48,92.48,0,0,1,2.33-16.51,4,4,0,0,0-5-4.78A52.09,52.09,0,0,0,24,116.36C24.2,145.07,48.12,168,76.84,168h36.21L89.34,203.56a8,8,0,0,0,13.32,8.88L132.28,168H156A76.08,76.08,0,0,0,231.87,87.55Z",
        "cloud-snow": "M88,196a12,12,0,1,1-12-12A12,12,0,0,1,88,196Zm28,4a12,12,0,1,0,12,12A12,12,0,0,0,116,200Zm48-16a12,12,0,1,0,12,12A12,12,0,0,0,164,184ZM68,224a12,12,0,1,0,12,12A12,12,0,0,0,68,224Zm88,0a12,12,0,1,0,12,12A12,12,0,0,0,156,224ZM231.87,87.55a76,76,0,0,0-151.78.73A8.18,8.18,0,0,1,72,96l-.6,0A8.14,8.14,0,0,1,64,87.39a92.48,92.48,0,0,1,2.33-16.51,4,4,0,0,0-5-4.78A52.09,52.09,0,0,0,24,116.36C24.2,145.07,48.12,168,76.84,168H156A76.08,76.08,0,0,0,231.87,87.55Z",
        "cloud-lightning": "M156,168H132.53l-14.4,24H144a8,8,0,0,1,6.86,12.12l-24,40a8,8,0,0,1-13.72-8.24L129.87,208H104a8,8,0,0,1-6.86-12.12L113.87,168h-37C48.12,168,24.2,145.07,24,116.36A52.09,52.09,0,0,1,61.35,66.1a4,4,0,0,1,5,4.78A92.48,92.48,0,0,0,64,87.39,8.14,8.14,0,0,0,71.41,96l.6,0a8.18,8.18,0,0,0,8.08-7.72A76,76,0,1,1,156,168Z",
    ]
    static let names = ["clear": "sun", "cloud": "cloud", "fog": "cloud-fog", "rain": "cloud-rain", "snow": "cloud-snow", "storm": "cloud-lightning"]
    var body: some View {
        let name = kind == "clear" && dark ? "moon" : Self.names[kind] ?? "cloud"
        SVG(Self.paths[name] ?? Self.paths["cloud"]!, grid: 256).fill(style: FillStyle(eoFill: true))
            .foregroundColor(kind == "clear" && !dark ? Look.gold : Look.cream).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// An SVG path on a 24 grid, scaled to fit.
struct SVG: Shape {
    private let drawn: Path, grid: CGFloat
    init(_ d: String, grid: CGFloat = 24) { drawn = SVG.read(d); self.grid = grid }
    func path(in r: CGRect) -> Path { drawn.applying(CGAffineTransform(translationX: r.minX, y: r.minY).scaledBy(x: r.width / grid, y: r.height / grid)) }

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
            case "s":   // smooth curve; the first control is the point itself (only the binoculars use it, for a hair-thin bit)
                let c2 = CGPoint(x: base.x + n(), y: base.y + n())
                let c1 = at; at = CGPoint(x: base.x + n(), y: base.y + n()); p.addCurve(to: at, control1: c1, control2: c2)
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
