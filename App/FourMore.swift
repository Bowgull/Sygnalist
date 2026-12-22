import SwiftUI
import SygnalistCore

// Due soon, an interview added by hand, and the cover letter. Every piece is the app's own: parchment rows, the tray,
// lanterns, the flap board, gold for what he has to do.

/// One thing due. Plain far off, gold-brown in 1 to 3 days, rust with a lit lantern under a day.
struct DueRow: View {
    var due: Due
    var onPage = false
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var glow = false
    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { _ in
            let now = store.now, u = due.urgency(now), hot = u >= .today
            Button { Buzz.key(); store.tray = .due(id: due.id) } label: {
                HStack(spacing: 10) {
                    if !onPage { Logo(named: due.logo) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(onPage ? due.what : due.name).font(.rf(17, .bold))
                        Text(onPage ? Words.longDay(due.at) + ", " + Words.clock(due.at) : due.what).font(.rf(15)).foregroundColor(Look.brown).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        if hot { Lamp(lit: true, scale: 2) }
                        Text(due.left(now)).font(.rf(15, .bold))
                    }
                    .foregroundColor(DueRow.ink(u))
                    IconView(.next, size: 16).foregroundColor(Look.brown)
                }
                .foregroundColor(Look.ink).padding(.horizontal, 10).frame(minHeight: 56)
                .background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment))
                .overlay { if hot { RoundedRectangle(cornerRadius: 10).strokeBorder(Color(hex: 0xB8431E), lineWidth: 3) } }
                .shadow(color: u == .now ? Color(hex: 0xFF8C3C).opacity(glow ? 0.6 : 0.2) : .clear, radius: glow ? 9 : 3)
            }
            .buttonStyle(RowStyle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel([onPage ? nil : due.name, due.what, "due in " + due.left(now)].compactMap { $0 }.joined(separator: ", "))
            .accessibilityIdentifier("due-" + due.id)
            .onAppear { if !still, u == .now { withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { glow = true } } }
        }
    }
    static func ink(_ u: Due.Urgency) -> Color {
        switch u {
        case .calm: return Color(hex: 0x5E4320)
        case .soon: return Color(hex: 0x7A4A00)
        case .today, .now: return Color(hex: 0xA3361A)
        }
    }
}

/// The whole of one due thing: the board counting down, who asked and what they said, then the way to do it, and Done.
struct DueTray: View {
    var due: Due
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { _ in
            let now = store.now, u = due.urgency(now)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Logo(named: due.logo)
                    Text(due.name).font(.rf(20, .heavy)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                    Button { dismiss() } label: { IconView(.x) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel("Close").accessibilityIdentifier("close")
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(due.what).font(.rf(23, .heavy)).padding(.top, 10).padding(.bottom, 14).fixedSize(horizontal: false, vertical: true)
                        Flap(text: due.code ?? due.left(now).uppercased(), size: .big)
                        Text(due.code != nil ? "Works for " + due.left(now) + " more" : "Due " + Words.longDay(due.at) + " at " + Words.clock(due.at))
                            .font(.rf(16, .bold)).foregroundColor(u >= .today ? Color(hex: 0xA3361A) : Look.brown).padding(.top, 12).padding(.bottom, 22)
                        if let from = due.from { Text(from).font(.rf(14, .bold)).foregroundColor(Look.brown) }
                        if let said = due.said { Say(text: said, who: .them) }
                    }
                }
                Side {
                    if let code = due.code {
                        Button {
                            #if os(iOS)
                            UIPasteboard.general.string = code
                            #endif
                            Buzz.went(); copied = true
                        } label: { HStack(spacing: 8) { IconView(copied ? .check : .file); Text(copied ? "Copied" : "Copy the code") } }
                            .buttonStyle(KeyStyle(kind: .gold, wide: true)).accessibilityIdentifier("copy-code")
                    } else if let url = due.url {
                        OutLink(url: url.absoluteString) { HStack(spacing: 8) { IconView(.out); Text("Open it") } }.buttonStyle(KeyStyle(kind: .gold, wide: true))
                    } else {
                        Button { store.tray = .ask(card: nil, key: due.co, name: due.name) } label: { HStack(spacing: 8) { IconView(.pen); Text("Write back") } }.buttonStyle(KeyStyle(kind: .gold, wide: true))
                    }
                    Button { store.tap(.due(due)); dismiss() } label: { HStack(spacing: 8) { IconView(.check); Text("Done") } }.buttonStyle(KeyStyle(kind: .plate)).accessibilityIdentifier("due-done")
                }
                .padding(.top, 10)
            }
        }
    }
}

/// An interview no email told the Mac about. The + beside Interview in Pipeline.
struct AddInterviewTray: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var co = ""
    @State private var who = ""
    @State private var when = Date().addingTimeInterval(86400)
    @State private var picked = false
    @State private var how = Tap.How.video
    @State private var link = ""
    @State private var missed = false
    var body: some View {
        let names = Array(Set((store.shown?.companies(at: store.now) ?? []).map(\.name))).sorted()
        let hits = co.isEmpty ? [] : names.filter { $0.localizedCaseInsensitiveContains(co) && $0 != co }.prefix(4)
        VStack(alignment: .leading, spacing: 0) {
            TrayTop(text: "Add an interview", icon: .clock)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    label("Company")
                    field($co, "Company", bad: missed && co.trimmingCharacters(in: .whitespaces).isEmpty)
                    ForEach(Array(hits), id: \.self) { n in
                        Button { Buzz.key(); co = n } label: { HStack { Text(n).font(.rf(16, .semibold)); Spacer() }.padding(.horizontal, 10).frame(minHeight: 44) }.buttonStyle(RowStyle())
                    }
                    label("With")
                    field($who, "With")
                    label("When")
                    HStack(spacing: 8) {
                        pick(Words.longDay(when), .date, "Day").frame(maxWidth: .infinity)
                        pick(Words.clock(when), .hourAndMinute, "Time").frame(width: 120)
                    }
                    .padding(.top, 4)
                    label("How")
                    HStack(spacing: 8) {
                        ForEach(Tap.How.allCases, id: \.self) { h in
                            Button { Buzz.key(); how = h } label: { Text(h.rawValue).lineLimit(1).minimumScaleFactor(0.75) }.buttonStyle(SlotStyle(on: how == h))
                                .accessibilityAddTraits(how == h ? [.isSelected] : [])
                        }
                    }
                    .padding(.top, 6)
                    if how != .phone { label(how == .video ? "Link" : "Where"); field($link, how == .video ? "Link" : "Where") }
                }
                .padding(.bottom, 14)
            }
            Button {
                guard let t = Tap.addInterview(company: co, who: who, at: when, how: how, link: link) else { Buzz.trouble(); missed = true; return }
                store.tap(t); dismiss(); store.path.removeAll(); store.tab = 1
            } label: { HStack(spacing: 8) { IconView(.check); Text("Add it") } }
                .buttonStyle(KeyStyle(kind: .gold, wide: true)).accessibilityIdentifier("add-it")
        }
        .foregroundColor(Look.ink)
    }
    /// Looks like the other fields. The iPhone's own picker sits on top, see-through, so a tap opens it.
    private func pick(_ shown: String, _ part: DatePickerComponents, _ name: String) -> some View {
        Text(shown).font(.rf(16)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading).padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Look.card))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0xCDB487), lineWidth: 2))
            .accessibilityHidden(true)
            .overlay {
                DatePicker(name, selection: Binding(get: { when }, set: { when = $0; picked = true }), in: Date().addingTimeInterval(-3 * 86400)...Date().addingTimeInterval(180 * 86400), displayedComponents: part)
                    .labelsHidden().scaleEffect(x: 3, y: 1.2).opacity(0.02).clipped().accessibilityLabel(name)
            }
            .clipped()
    }
    private func label(_ t: String) -> some View { Text(t).font(.rf(15, .bold)).foregroundColor(Look.brown).padding(.top, 16) }
    private func field(_ b: Binding<String>, _ name: String, bad: Bool = false) -> some View {
        TextField("", text: b).font(.rf(16)).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(Look.card))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(bad ? Color(hex: 0xC0392B) : Color(hex: 0xCDB487), lineWidth: bad ? 3 : 2))
            .padding(.top, 4).accessibilityLabel(name).accessibilityValue(bad ? "Needed" : "")
    }
}

/// The cover letter on paper, only on a job whose form asks for one. Approve is a yes to these exact words.
struct CoverTray: View {
    var card: Card
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Logo(named: card.logo)
                Text("Cover letter, " + card.title).font(.rf(20, .heavy)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                Button { dismiss() } label: { IconView(.x) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel("Close").accessibilityIdentifier("close")
            }
            .padding(.bottom, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array((card.cover?.text ?? "").components(separatedBy: "\n\n").enumerated()), id: \.offset) { Text($0.element).font(.rf(16)).lineSpacing(5).fixedSize(horizontal: false, vertical: true) }
                }
                .foregroundColor(Color(hex: 0x1D1408)).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0xFFFDF6)).shadow(color: Color(hex: 0x3C280A).opacity(0.18), radius: 7, y: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0xE3D3AE), lineWidth: 1)).padding(2)
                if card.cover?.file == true {
                    Text("The form takes it only as a file, so the Mac can't attach it. Add it yourself when you apply.").font(.rf(15, .semibold)).foregroundColor(Look.rust).padding(.top, 12)
                }
            }
            Side {
                if card.cover?.isApproved != true {
                    Button { store.tap(.coverOK(card)); dismiss() } label: { HStack(spacing: 8) { IconView(.check); Text("Approve") } }
                        .buttonStyle(KeyStyle(kind: .leaf, wide: true)).accessibilityLabel("Approve the cover letter").accessibilityIdentifier("approve-cover")
                }
                Button { store.tray = .ask(card: card.id, key: card.co ?? card.companyKey, name: card.companyName) } label: { HStack(spacing: 8) { IconView(.pen); Text("Change") } }
                    .buttonStyle(KeyStyle(kind: .no)).accessibilityLabel("Change the cover letter")
            }
            .padding(.top, 10)
        }
    }
}
