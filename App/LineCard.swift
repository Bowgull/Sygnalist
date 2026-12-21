import SwiftUI
import SygnalistCore

/// What the Mac is on, and what waits. A tap opens it. Pause is always there; anything that changes the order takes two taps.
struct LineCard: View {
    var line: WorkLine
    @EnvironmentObject private var store: Store
    @State private var open = false
    @State private var row: String?
    @State private var twice = Twice()

    var body: some View {
        let li = store.shown?.linkedinWait, head = line.head(wait: store.shown?.queueWait, linkedin: li)
        VStack(alignment: .leading, spacing: 0) {
            Side(spacing: 10) {
                Button { Buzz.key(); move { open.toggle(); row = nil } } label: {
                    HStack(spacing: 10) {
                        if line.running == nil, line.paused { IconView(.pause).foregroundColor(Look.lilac).frame(width: 40, height: 40) } else { Logo(named: (line.running ?? line.waiting.first)?.logo) }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(head.title).font(.rf(16, .bold)).foregroundColor(Look.cream)
                            Text(head.line).font(.rf(14, .medium)).foregroundColor(Look.lilac)
                        }
                        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        IconView(.next, size: 16).foregroundColor(Look.lilac).rotationEffect(.degrees(open ? 90 : 0))
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityValue(open ? "Open" : "Folded").accessibilityIdentifier("line")
                Button { twice.off(); store.tap(.line(line.paused ? .start : .pause)) } label: { HStack(spacing: 6) { IconView(line.paused ? .start : .pause); Text(line.paused ? "Start" : "Pause").fixedSize() } }
                    .buttonStyle(KeyStyle(kind: line.paused ? .leaf : .no)).accessibilityIdentifier("line-pause")
            }
            if let r = line.running {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    GeometryReader { g in ZStack(alignment: .leading) { Color(hex: 0x3A3868); Color(hex: 0xFF8268).frame(width: g.size.width * r.part(now: store.now)) } }
                        .frame(height: 4).clipShape(Capsule())
                }
                .padding(.top, 10).accessibilityHidden(true)
            }
            if open {
                if let r = line.running, !line.stopping {
                    key("stop" + r.id, "Stop this one", armed: "Tap again to stop", icon: .x, kind: .no) { store.tap(.line(.stop, r)) }.padding(.top, 12)
                }
                ForEach(Array(line.waiting.enumerated()), id: \.element.id) { i, r in waiting(i, r, li) }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x1A1B3E).opacity(0.88)))
        .task(id: twice) {          // an armed key lets go by itself
            guard twice.key != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(Twice.holds * 1e9))
            if !Task.isCancelled { twice.off() }
        }
    }

    @ViewBuilder private func waiting(_ i: Int, _ r: WorkLine.Row, _ li: String?) -> some View {
        let on = row == r.id
        Rectangle().fill(Look.line).frame(height: 1).padding(.top, 8)
        Button { Buzz.key(); twice.off(); move { row = on ? nil : r.id } } label: {
            HStack(spacing: 10) {
                Text("\(i + 1)").font(.rf(15, .bold)).foregroundColor(Look.lilac).frame(minWidth: 12)
                Logo(named: r.logo, size: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(r.words).font(.rf(16, .bold)).foregroundColor(Look.cream)
                    let sub = line.line(r, linkedin: li)
                    if !sub.isEmpty { Text(sub).font(.rf(14, .medium)).foregroundColor(Look.lilac) }
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 44).padding(.top, 8).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityValue(on ? "Open" : "").accessibilityIdentifier("line-row-\(i + 1)")
        if on, !r.id.hasPrefix("tap-") {        // one the Mac hasn't put in line yet can't be moved
            Side(spacing: 10) {
                if i > 0 { key("up" + r.id, "Do next", armed: "Tap again", icon: .up, kind: .leaf) { row = nil; store.tap(.line(.next, r)) } }
                key("out" + r.id, "Take out", armed: "Tap again", icon: .x, kind: .no) { row = nil; store.tap(.line(.out, r)) }
            }
            .padding(.top, 8)
        }
    }

    private func key(_ id: String, _ word: String, armed: String, icon: Icon, kind: KeyStyle.Kind, _ run: @escaping () -> Void) -> some View {
        let on = twice.isArmed(id, at: Date())
        return Button { if twice.tap(id, at: Date()) { move(run) } else { Buzz.key() } } label: { HStack(spacing: 8) { if !on { IconView(icon) }; Text(on ? armed : word) } }
            .buttonStyle(KeyStyle(kind: kind, wide: true)).accessibilityIdentifier("line-" + word.lowercased().replacingOccurrences(of: " ", with: "-"))
    }
    private func move(_ change: () -> Void) { withAnimation(UIStill.on ? nil : Look.arrive, change) }
}
