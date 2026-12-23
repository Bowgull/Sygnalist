#if DEBUG
import SwiftUI
import SygnalistCore

/// The widget's faces side by side, for the tests' pictures. The same views the real widget draws.
struct WidgetWall: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        ScrollView { wallBody }
    }
    private var wallBody: some View {
        VStack(spacing: 20) {
            if UserDefaults.standard.bool(forKey: "lockwall"), let s = store.shown { LockWall(state: s) } else if let s = store.shown {
                face(Glance(at: s.at + 240, state: s, heard: s.at))
                let big = Glance(at: s.at + 240, state: s, heard: s.at, size: CGSize(width: 364, height: 382))
                LargeFace(glance: big, keys: wall(big))
                    .background(WideForest(time: s.timeOfDay, tall: true)).frame(width: 364, height: 382).clipShape(RoundedRectangle(cornerRadius: 24))
                face(Glance(at: s.at + 7500, state: s, heard: s.at, reached: false))
                let small = Glance(at: s.at + 240, state: s, heard: s.at, size: CGSize(width: 170, height: 170))
                SmallFace(glance: small, keys: wall(small))
                    .background(WideForest(time: s.timeOfDay, square: true)).frame(width: 170, height: 170).clipShape(RoundedRectangle(cornerRadius: 24))
                ClearWall(state: s)
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("wall")
    }
    /// Faces only: the wall has no widget to press them in.
    private func wall(_ g: Glance) -> Keys { Keys(scan: { AnyView(ScanKeyFace(glance: g, height: $0)) }) }
    private func face(_ g: Glance) -> some View {
        MediumFace(glance: g, keys: wall(g)).background(WideForest(time: g.state?.timeOfDay ?? .night)).frame(width: 364, height: 170).clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

/// The faces for when nothing waits (2026-12-23): the interview big on medium and on its day, the interview and its prep
/// on large, the forest and the weather when there's nothing at all, and the soonest on top when there's more.
struct ClearWall: View {
    var state: MacState
    var body: some View {
        let quiet = ClearWall.quiet(state), at = state.at + 240
        VStack(spacing: 20) {
            if let iv = state.interview(now: at) {
                medium(Glance(at: at, state: quiet, heard: state.at))
                if let day = Calendar.current.date(bySettingHour: 9, minute: 48, second: 0, of: iv.at) { medium(Glance(at: day, state: quiet, heard: day)) }
                large(Glance(at: at, state: quiet, heard: state.at, size: ClearWall.big))
                large(Glance(at: at, state: ClearWall.booked(state, later: [ClearWall.another(iv)]), heard: state.at, size: ClearWall.big))
            }
            medium(Glance(at: at, state: ClearWall.booked(quiet, dropNext: true, later: []), heard: state.at))
            large(Glance(at: at, state: ClearWall.booked(quiet, dropNext: true, later: []), heard: state.at, size: ClearWall.big))
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("clearwall")
    }
    static let big = CGSize(width: 364, height: 382)
    /// The same answer with nothing waiting on him.
    static func quiet(_ s: MacState) -> MacState {
        var q = s
        q.needs = []; q.fresh = []; q.preparing = []; q.line = nil; q.scan = Scan()
        return q
    }
    static func booked(_ s: MacState, dropNext: Bool = false, later: [Interview]) -> MacState {
        var b = s
        if dropNext { b.next = nil }
        b.later = later
        return b
    }
    /// A made-up second interview, two days after the first.
    static func another(_ iv: Interview) -> Interview {
        var n = iv
        n.company = "Northwind"; n.at = iv.at + 2 * 86400; n.who = "Sam"; n.stories = []; n.ask = []; n.about = nil
        return n
    }
    private func keys(_ g: Glance) -> Keys { Keys(scan: { AnyView(ScanKeyFace(glance: g, height: $0)) }) }
    private func medium(_ g: Glance) -> some View {
        MediumFace(glance: g, keys: keys(g)).background(WideForest(time: g.state?.timeOfDay ?? .night)).frame(width: 364, height: 170).clipShape(RoundedRectangle(cornerRadius: 24))
    }
    private func large(_ g: Glance) -> some View {
        LargeFace(glance: g, keys: keys(g)).background(WideForest(time: g.state?.timeOfDay ?? .night, tall: true)).frame(width: 364, height: 382).clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

/// The Lock Screen box and the scan card, drawn in the app for the tests' pictures, over the night forest.
/// iOS tints the real box itself; here it is plain white the way the Lock Screen shows it.
struct LockWall: View {
    var state: MacState
    var body: some View {
        let iv = state.interview(now: state.at), cal = Calendar.current
        let far = iv.flatMap { LockLine.of($0, now: $0.at - 14 * 86400) }
        let day = iv.flatMap { i in cal.date(bySettingHour: 9, minute: 48, second: 0, of: i.at).flatMap { LockLine.of(i, now: $0) } }
        VStack(spacing: 18) {
            HStack(spacing: 12) { box(far); box(day) }
            ScanFace(card: ScanCard(done: false, board: "Glassdoor", n: 6, of: 9, found: 2)).background(RoundedRectangle(cornerRadius: 24).fill(Look.plate))
            ScanFace(card: ScanCard(done: true, board: nil, n: 9, of: 9, found: 5)).background(RoundedRectangle(cornerRadius: 24).fill(Look.plate))
            HStack {
                IconView(.binoculars, size: 18).foregroundColor(Look.gold)
                Spacer()
                Text("6 of 9").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(Look.gold)
            }
            .padding(.horizontal, 12).frame(width: 190, height: 34).background(Capsule().fill(.black))
        }
        .padding(.horizontal, 12).padding(.vertical, 24)
        .background(Forest.picture(state.timeOfDay)?.resizable().scaledToFill().opacity(0.9))
        .accessibilityIdentifier("lockwall")
    }
    private func box(_ l: LockLine?) -> some View {
        LockFace(line: l).foregroundStyle(.white).padding(.horizontal, 11).padding(.vertical, 8).frame(width: 158, height: 72)
            .background(RoundedRectangle(cornerRadius: 18).fill(.white.opacity(0.15)))
    }
}
#endif
