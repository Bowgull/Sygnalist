import SwiftUI

/// Pixel art as numbers, shown at whole steps: one art pixel is two or three points, never in between.
final class Pixels {
    let w: Int, h: Int
    private var px: [UInt8]
    init(_ w: Int, _ h: Int) { self.w = w; self.h = h; px = Array(repeating: 0, count: w * h * 4) }

    func set(_ x: Int, _ y: Int, _ c: UInt32) {
        guard x >= 0, y >= 0, x < w, y < h else { return }
        let i = (y * w + x) * 4
        px[i] = UInt8(c >> 16 & 255); px[i + 1] = UInt8(c >> 8 & 255); px[i + 2] = UInt8(c & 255); px[i + 3] = 255
    }
    func box(_ x: Int, _ y: Int, _ bw: Int, _ bh: Int, _ c: UInt32) { for yy in y..<y + bh { for xx in x..<x + bw { set(xx, yy, c) } } }
    func rows(_ rows: [String], _ colours: [Character: UInt32]) {
        for (y, r) in rows.enumerated() { for (x, ch) in r.enumerated() { if let c = colours[ch] { set(x, y, c) } } }
    }
    lazy var image: CGImage = {
        let data = CGDataProvider(data: Data(px) as CFData)!
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }()
}

struct PixelArt: View {
    var pixels: Pixels
    var scale: CGFloat
    var body: some View {
        Image(decorative: pixels.image, scale: 1).interpolation(.none).resizable()
            .frame(width: CGFloat(pixels.w) * scale, height: CGFloat(pixels.h) * scale)
    }
}

enum Art {
    static let lampLit = lamp(["o": 0x120803, "b": 0xB8924C, "G": 0xFFB84A, "W": 0xFFF1B0])
    static let lampDark = lamp(["o": 0x120803, "b": 0x5B5470, "G": 0x2C2B52, "W": 0x3D3C6C])
    private static func lamp(_ c: [Character: UInt32]) -> Pixels {
        let p = Pixels(8, 9)
        p.rows(["...oo...", "..obbo..", ".obbbbo.", ".oGGGGo.", ".oGWWGo.", ".oGWWGo.", ".oGGGGo.", ".obbbbo.", "..oooo.."], c)
        return p
    }
    static let bubble: Pixels = {
        let p = Pixels(11, 9)
        p.rows([".ooooooooo.", "ohhhhhhhhho", "obbbbbbbbbo", "obdbbdbbdbo", "obbbbbbbbbo", ".oobbooooo.", "..obbo.....", "..obo......", "..oo......."],
               ["o": 0x120A05, "h": 0xFFFFFF, "b": 0xF3EAD5, "d": 0x4A2C6E])
        return p
    }()

    /// The sky right now.
    static func sky(_ kind: String, dark: Bool) -> Pixels {
        typealias Shape = (Double, Double) -> Bool
        var g = Array(repeating: Array(repeating: UInt32?.none, count: 12), count: 12)
        func disc(_ cx: Double, _ cy: Double, _ r: Double) -> Shape { { x, y in hypot(x - cx, y - cy) <= r } }
        func put(_ x: Int, _ y: Int, _ c: UInt32) { if (0..<12).contains(x), (0..<12).contains(y) { g[y][x] = c } }
        func blob(_ f: @escaping Shape, _ b: UInt32, _ h: UInt32, _ s: UInt32) {
            let on = { (x: Int, y: Int) in (0..<12).contains(x) && (0..<12).contains(y) && f(Double(x) + 0.5, Double(y) + 0.5) }
            for y in 0..<12 { for x in 0..<12 where on(x, y) { put(x, y, !on(x, y - 1) ? h : !on(x, y + 1) ? s : b) } }
        }
        func cloud(_ o: Double) {
            let a = disc(4, 6 + o, 2.2), b = disc(6.8, 5 + o, 2.8), c = disc(9.2, 6.5 + o, 1.9)
            blob({ x, y in a(x, y) || b(x, y) || c(x, y) || (x > 2 && x < 10.5 && y > 5.5 + o && y < 8.5 + o) }, 0xC9C3E6, 0xF3EAD5, 0x8F8AB8)
        }
        switch kind {
        case "clear" where dark:
            let full = disc(6, 6, 4.3), bite = disc(8, 4.8, 3.6)
            blob({ x, y in full(x, y) && !bite(x, y) }, 0xE6E9D6, 0xFFFFFF, 0xB9BDA6)
        case "clear": blob(disc(6, 6, 3.2), 0xFFC43C, 0xFFE9A0, 0xC98C14)
        case "fog": for (x, y, w) in [(1, 2, 9), (0, 5, 11), (2, 8, 9)] { for i in 0..<w { put(x + i, y, 0xF3EAD5); put(x + i, y + 1, 0x8F8AB8) } }
        default: cloud(kind == "cloud" ? 1 : -2)
        }
        let solid = g
        for y in 0..<12 { for x in 0..<12 where solid[y][x] == nil {
            if [(1, 0), (-1, 0), (0, 1), (0, -1)].contains(where: { (0..<12).contains(y + $0.1) && (0..<12).contains(x + $0.0) && solid[y + $0.1][x + $0.0] != nil }) { put(x, y, 0x120A05) }
        } }
        if kind == "clear", !dark { for (x, y) in [(6, 0), (6, 11), (0, 6), (11, 6), (2, 2), (9, 2), (2, 9), (9, 9)] { put(x, y, 0xFFC43C) } }
        if kind == "rain" { for (x, y) in [(3, 8), (6, 9), (9, 8)] { put(x, y, 0x8FC8FF); put(x, y + 1, 0x8FC8FF); put(x - 1, y + 2, 0x5A9BE0) } }
        if kind == "snow" { for (x, y) in [(3, 8), (6, 9), (9, 8), (4, 11), (8, 11)] { put(x, y, 0xFFFFFF) } }
        if kind == "storm" {
            for (x, y) in [(2, 8), (10, 8)] { put(x, y, 0x8FC8FF); put(x, y + 1, 0x8FC8FF) }
            for (x, y) in [(7, 6), (6, 7), (5, 8), (6, 8), (7, 8), (6, 9), (5, 10), (5, 11)] { put(x, y, 0xFFC43C) }
        }
        let p = Pixels(12, 12)
        for y in 0..<12 { for x in 0..<12 { if let c = g[y][x] { p.set(x, y, c) } } }
        return p
    }

    /// The post the interview sign hangs from, with its lantern.
    static let post: Pixels = {
        let p = Pixels(70, 36), px = 1
        p.box(px + 59, 0, 7, 35, 0x0A0604); p.box(px + 60, 0, 1, 35, 0x6A4828); p.box(px + 61, 0, 2, 35, 0x4A3018); p.box(px + 63, 0, 1, 35, 0x33200F)
        p.box(px - 1, 2, 62, 5, 0x0A0604); p.box(px, 3, 60, 1, 0x7A5632); p.box(px, 4, 60, 1, 0x5A3A1E); p.box(px, 5, 60, 1, 0x33200F)
        for y in stride(from: 7, to: 10, by: 2) { for x in [14, 54, 5] { p.set(px + x, y, 0x8A6A34) } }
        p.box(px + 11, 10, 48, 15, 0x120803); p.box(px + 12, 11, 46, 13, 0x4A2C16); p.box(px + 12, 11, 46, 1, 0x7A4A22); p.box(px + 12, 23, 46, 1, 0x2A180A)
        let lx = px + 2, ly = 10
        p.box(lx, ly, 7, 2, 0x120803); p.box(lx + 1, ly, 5, 1, 0xB8924C); p.box(lx - 1, ly + 2, 9, 9, 0x120803); p.box(lx, ly + 3, 7, 7, 0xFFC860)
        p.box(lx + 2, ly + 4, 3, 5, 0xFFF1B0); p.box(lx + 3, ly + 3, 1, 7, 0x5A3E1C); p.box(lx, ly + 6, 7, 1, 0x5A3E1C); p.box(lx - 1, ly + 11, 9, 2, 0x120803); p.box(lx, ly + 11, 7, 1, 0xB8924C)
        return p
    }()

    /// The wood around the whole screen. K thick, R round at the corners, in art pixels.
    static func frame(_ w: Int, _ h: Int, k: Int = 5, r: Int = 27) -> Pixels {
        let p = Pixels(w, h)
        func inside(_ x: Int, _ y: Int, _ i: Int) -> Bool {
            if x < i || y < i || x >= w - i || y >= h - i { return false }
            let cx = x < r ? r : x >= w - r ? w - r - 1 : x, cy = y < r ? r : y >= h - r ? h - r - 1 : y
            return cx == x || cy == y || hypot(Double(x - cx), Double(y - cy)) <= Double(r - i)
        }
        func noise(_ x: Int, _ y: Int) -> Double {
            var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263)
            h = (h ^ (h >> 13)) &* 1274126177
            return Double(h ^ (h >> 16)) / 4294967295
        }
        for y in 0..<h {
            var x = 0
            while x < w {
                defer { x += 1 }
                if x >= k + r, x < w - k - r, y >= k, y < h - k { x = w - k - r - 1; continue }
                if !inside(x, y, 0) || inside(x, y, k) { continue }
                let c: UInt32
                if !inside(x, y, 1) { c = 0x120803 }
                else if !inside(x, y, 2) { c = y < 3 || x < 3 ? 0xC27A3E : 0x4A2711 }
                else if inside(x, y, k - 1) { c = 0x3A2212 }
                else if (x + y * 3) % 11 < 4 && (y < k || y > h - k - 1) || y % 9 < 2 && (x < k || x > w - k - 1) { c = 0x9A5A2C }
                else { c = noise(x, y) > 0.92 ? 0x4A2711 : 0x71401F }
                p.set(x, y, c)
            }
        }
        for (x, y) in [(w / 2, 2), (w / 2, h - 3)] {
            p.box(x - 2, y - 1, 5, 3, 0x120803); p.box(x - 1, y - 2, 3, 5, 0x120803); p.box(x - 1, y - 1, 3, 3, 0xD9A25A)
            p.set(x, y, 0x38C6FF); p.set(x, y - 1, 0xC4F2FF)
        }
        return p
    }
}

/// Drawn once per screen size.
struct WoodFrame: View {
    @State private var made: (size: CGSize, art: Pixels)?
    var body: some View {
        GeometryReader { g in
            ZStack { if let made { PixelArt(pixels: made.art, scale: 2) } }
                .onAppear { make(g.size) }
                .onChange(of: g.size) { make($0) }
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
    private func make(_ s: CGSize) {
        guard s.width > 0, made?.size != s else { return }
        made = (s, Art.frame(Int((s.width / 2).rounded(.up)), Int((s.height / 2).rounded(.up))))
    }
}

struct Lamp: View {
    var lit: Bool
    var scale: CGFloat = 3
    var body: some View {
        PixelArt(pixels: lit ? Art.lampLit : Art.lampDark, scale: scale)
            .shadow(color: lit ? Color(hex: 0xFFB84A).opacity(0.75) : .clear, radius: 7)
            .accessibilityHidden(true)
    }
}
struct TalkBubble: View { var body: some View { PixelArt(pixels: Art.bubble, scale: 2).accessibilityHidden(true) } }
