#if DEBUG
import SwiftUI
import SygnalistCore

/// The widget's faces side by side, for the tests' pictures. The same views the real widget draws.
struct WidgetWall: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        VStack(spacing: 20) {
            if let s = store.shown {
                face(Glance(at: s.at + 240, state: s, heard: s.at))
                LargeFace(glance: Glance(at: s.at + 240, state: s, heard: s.at)) { AgainFace() } key: { ActFace(act: $0) }
                    .background(WideForest(time: s.timeOfDay, tall: true)).frame(width: 364, height: 382).clipShape(RoundedRectangle(cornerRadius: 24))
                face(Glance(at: s.at + 7500, state: s, heard: s.at, reached: false))
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("wall")
    }
    private func face(_ g: Glance) -> some View {
        MediumFace(glance: g) { AgainFace() }.background(WideForest(time: g.state?.timeOfDay ?? .night)).frame(width: 364, height: 170).clipShape(RoundedRectangle(cornerRadius: 24))
    }
}
#endif
