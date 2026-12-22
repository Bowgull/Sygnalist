import SwiftUI
import SygnalistCore

/// Parchment from the bottom of the screen. A swipe down puts it away.
struct TrayView: View {
    var tray: Tray
    @EnvironmentObject private var store: Store
    var body: some View {
        if case .prep(let key, let start) = tray {
            PrepTray(key: key, start: start)
                .background(Look.parchment.ignoresSafeArea())
                .presentationDetents([.large]).presentationDragIndicator(.visible)
                .trayLook()
        } else { plain }
    }
    private var plain: some View {
        Group {
            switch tray {
            case .ask(let card, let key, let name): AskTray(card: card, key: key, name: name)
            case .change(let id, let start):
                if let c = store.shown?.needs.first(where: { $0.id == id }) {
                    EditTray(title: c.who ?? c.title, start: start ?? c.draft ?? "", label: "Your message") { store.tap(.change(c, to: $0)) }
                } else { Gone() }
            case .questions(let id): if let c = store.shown?.needs.first(where: { $0.id == id }), c.answers?.isEmpty == false { QuestionsTray(card: c) } else { Gone() }
            case .paper(let named, let title): PaperTray(named: named, title: title)
            case .time(let key): if let c = store.shown?.company(key, at: store.now), c.number > 0 { TimeTray(company: c) } else { Gone() }
            case .prep: EmptyView()
            case .due(let id): if let d = store.shown?.due.first(where: { $0.id == id }) { DueTray(due: d) } else { Gone() }
            case .cover(let id): if let c = store.shown?.needs.first(where: { $0.id == id }), c.cover != nil { CoverTray(card: c) } else { Gone() }
            case .addInterview: AddInterviewTray()
            case .stuck(let id): if id == "chrome" { ChromeTray() } else { StuckTray(id: id) }
            }
        }
        .foregroundColor(Look.ink).padding(.horizontal, 16).padding(.top, 26).padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Look.parchment.ignoresSafeArea())
        .presentationDetents(detents).presentationDragIndicator(.visible)
        .trayLook()
    }
    private var detents: Set<PresentationDetent> {
        switch tray {
        case .paper, .questions, .cover, .addInterview: return [.large]
        default: return [.fraction(0.74), .large]
        }
    }
}

private extension View {
    @ViewBuilder func trayLook() -> some View {
        #if os(iOS)
        self.presentationCornerRadius(20).presentationBackground(Look.parchment)
        #else
        self
        #endif
    }
}

struct TrayTitle<Mark: View>: View {
    var text: String
    @ViewBuilder var mark: Mark
    var body: some View {
        HStack(spacing: 10) { mark; Text(text).font(.rf(20, .heavy)).frame(maxWidth: .infinity, alignment: .leading) }.padding(.bottom, 10).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

/// What it was about has moved on while the tray was open.
struct Gone: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { Text("That one is done.").font(.rf(17)).task { try? await Task.sleep(nanoseconds: 900_000_000); dismiss() } }
}

/// Title on the left, Close on the right.
struct TrayTop: View {
    var text: String
    var icon: Icon
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        HStack {
            TrayTitle(text: text) { IconView(icon) }
            Button { dismiss() } label: { HStack(spacing: 6) { IconView(.x); Text("Close").fixedSize() } }.buttonStyle(KeyStyle(kind: .no)).accessibilityIdentifier("close")
        }
    }
}

/// Every answer on one sheet, the ones the Mac isn't sure of first. One gold key says yes to all of it.
struct QuestionsTray: View {
    @State private var sheet: Questions
    @FocusState private var typing: Int?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    init(card: Card) { _sheet = State(initialValue: Questions(card)) }

    var body: some View {
        let answers = sheet.card.answers ?? []
        VStack(spacing: 0) {
            TrayTop(text: sheet.card.title, icon: .pen)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(sheet.order, id: \.self) { i in
                        let a = answers[i], unsure = !a.isSure
                        VStack(alignment: .leading, spacing: 0) {
                            Text(a.q).font(.rf(14, .semibold)).foregroundColor(Look.brown)
                            control(i, a)
                            if let hint = sheet.hint(i) { Text(hint).font(.rf(13, .semibold)).foregroundColor(Look.rust).padding(.top, 6) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        .background { if unsure { RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0xFFF3D6)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Look.rust, lineWidth: 2)) } }
                        .overlay(alignment: .bottom) { if !unsure, i != sheet.order.last { Color(hex: 0xCDB487).frame(height: 1) } }
                        .padding(.bottom, unsure ? 10 : 0)
                    }
                }
                .padding(.bottom, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            if !sheet.isDone {
                Button { store.tap(.okAnswers(sheet)); dismiss() } label: { HStack(spacing: 8) { IconView(.check); Text(answers.count == 1 ? "This is right" : "These are right") } }
                    .buttonStyle(KeyStyle(kind: .gold, wide: true)).disabled(Tap.okAnswers(sheet) == nil).padding(.top, 8).accessibilityIdentifier("these-are-right")
            }
        }
        .interactiveDismissDisabled(!sheet.typed.isEmpty)       // a swipe never loses what he typed
    }

    @ViewBuilder private func control(_ i: Int, _ a: Card.Answer) -> some View {
        let now = sheet.now(i)
        switch sheet.way(i) {
        case .keys:
            Side(spacing: 8) {
                ForEach(a.pick, id: \.self) { c in
                    let on = sheet.isPicked(i, c)
                    Button { Buzz.turn(); sheet.pick(i, c) } label: { HStack(spacing: 6) { if on { IconView(.check, size: 18) }; Text(c).lineLimit(1).minimumScaleFactor(0.75) } }
                        .buttonStyle(ChoiceStyle(on: on)).accessibilityAddTraits(on ? .isSelected : []).accessibilityLabel(c).accessibilityHint(a.q)
                }
                if a.loose {
                    Button { write(i) } label: { IconView(.pen) }.buttonStyle(ChoiceStyle(on: false, small: true)).accessibilityLabel("Write my own answer: " + a.q)
                }
            }
            .padding(.top, 8)
        case .menu:
            Menu {
                Picker(a.q, selection: Binding(get: { now }, set: { Buzz.turn(); sheet.pick(i, $0) })) { ForEach(a.pick, id: \.self) { Text($0).tag($0) } }
            } label: {
                HStack { Text(a.pick.contains(now) ? now : "Pick one").font(.rf(16, .bold)).multilineTextAlignment(.leading); Spacer(); IconView(.next, size: 18).rotationEffect(.degrees(90)) }
                    .foregroundColor(Look.ink).padding(.horizontal, 12).frame(minHeight: 46).background(ChoiceFace(on: false))
            }
            .accessibilityLabel(a.q).accessibilityValue(a.pick.contains(now) ? now : "Pick one").accessibilityIdentifier("menu-\(i)").padding(.top, 8)
        case .line:
            Button { write(i) } label: {
                HStack(spacing: 10) { Text(now).font(.rf(17, .bold)).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); IconView(.pen) }.frame(minHeight: 44)
            }
            .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityHint("Changes it")
        case .write:
            TextField("", text: Binding(get: { now }, set: { sheet.type(i, $0) }), axis: .vertical).lineLimit(2...8).focused($typing, equals: i)
                .font(.rf(16)).padding(10).background(RoundedRectangle(cornerRadius: 10).fill(Look.card)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.rust, lineWidth: 2))
                .accessibilityLabel(a.q).accessibilityIdentifier("write-\(i)").padding(.top, 8)
        }
    }
    private func write(_ i: Int) { Buzz.key(); sheet.write(i); typing = i }
}

/// A choice from their form. Green and ticked when it is his.
struct ChoiceStyle: ButtonStyle {
    var on: Bool
    var small = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.rf(16, .bold)).foregroundColor(on ? Color(hex: 0x123F20) : Look.ink)
            .padding(.horizontal, small ? 0 : 10).frame(minWidth: 44, maxWidth: small ? 44 : .infinity, minHeight: 44)
            .background(ChoiceFace(on: on, dashed: small)).contentShape(Rectangle()).opacity(configuration.isPressed ? 0.7 : 1)
    }
}
struct ChoiceFace: View {
    var on: Bool
    var dashed = false
    var body: some View {
        RoundedRectangle(cornerRadius: 10).fill(on ? Color(hex: 0xBFE6CB) : dashed ? .clear : Color(hex: 0xFFF9EA))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Look.yes : Color(hex: 0xA98A57), style: StrokeStyle(lineWidth: 2, dash: dashed ? [5, 4] : [])))
    }
}

struct EditTray: View {
    var title: String
    var start: String
    var label: String
    var save: (String) -> Void
    @State private var text = ""
    @FocusState private var typing: Bool
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TrayTitle(text: title) { IconView(.pen) }
            TextEditor(text: $text).focused($typing).font(.rf(16)).scrollContentBackground(.hidden).padding(6).frame(minHeight: 120)
                .background(RoundedRectangle(cornerRadius: 10).fill(Look.card)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.rust, lineWidth: 2))
                .accessibilityLabel(label).accessibilityIdentifier("edit")
            Side {
                Button { save(text); dismiss() } label: { HStack(spacing: 8) { IconView(.check); Text("Save") } }.buttonStyle(KeyStyle(kind: .gold, wide: true))
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text == start)
                Button { dismiss() } label: { HStack(spacing: 8) { IconView(.x); Text("Cancel") } }.buttonStyle(KeyStyle(kind: .no))
            }
            .padding(.top, 10)
        }
        .onAppear { text = start; typing = true }
        .interactiveDismissDisabled(!text.isEmpty && text != start)          // a swipe never loses what he typed
    }
}

/// The talk about one company. It is the same talk from any of its cards.
struct AskTray: View {
    var card: String?
    var key: String
    var name: String
    @State private var text = ""
    @FocusState private var typing: Bool
    @EnvironmentObject private var store: Store
    var body: some View {
        let rows = Array((store.shown?.talks[key] ?? []).enumerated()), c = card.flatMap { id in store.shown?.needs.first { $0.id == id } }
        VStack(alignment: .leading, spacing: 0) {
            TrayTitle(text: name) { TalkBubble() }
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(rows, id: \.offset) { i, r in
                            if r.isHis {
                                Text(r.text).font(.rf(15)).padding(.horizontal, 10).padding(.vertical, 6).background(RoundedRectangle(cornerRadius: 10).fill(Look.peek)).frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 40)
                                    .accessibilityLabel("You: " + r.text)
                            } else { claude(r, last: i == rows.count - 1, card: c) }
                        }
                        if rows.last?.element.isHis == true { BusyKey(text: "Working on it") }
                        Color.clear.frame(height: 1).id("end")
                    }
                }
                .onAppear { reader.scrollTo("end") }
                .onChange(of: rows.count) { _ in withAnimation(UIStill.on ? nil : Look.arrive) { reader.scrollTo("end") } }
            }
            HStack(spacing: 6) {
                TextField("", text: $text, prompt: Text("Say more").foregroundColor(Look.brown)).focused($typing).font(.rf(16)).submitLabel(.send).onSubmit(send)
                    .accessibilityLabel("Ask Claude about " + name).accessibilityIdentifier("say")
                Button(action: send) { IconView(.send).frame(width: 44, height: 44) }.foregroundColor(Look.rust).accessibilityLabel("Send to Claude")
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.leading, 12).background(RoundedRectangle(cornerRadius: 10).fill(Look.card)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xCDB487), lineWidth: 2)).padding(.top, 8)
        }
        .onAppear { if rows.isEmpty { typing = true } }
    }
    private func send() {
        guard let tap = Tap.ask(text, card: card, company: name) else { return }
        store.tap(tap); text = ""
    }
    private func claude(_ r: TalkRow, last: Bool, card c: Card?) -> some View {
        // A line he can use as his message, when that is what he asked for.
        let draft = c?.draft != nil && r.on == c?.id && r.failed != true && r.say != true
        return VStack(alignment: .leading, spacing: 2) {
            Text(draft ? "Claude, new draft" : "Claude").font(.rf(14, .semibold)).foregroundColor(Look.plum)
            Text(r.text).font(.rf(15)).textSelection(.enabled)
            if draft, last, let c { Button { store.tap(.change(c, to: r.text)); store.tray = nil } label: { HStack(spacing: 8) { IconView(.check); Text("Use this") } }.buttonStyle(KeyStyle(kind: .gold, wide: true)).padding(.top, 8) }
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Look.card)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.plum, lineWidth: 2)).padding(1)
    }
}

/// The resume's first page. Pinch it, or tap to zoom.
struct PaperTray: View {
    var named: String
    var title: String
    @State private var image: Image?
    @State private var failed = false
    @State private var zoom: CGFloat = 1
    @State private var pinch: CGFloat = 1
    @EnvironmentObject private var store: Store
    var body: some View {
        VStack(spacing: 0) {
            TrayTop(text: title, icon: .file)
            GeometryReader { g in
                ScrollView([.horizontal, .vertical]) {
                    if let image {
                        image.resizable().scaledToFit().frame(width: g.size.width * min(4, max(1, zoom * pinch))).background(Color.white).clipShape(RoundedRectangle(cornerRadius: 8))
                            .onTapGesture { withAnimation(UIStill.on ? nil : Look.arrive) { zoom = zoom > 1 ? 1 : 2.1 } }
                            .accessibilityLabel("Your resume for \(title)").accessibilityHint("Tap to zoom")
                    } else if failed { Text("The Mac couldn't show this one.").font(.rf(17)).frame(width: g.size.width).padding(.top, 40) }
                }
                .simultaneousGesture(MagnificationGesture().onChanged { pinch = $0 }.onEnded { zoom = min(4, max(1, zoom * $0)); pinch = 1 })
            }
        }
        .task { image = await store.picture(named); failed = image == nil }
    }
}

struct TimeTray: View {
    var company: Company
    @State private var at = Date()
    @State private var who = ""
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TrayTitle(text: "\(company.name), interview \(company.number)") { IconView(.clock) }
                DatePicker("When", selection: $at).font(.rf(17, .semibold)).tint(Look.rust).colorScheme(.light)
                Text("With").font(.rf(15, .bold)).foregroundColor(Look.brown).padding(.top, 10)
                TextField("", text: $who).font(.rf(16)).padding(.horizontal, 10).frame(minHeight: 44).background(RoundedRectangle(cornerRadius: 10).fill(Look.card)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.rust, lineWidth: 2)).accessibilityLabel("With")
                Side {
                    Button { store.tap(.time(company, at: at, who: who)); dismiss() } label: { HStack(spacing: 8) { IconView(.check); Text("Save") } }.buttonStyle(KeyStyle(kind: .gold, wide: true))
                    Button { dismiss() } label: { HStack(spacing: 8) { IconView(.x); Text("Cancel") } }.buttonStyle(KeyStyle(kind: .no))
                }
                .padding(.top, 14)
            }
        }
        .onAppear { at = company.current?.at ?? Calendar.current.date(bySetting: .minute, value: 0, of: store.now + 86400) ?? store.now; who = company.current?.who ?? "" }
    }
}
