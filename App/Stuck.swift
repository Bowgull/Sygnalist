import SwiftUI
import SygnalistCore

/// A row the Mac couldn't finish. A tap opens this, never a rerun: why it stopped in the Mac's words, then Open it,
/// Take out (two taps) and Try again only when the Mac says another go can work.
struct StuckTray: View {
    var id: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var twice = Twice()

    private struct Stuck {
        var title: String, logo: String?, why: String, more: [String] = [], gaps: [String] = [], answers: [Card.Answer] = []
        var url: String?, again: Tap?, out: Tap, card: Card?
    }
    private var stuck: Stuck? {
        guard let s = store.shown else { return nil }
        let card = s.needs.first { $0.id == id }
        if let m = s.preparing.first(where: { $0.id == id && $0.hasFailed }) {
            return Stuck(title: m.title, logo: m.logo, why: m.problem, url: card?.url, again: m.canRetry ? .retry(m) : nil, out: .takeOut(m), card: card)
        }
        guard let c = card else { return nil }
        var st = Stuck(title: c.title, logo: c.logo, why: c.note ?? "The Mac stopped here.", gaps: c.gaps ?? [], answers: c.answers ?? [], url: c.url, again: nil, out: .putAway(c, .drop), card: c)
        switch c.applyStep {
        case .stopped(let text, let more, let canRetry, _)?: st.why = text; st.more = more; st.again = canRetry ? Tap.applyForMe(c) : nil
        case .blocked(let b, _)?: st.why = b.says; st.again = b.move == .again ? Tap.applyForMe(c) : nil
        case .applying?: st.why = s.waitReason(linkedin: false) ?? "In line to apply"
        default:
            if case .unread(let why?)? = c.talkStep {
                st.why = why
                st.again = why.range(of: "try again", options: .caseInsensitive) != nil ? Tap.open(c) : nil
            }
        }
        return st
    }

    var body: some View {
        if let st = stuck {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Logo(named: st.logo)
                    Text(st.title).font(.rf(20, .heavy)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                    Button { dismiss() } label: { IconView(.x) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel("Close").accessibilityIdentifier("close")
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        part("Why it stopped")
                        Text(st.why).font(.rf(17, .semibold)).foregroundColor(Color(hex: 0xA3211B)).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("why")
                        ForEach(st.more, id: \.self) { Text($0).font(.rf(15)).padding(.top, 6) }
                        if !st.gaps.isEmpty {
                            part("They want, you don't have")
                            ForEach(Array(st.gaps.enumerated()), id: \.offset) { Text($0.element).font(.rf(15, .medium)).padding(.top, 4).fixedSize(horizontal: false, vertical: true) }
                        }
                        if !st.answers.isEmpty {
                            part("Their questions")
                            ForEach(Array(st.answers.enumerated()), id: \.offset) { _, a in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(a.q).font(.rf(15, .semibold)).foregroundColor(Look.brown)
                                    Text(a.a.nonEmptyText ?? a.guess.nonEmptyText ?? "No answer yet").font(.rf(16, .bold))
                                }
                                .padding(.top, 10).accessibilityElement(children: .combine)
                            }
                            if let c = st.card, c.questionsWord != nil {
                                Button { Buzz.key(); store.tray = .questions(card: c.id) } label: { HStack(spacing: 8) { IconView(.pen); Text("Change the answers") } }
                                    .buttonStyle(KeyStyle(kind: .plate, wide: true)).padding(.top, 12).accessibilityIdentifier("change-answers")
                            }
                        }
                    }
                    .padding(.bottom, 14)
                }
                Side {
                    if let url = st.url { OutLink(url: url) { HStack(spacing: 8) { IconView(.out); Text("Open it") } }.buttonStyle(KeyStyle(kind: .gold, wide: true)).accessibilityIdentifier("open-it") }
                    if let again = st.again {
                        Button { twice.off(); store.tap(again); dismiss() } label: { HStack(spacing: 8) { IconView(.start); Text("Try again") } }
                            .buttonStyle(KeyStyle(kind: .leaf, wide: true)).accessibilityIdentifier("try-again")
                    }
                    let armed = twice.isArmed("out", at: Date())
                    Button {
                        if twice.tap("out", at: Date()) { store.tap(st.out); dismiss() } else { Buzz.key() }
                    } label: { HStack(spacing: 8) { IconView(.x); Text(armed ? "Tap again" : "Take out").lineLimit(1) } }
                        .buttonStyle(KeyStyle(kind: armed ? .rust : .no, wide: st.url == nil && st.again == nil)).accessibilityIdentifier("take-out")
                        .accessibilityHint(armed ? "Tap again to take it out" : "Two taps take it out")
                }
                .padding(.top, 10)
            }
            .foregroundColor(Look.ink)
            .task(id: twice) {
                guard twice.key != nil else { return }
                try? await Task.sleep(nanoseconds: UInt64(Twice.holds * 1e9))
                if !Task.isCancelled { twice.off() }
            }
        } else { Gone() }
    }
    private func part(_ t: String) -> some View { Text(t).font(.rf(15, .bold)).foregroundColor(Look.brown).padding(.top, 18).padding(.bottom, 4) }
}

private extension Optional where Wrapped == String {
    var nonEmptyText: String? { self.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 } }
}

/// The Chrome gate's tray: why the Mac is waiting, that nothing is lost, and one key that makes it try now.
struct ChromeTray: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var sent: String?          // the tap's mark, once pressed
    var body: some View {
        let gate = store.shown?.chrome ?? ChromeGate()
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                IconView(.warn, size: 22).foregroundColor(Color(hex: 0x1A1430)).frame(width: 44, height: 44).background(RoundedRectangle(cornerRadius: 12).fill(Inbox.Lane.stop.colour))
                Text(gate.waiting ? ChromeGate.title : "Chrome").font(.rf(20, .heavy)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                Button { dismiss() } label: { IconView(.x) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel("Close").accessibilityIdentifier("close")
            }
            Text(gate.waiting ? "Why it stopped" : "It's back").font(.rf(15, .bold)).foregroundColor(Look.brown).padding(.top, 22)
            Text(gate.waiting ? gate.line : "Chrome is back. The work goes on by itself.")
                .font(.rf(17, .semibold)).foregroundColor(gate.waiting ? Color(hex: 0xA3211B) : Look.ink).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                .accessibilityIdentifier("why")
            if let since = gate.since, gate.waiting { Text("Since " + Words.clock(since)).font(.rf(15)).foregroundColor(Look.brown).padding(.top, 6) }
            Spacer(minLength: 24)
            if !gate.waiting {
                EmptyView()
            } else if let m = sent, store.waiting.contains(where: { $0.mark == m }) {
                Text("Asking the Mac").font(.rf(16, .bold)).foregroundColor(Look.leaf).frame(maxWidth: .infinity, minHeight: 48).accessibilityIdentifier("chrome-asking")
            } else if sent != nil {
                HStack(spacing: 6) { IconView(.check); Text("The Mac is opening Chrome") }.font(.rf(16, .bold)).foregroundColor(Look.leaf)
                    .frame(maxWidth: .infinity, minHeight: 48).accessibilityElement(children: .combine).accessibilityIdentifier("chrome-asked")
            } else {
                Button { let t = Tap.openChrome(); sent = t.mark; store.tap(t) } label: { HStack(spacing: 8) { IconView(.out); Text("Open Chrome") } }
                    .buttonStyle(KeyStyle(kind: .gold, wide: true)).accessibilityIdentifier("open-chrome")
            }
        }
        .foregroundColor(Look.ink).padding(.top, 10)
    }
}
