#if DEBUG
import SwiftUI
import SygnalistCore

/// The widget's faces side by side, for the tests' pictures. The same views the real widget draws.
struct WidgetWall: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        VStack(spacing: 20) {
            if UserDefaults.standard.bool(forKey: "lockwall"), let s = store.shown { LockWall(state: s) } else if let s = store.shown {
                face(Glance(at: s.at + 240, state: s, heard: s.at))
                LargeFace(glance: Glance(at: s.at + 240, state: s, heard: s.at)) { ScanKeyFace(glance: Glance(at: s.at + 240, state: s, heard: s.at), height: 44) } key: { ActFace(act: $0) }
                    .background(WideForest(time: s.timeOfDay, tall: true)).frame(width: 364, height: 382).clipShape(RoundedRectangle(cornerRadius: 24))
                face(Glance(at: s.at + 7500, state: s, heard: s.at, reached: false))
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("wall")
    }
    private func face(_ g: Glance) -> some View {
        MediumFace(glance: g) { ScanKeyFace(glance: g, height: 40) }.background(WideForest(time: g.state?.timeOfDay ?? .night)).frame(width: 364, height: 170).clipShape(RoundedRectangle(cornerRadius: 24))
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
