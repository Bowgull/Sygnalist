import SwiftUI
import SygnalistCore

/// Where the prep tray is: the list to order, one question's card, a story, what to know, or a talk with Claude.
enum PrepPlace: Equatable, Hashable {
    case list(PrepSheet.Part)
    case card(PrepSheet.Part, at: Int)          // at: its place in the pile as it was dealt
    case story(String)
    case know
    case talk(PrepSheet.Part, Int?)
}

extension PrepSheet.Part {
    func heading(_ who: String) -> String {
        switch self {
        case .ask: return "Ask " + who
        case .say: return who + " may ask"
        case .usual: return "The usual ones"
        case .know: return "Before you go in"
        }
    }
    /// What he can ask Claude for on this part. The person's name goes in for "Marcus".
    func chips(_ who: String) -> [String] {
        switch self {
        case .ask: return ["Shorter", "Play " + who, "If he dodges"]
        case .say, .usual: return ["Shorter", "Play " + who, "If he pushes"]
        case .know: return ["Quiz me", "What am I missing?"]
        }
    }
}

/// One interview's prep, read with his own marks.
struct PrepView {
    var sheet: PrepSheet
    var mine: PrepMine
    func count(_ w: PrepSheet.Part) -> Int { sheet.items(w).count }
    func order(_ w: PrepSheet.Part) -> [Int] { mine.order(w, count: count(w)) }
    /// His own question, when he wrote one.
    func question(_ w: PrepSheet.Part, _ i: Int) -> String { mine.question(w, i) ?? sheet.items(w)[i].q }
    func own(_ w: PrepSheet.Part, _ i: Int) -> String? { w == .ask ? nil : mine.own(w, i) }
    func story(_ w: PrepSheet.Part, _ i: Int) -> PrepSheet.Story? { sheet.story(sheet.answer(w, i)?.story) }
    func lead(_ w: PrepSheet.Part, _ i: Int) -> Bool { mine.isLead(w, i, in: sheet) }
}

// MARK: On the company's page

/// The prep, right on the company's page: three of each, then the rest behind a tap.
struct PrepRows: View {
    var company: Company
    var prep: PrepAnswer
    @EnvironmentObject private var store: Store
    var body: some View {
        if let sheet = prep.sheet {
            let v = PrepView(sheet: sheet, mine: prep.mine), who = sheet.who.isEmpty ? (company.current?.who ?? "them") : sheet.who
            VStack(alignment: .leading, spacing: 0) {
                ForEach([PrepSheet.Part.ask, .say, .usual], id: \.self) { w in
                    let o = v.order(w)
                    if !o.isEmpty {
                        Heading(w.heading(who))
                        VStack(spacing: 0) {
                            ForEach(Array(o.prefix(3).enumerated()), id: \.element) { at, i in
                                if at > 0 { Hairline() }
                                Button { open(.card(w, at: at)) } label: { PrepRow(view: v, part: w, i: i, onPaper: false) }.buttonStyle(RowStyle())
                                    .accessibilityIdentifier("prep-\(w.rawValue)-\(at)")
                            }
                            if o.count > 3 {
                                Hairline()
                                Button { open(.list(w)) } label: {
                                    HStack { Text("\(o.count - 3) more").font(.rf(16, .bold)).foregroundColor(Look.lilac); Spacer(); IconView(.next).foregroundColor(Look.lilac) }
                                        .padding(.vertical, 14).frame(minHeight: 44)
                                }
                                .buttonStyle(RowStyle()).accessibilityIdentifier("prep-\(w.rawValue)-more")
                            }
                        }
                        .padding(.bottom, 8)
                    }
                }
                if !sheet.stories.isEmpty {
                    Heading("Your stories")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(sheet.stories) { s in Button { open(.story(s.id)) } label: { StoryCard(story: s) }.buttonStyle(PressStyle()).accessibilityIdentifier("story-" + s.id) }
                        }
                        .padding(.horizontal, 20).padding(.vertical, 6)
                    }
                    .padding(.horizontal, -20).padding(.bottom, 18)
                }
                Button { open(.know) } label: {
                    HStack(spacing: 12) {
                        Face(name: who, said: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(PrepSheet.Part.know.heading(who)).font(.rf(18, .bold))
                            Text(who + " and " + company.name).font(.rf(15))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        IconView(.next).foregroundColor(Look.brown)
                    }
                    .padding(14).background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment)).foregroundColor(Look.ink)
                }
                .buttonStyle(RowStyle()).accessibilityIdentifier("prep-know")
                ClaudeKey { open(.talk(.know, nil)) }.padding(.top, 14)
            }
        }
    }
    private func open(_ p: PrepPlace) { Buzz.key(); store.tray = .prep(company: company.key, start: p) }
}

/// One question in a list: its words, the story it uses, and how ready he is.
struct PrepRow: View {
    var view: PrepView
    var part: PrepSheet.Part
    var i: Int
    var onPaper: Bool
    var angle = false
    var body: some View {
        let n = view.mine.lit(part, i), s = view.story(part, i), lead = view.lead(part, i)
        HStack(alignment: .center, spacing: 12) {
            if lead { Ribbon(on: true, small: true) }
            VStack(alignment: .leading, spacing: 0) {
                Text(view.question(part, i)).font(.rf(18, .bold)).foregroundColor(onPaper ? Look.ink : Look.cream).multilineTextAlignment(.leading)
                if angle, part == .ask, !view.sheet.items(part)[i].angle.isEmpty {
                    Text(view.sheet.items(part)[i].angle).font(.rf(15, .semibold)).foregroundColor(onPaper ? Look.rust : Look.lilac).padding(.top, 6)
                }
                if let s {
                    HStack(spacing: 7) { StoryTile(story: s, size: 22); Text(s.name) }.font(.rf(15, .semibold)).foregroundColor(onPaper ? Look.rust : Look.lilac).padding(.top, 7)
                }
                if n > 0 { Lanterns(n: n).padding(.top, 7) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !onPaper { IconView(.next).foregroundColor(Look.lilac) }
        }
        .padding(.vertical, 14).frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityValue([lead ? "Lead with this" : nil, n > 0 ? "\(n) of 3 lanterns" : nil].compactMap { $0 }.joined(separator: ", "))
    }
}

struct Lanterns: View {
    var n: Int
    var body: some View { HStack(spacing: 3) { ForEach(0..<3, id: \.self) { Lamp(lit: $0 < n, scale: 2) } }.accessibilityLabel("\(n) of 3 lanterns") }
}

/// The gold ribbon: a question he leads with. Off, it is plain paper.
struct Ribbon: View {
    var on: Bool
    var small = false
    var body: some View {
        let shape = Pennant(notch: small ? 5 : 8)
        shape.fill(on ? Look.ribbon : Color(hex: 0xE9D7AE))
            .overlay(shape.stroke(on ? Look.ribbonInk : Look.brass, lineWidth: 2))
            .frame(width: small ? 8 : 22, height: small ? 30 : 46)
            .accessibilityHidden(true)
    }
}
struct Pennant: Shape {
    var notch: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: r.origin); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY - notch)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath()
        return p
    }
}

/// A story's own little sign: its colour and its picture.
struct StoryTile: View {
    var story: PrepSheet.Story
    var size: CGFloat
    var clear = false
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.22).fill(clear ? Color.black.opacity(0.22) : Color(hex: story.hue))
            .overlay(RoundedRectangle(cornerRadius: size * 0.22).strokeBorder(Color.white.opacity(0.18), lineWidth: 2))
            .overlay(SVG(story.icon).stroke(Color(hex: 0xFFF3D6), style: StrokeStyle(lineWidth: 2 * 24 / (size * 0.62), lineCap: .round, lineJoin: .round)).frame(width: size * 0.62, height: size * 0.62))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// One card in the deck of his stories.
struct StoryCard: View {
    var story: PrepSheet.Story
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                StoryTile(story: story, size: 46, clear: true)
                Spacer()
                if !story.number.isEmpty { Text(story.number).font(.system(size: 38, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: 0xFFF3D6)).shadow(color: .black.opacity(0.4), radius: 0, y: 2) }
            }
            .frame(height: 46).padding(.bottom, 28)
            Text(story.name).font(.rf(18, .heavy)).fixedSize(horizontal: false, vertical: true)
            if let last = story.beats.last { Text(last).font(.rf(15)).foregroundColor(Color(hex: 0x5A4526)).lineLimit(3).padding(.top, 7) }
            Spacer(minLength: 0)
        }
        .foregroundColor(Look.ink).padding(14)
        .frame(width: 196, alignment: .leading).frame(minHeight: 206, alignment: .top)
        .background(VStack(spacing: 0) { Color(hex: story.hue).frame(height: 74); Color(hex: 0x120803).frame(height: 3); Look.cream })
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Look.wood, lineWidth: 3))
        .padding(3)
        .accessibilityElement(children: .combine).accessibilityHint("Opens the story")
    }
}

/// Goes down a little when pressed, like the deck's paper cards.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var still
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.offset(y: configuration.isPressed ? 3 : 0).animation(still ? nil : .easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// The lilac key: talk to Claude.
struct ClaudeKey: View {
    var short = false
    var action: () -> Void
    var body: some View {
        Button(action: action) { HStack(spacing: 8) { TalkBubble(); Text(short ? "Claude" : "Talk to Claude").fixedSize() } }
            .buttonStyle(KeyStyle(kind: .claude, wide: true)).accessibilityLabel("Talk to Claude").accessibilityIdentifier("claude")
    }
}

/// Numbers and the words that prove something, marked like a highlighter on paper.
func marked(_ text: String) -> AttributedString {
    var a = AttributedString(text)
    let ns = text as NSString
    let res = [#"\$?\d[\d,]*K?(?: (?:schools|people|clients|weeks|months|events|cards|countries))?"#, #"\b(?:none lost|not one left|half the time|on time)\b"#]
    for p in res {
        guard let re = try? NSRegularExpression(pattern: p) else { continue }
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard let r = Range(m.range, in: text), let lo = AttributedString.Index(r.lowerBound, within: a), let hi = AttributedString.Index(r.upperBound, within: a) else { continue }
            a[lo..<hi].backgroundColor = Color(hex: 0xFFD25E)
            a[lo..<hi].font = .rf(18, .bold)
        }
    }
    return a
}

// MARK: The tray

/// Everything about the prep slides up here. The list to order, one paper card per question, the stories, and Claude.
struct PrepTray: View {
    var key: String
    var start: PrepPlace
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var place: PrepPlace?
    @State private var cameFrom: [PrepPlace] = []
    @State private var dealt: [PrepSheet.Part: [Int]] = [:]
    @State private var long = false
    @State private var editing = false
    @State private var draft = ""
    @State private var twice = Twice(holds: 3)
    @State private var passing: Set<String> = []
    @State private var said = ""
    @State private var tick = 0
    @Environment(\.dynamicTypeSize) private var size
    private func keys(_ n: Int) -> [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 8), count: n) }
    @FocusState private var typing: Bool

    var body: some View {
        let now = place ?? start
        Group {
            if let c = store.shown?.company(key, at: store.now), let a = store.prep(key), let sheet = a.sheet {
                let v = PrepView(sheet: sheet, mine: a.mine), who = sheet.who.isEmpty ? (c.current?.who ?? "them") : sheet.who
                switch now {
                case .list(let w): list(v, w, who).padding(.horizontal, 16).padding(.top, 26)
                case .card(let w, let at): scene { card(v, w, at, who, c) }
                case .story(let k): scene { story(v, k) }
                case .know: scene { know(v, who, c) }
                case .talk(let w, let i): scene { talk(v, w, i, who, c) }
                }
            } else { Gone().padding(26) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundColor(Look.ink)
        .onChange(of: now) { _ in long = false; editing = false; twice.off() }
    }

    private func go(_ p: PrepPlace, keep: Bool = false) {
        Buzz.key()
        if keep { cameFrom.append(place ?? start) }
        withAnimation(still ? nil : Look.arrive) { place = p }
    }
    private func pile(_ v: PrepView, _ w: PrepSheet.Part) -> [Int] {
        // The pile stays as it was dealt while he rates it.
        if let d = dealt[w], d.count == v.count(w) { return d }
        return v.order(w)
    }

    /// The forest behind, going dark, and the parchment on top.
    private func scene<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        content().padding(.horizontal, 16).padding(.top, 26).padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                ZStack {
                    Color(hex: 0x0C0E26)
                    Forest.picture(store.shown?.timeOfDay ?? .night).map { $0.resizable().scaledToFill() }
                    LinearGradient(colors: [Color(hex: 0x0C0E26).opacity(0.5), Color(hex: 0x0C0E26).opacity(0.72)], startPoint: .top, endPoint: .bottom)
                }
                .ignoresSafeArea().accessibilityHidden(true)
            }
    }

    /// Left key, words in the middle, Close on the right.
    private func bar<L: View>(_ text: String, light: Bool, center: Bool = false, @ViewBuilder left: () -> L) -> some View {
        HStack(spacing: 10) {
            left()
            Text(text).font(.rf(20, .heavy)).foregroundColor(light ? Look.cream : Look.ink)
                .frame(maxWidth: .infinity, alignment: center ? .center : .leading).accessibilityAddTraits(.isHeader)
            Button { dismiss() } label: { IconView(.x) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel("Close").accessibilityIdentifier("close")
        }
        .padding(.bottom, 12)
    }
    private func backKey(_ action: @escaping () -> Void, label: String = "Back", icon: Icon = .back) -> some View {
        Button(action: action) { IconView(icon) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel(label)
    }

    // MARK: The whole list, to put in his own order

    @ViewBuilder private func list(_ v: PrepView, _ w: PrepSheet.Part, _ who: String) -> some View {
        let o = v.order(w)
        VStack(spacing: 0) {
            bar(w.heading(who), light: false) { EmptyView() }
            List {
                ForEach(Array(o.enumerated()), id: \.element) { at, i in
                    Button { dealt[w] = o; go(.card(w, at: at)) } label: { PrepRow(view: v, part: w, i: i, onPaper: true, angle: true) }
                        .buttonStyle(RowStyle())
                        .listRowBackground(Look.parchment).listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 8))
                        .listRowSeparatorTint(Color(hex: 0xD9C49A))
                        .accessibilityAction(named: "Move up") { move(v, w, at, by: -1) }
                        .accessibilityAction(named: "Move down") { move(v, w, at, by: 1) }
                        .accessibilityIdentifier("prep-row-\(at)")
                }
                .onMove { from, to in
                    var n = o
                    n.move(fromOffsets: from, toOffset: to)
                    Buzz.key()
                    store.tap(.prepOrder(key, w, n))
                }
            }
            .listStyle(.plain).scrollContentBackground(.hidden)
            #if os(iOS)
            .environment(\.editMode, .constant(.active))
            #endif
        }
    }
    private func move(_ v: PrepView, _ w: PrepSheet.Part, _ at: Int, by: Int) {
        var o = v.order(w)
        guard o.indices.contains(at + by) else { return }
        o.swapAt(at, at + by)
        store.tap(.prepOrder(key, w, o))
    }

    // MARK: One question, one paper card

    @ViewBuilder private func card(_ v: PrepView, _ w: PrepSheet.Part, _ at: Int, _ who: String, _ c: Company) -> some View {
        let o = pile(v, w), at = min(max(at, 0), max(o.count - 1, 0))
        if o.indices.contains(at) { let i = o[at]
            let item = v.sheet.items(w)[i], lit = v.mine.lit(w, i), passKey = "\(w.rawValue):\(i)"
            VStack(spacing: 0) {
                bar("\(at + 1) of \(o.count)", light: true, center: true) { backKey({ go(.list(w)) }, label: "All questions", icon: .more) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if editing && w == .ask { editor(w, i) } else { Text(v.question(w, i)).font(.rf(25, .heavy)).padding(.trailing, 30).fixedSize(horizontal: false, vertical: true) }
                        if editing && w != .ask { editor(w, i).padding(.top, 14) }
                        else if w == .ask {
                            part("What it tells " + who); para(item.tells)
                            part("Then ask"); para(item.then, bold: true)
                        } else if let own = v.own(w, i) {
                            part("Your words"); para(own)
                            if let s = v.story(w, i) { storyBox(s) }
                        } else {
                            let ans = v.sheet.answer(w, i)
                            if let open = ans?.open, !open.isEmpty { part("Open with"); para(open) }
                            if let s = v.story(w, i) { storyBox(s) }
                            if let land = ans?.land, !land.isEmpty { part("Land it"); para(land) }
                            if !item.long.isEmpty {
                                if long || ans == nil { part("The long version"); ForEach(Array(item.long.enumerated()), id: \.offset) { para($0.element) } }
                                else {
                                    Button { Buzz.key(); withAnimation(still ? nil : Look.arrive) { long = true } } label: {
                                        HStack(spacing: 6) { Text("The long version"); IconView(.next) }.font(.rf(16, .bold)).foregroundColor(Look.rust).frame(minHeight: 44)
                                    }
                                    .buttonStyle(RowStyle()).padding(.top, 8)
                                }
                            }
                        }
                        if !editing {
                            HStack(spacing: 10) {
                                Button { draft = w == .ask ? v.question(w, i) : v.own(w, i) ?? [v.sheet.answer(w, i)?.open, v.sheet.answer(w, i)?.land].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " "); twice.off(); Buzz.key(); editing = true } label: {
                                    HStack(spacing: 6) { IconView(.pen, size: 18); Text("Edit") }
                                }
                                .buttonStyle(KeyStyle(kind: .plate, wide: true)).accessibilityIdentifier("edit")
                                if passing.contains(passKey) { BusyKey(text: "Finding a spare") }
                                else {
                                    let armed = tick >= 0 && twice.isArmed(passKey, at: Date())
                                    Button { pass(w, i, passKey) } label: { Text(armed ? "Tap again to pass" : "Pass").lineLimit(1).minimumScaleFactor(0.75) }
                                        .buttonStyle(KeyStyle(kind: armed ? .rust : .plate, wide: true)).accessibilityIdentifier("pass")
                                        .accessibilityHint(armed ? "Tap again to swap in a spare" : "Two taps swap in a spare question")
                                }
                            }
                            .padding(.top, 18)
                        }
                    }
                    .padding(EdgeInsets(top: 20, leading: 18, bottom: 22, trailing: 18))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Look.parchment))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Look.wood, lineWidth: 3))
                    .overlay(alignment: .topTrailing) {
                        let on = v.lead(w, i)
                        Button { ribbon(v, w, i, on: !on) } label: { Ribbon(on: on).padding(EdgeInsets(top: 0, leading: 12, bottom: 4, trailing: 12)).contentShape(Rectangle()) }
                            .buttonStyle(PressStyle()).padding(.trailing, 6).offset(y: -3)
                            .accessibilityLabel("Lead with this").accessibilityAddTraits(on ? [.isSelected] : []).accessibilityIdentifier("ribbon")
                    }
                    .shadow(color: .black.opacity(0.45), radius: 12, y: 10)
                    .padding(4)
                    .id(i)
                }
                .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { g in
                    let dx = g.translation.width, dy = g.translation.height
                    if abs(dx) > 60, abs(dx) > 2 * abs(dy), !editing { step(w, at, by: dx < 0 ? 1 : -1, of: o.count) }
                })
                .accessibilityAction(named: "Next question") { step(w, at, by: 1, of: o.count) }
                .accessibilityAction(named: "Last question") { step(w, at, by: -1, of: o.count) }
                LazyVGrid(columns: keys(size.isAccessibilitySize ? 2 : 4), spacing: 8) {
                    Button { cameFrom = [.card(w, at: at)]; go(.talk(w, i)) } label: { VStack(spacing: 3) { TalkBubble(); Text("Claude") } }
                        .buttonStyle(KeyStyle(kind: .claude, wide: true)).accessibilityLabel("Talk to Claude").accessibilityIdentifier("claude")
                    ForEach(1...3, id: \.self) { n in
                        Button { Buzz.key(); store.tap(.prepLit(key, w, i, n)) } label: {
                            VStack(spacing: 4) { HStack(spacing: 2) { ForEach(0..<n, id: \.self) { _ in Lamp(lit: true, scale: 2) } }; Text(["Shaky", "Close", "Got it"][n - 1]).lineLimit(1).minimumScaleFactor(0.7) }
                        }
                        .buttonStyle(KeyStyle(kind: .plate, lit: lit == n, wide: true))
                        .accessibilityLabel(["Shaky", "Close", "Got it"][n - 1]).accessibilityAddTraits(lit == n ? [.isSelected] : []).accessibilityIdentifier("lit-\(n)")
                    }
                }
                .padding(.top, 10)
            }
            .onAppear { if dealt[w] == nil { dealt[w] = o } }
        }
    }
    private func step(_ w: PrepSheet.Part, _ at: Int, by: Int, of n: Int) {
        guard n > 1 else { return }
        go(.card(w, at: (at + by + n) % n))
    }
    private func part(_ t: String) -> some View { Text(t).font(.rf(15, .bold)).foregroundColor(Look.rust).padding(.top, 20).padding(.bottom, 5).accessibilityAddTraits(.isHeader) }
    private func para(_ t: String, bold: Bool = false) -> some View {
        Text(marked(t)).font(.rf(18, bold ? .bold : .regular)).lineSpacing(4).fixedSize(horizontal: false, vertical: true).padding(.bottom, 10).opacity(t.isEmpty ? 0 : 1)
    }
    private func storyBox(_ s: PrepSheet.Story) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) { StoryTile(story: s, size: 40); Text(s.name).font(.rf(19, .heavy)) }
            Beats(beats: s.beats)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xFFF8E6)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0xDCC698), lineWidth: 2))
        .padding(.top, 18).padding(.horizontal, -6)
    }
    @ViewBuilder private func editor(_ w: PrepSheet.Part, _ i: Int) -> some View {
        VStack(spacing: 0) {
            TextEditor(text: $draft).font(.rf(18, .semibold)).frame(minHeight: 120).padding(8).scrollContentBackground(.hidden)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0xFFF8E6))).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Look.brass, lineWidth: 2))
                .accessibilityLabel(w == .ask ? "Your question" : "Your words").accessibilityIdentifier("words")
            HStack(spacing: 10) {
                Button { Buzz.key(); editing = false } label: { Text("Cancel") }.buttonStyle(KeyStyle(kind: .plate, wide: true))
                Button {
                    let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !t.isEmpty { store.tap(.prepWords(key, w, i, t)) }
                    editing = false
                } label: { Text("Save") }.buttonStyle(KeyStyle(kind: .gold, wide: true)).accessibilityIdentifier("save")
            }
            .padding(.top, 18)
        }
    }
    private func ribbon(_ v: PrepView, _ w: PrepSheet.Part, _ i: Int, on: Bool) {
        Buzz.key()
        store.tap(.prepRibbon(key, w, i, on: on))
        // Where it lands in his order is where the pile has it next time; this card stays in front of him.
    }
    private func pass(_ w: PrepSheet.Part, _ i: Int, _ k: String) {
        let now = Date()
        if twice.tap(k, at: now) {
            Buzz.went(); passing.insert(k)
            store.tap(.prepPass(key, w, i))
            Task { try? await Task.sleep(nanoseconds: 20_000_000_000); passing.remove(k) }
        } else if twice.isArmed(k, at: now) {
            Buzz.key()
            Task { try? await Task.sleep(nanoseconds: 3_050_000_000); tick += 1 }   // redraws once it lets go
        }
    }

    // MARK: One story

    @ViewBuilder private func story(_ v: PrepView, _ k: String) -> some View {
        if let s = v.sheet.story(k) {
            let uses = v.sheet.uses(k), ks = v.sheet.stories.map(\.id)
            VStack(spacing: 0) {
                bar("Your stories", light: true, center: true) { Color.clear.frame(width: 48, height: 48) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 14) { StoryTile(story: s, size: 64); Text(s.name).font(.rf(25, .heavy)).fixedSize(horizontal: false, vertical: true) }.padding(.bottom, 16)
                        Beats(beats: s.beats)
                        if !s.proves.isEmpty { part("What it proves here"); para(s.proves) }
                        if !uses.isEmpty {
                            part("Use it for")
                            ForEach(Array(uses.enumerated()), id: \.offset) { n, u in
                                if n > 0 { Rectangle().fill(Color(hex: 0xD9C49A)).frame(height: 1) }
                                Button { go(.card(u.part, at: pile(v, u.part).firstIndex(of: u.i) ?? 0)) } label: {
                                    HStack { Text(v.question(u.part, u.i)).font(.rf(18, .bold)).multilineTextAlignment(.leading); Spacer(); IconView(.next).foregroundColor(Look.brown) }.padding(.vertical, 12)
                                }
                                .buttonStyle(RowStyle())
                            }
                        }
                    }
                    .padding(EdgeInsets(top: 20, leading: 18, bottom: 22, trailing: 18)).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Look.parchment)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Look.wood, lineWidth: 3)).padding(4)
                }
                if ks.count > 1 {
                    Button { go(.story(ks[((ks.firstIndex(of: k) ?? 0) + 1) % ks.count])) } label: { Text("Next story") }
                        .buttonStyle(KeyStyle(kind: .gold, wide: true)).padding(.top, 10).accessibilityIdentifier("next-story")
                }
            }
        } else { Gone() }
    }

    // MARK: Before you go in

    @ViewBuilder private func know(_ v: PrepView, _ who: String, _ c: Company) -> some View {
        VStack(spacing: 0) {
            bar(PrepSheet.Part.know.heading(who), light: true) { EmptyView() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        Face(name: who, said: true).scaleEffect(64 / 44).frame(width: 70, height: 70)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(who).font(.rf(25, .bold))
                            if let sub = v.sheet.intro?.sub, !sub.isEmpty { Text(sub).font(.rf(15)).foregroundColor(Color(hex: 0xD8D3EE)) }
                        }
                    }
                    if let intro = v.sheet.intro {
                        if !intro.tags.isEmpty {
                            Wrap(spacing: 8) {
                                ForEach(Array(intro.tags.enumerated()), id: \.offset) { n, t in
                                    Text(t).font(.rf(14, .bold)).padding(.horizontal, 12).padding(.vertical, 9)
                                        .foregroundColor(n == 0 ? Look.leafInk : Look.cream)
                                        .background(RoundedRectangle(cornerRadius: 9).fill(n == 0 ? Look.leaf : Color(hex: 0x0C0E26).opacity(0.75)))
                                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(n == 0 ? .clear : Look.lilac.opacity(0.35), lineWidth: 1))
                                }
                            }
                            .padding(.top, 16)
                        }
                        if !intro.first.isEmpty {
                            gold((intro.first.count < 7 ? ["One", "Two", "Three", "Four", "Five", "Six"][intro.first.count - 1] : String(intro.first.count)) + (intro.first.count == 1 ? " thing" : " things") + " for this one")
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(intro.first.enumerated()), id: \.offset) { n, p in
                                    if n > 0 { Rectangle().fill(Color(hex: 0xD9C49A)).frame(height: 1) }
                                    HStack(alignment: .top, spacing: 12) {
                                        Text("\(n + 1)").font(.rf(25, .heavy)).foregroundColor(Look.rust).frame(width: 28, alignment: .leading)
                                        VStack(alignment: .leading, spacing: 2) { Text(p.a).font(.rf(18, .heavy)); Text(marked(p.b)).font(.rf(16)).fixedSize(horizontal: false, vertical: true) }
                                    }
                                    .padding(.vertical, 13).accessibilityElement(children: .combine)
                                }
                            }
                            .padding(.horizontal, 16).padding(.vertical, 4).foregroundColor(Look.ink)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Look.parchment)).overlay(RoundedRectangle(cornerRadius: 14).stroke(Look.wood, lineWidth: 3)).padding(.top, 12)
                        }
                        gold(c.name)
                        HStack(spacing: 14) {
                            Logo(named: c.logo, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                if !intro.co.isEmpty { Text(intro.co).font(.rf(18, .bold)) }
                                if !intro.people.isEmpty { Text(intro.people + " people").font(.rf(15)).foregroundColor(Color(hex: 0xD8D3EE)) }
                            }
                        }
                        .padding(.top, 10)
                        if !intro.path.isEmpty {
                            HStack(alignment: .top, spacing: 0) {
                                ForEach(Array(intro.path.enumerated()), id: \.offset) { n, x in
                                    VStack(spacing: 8) { Lamp(lit: n == 1 || n == 2, scale: 3); Text(x).font(.rf(14, .semibold)).multilineTextAlignment(.center).padding(.horizontal, 4) }
                                        .frame(maxWidth: .infinity)
                                }
                            }
                            .padding(.vertical, 14).background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0x0C0E26).opacity(0.72))).padding(.top, 18)
                            .accessibilityElement(children: .combine).accessibilityLabel("The job, step by step: " + intro.path.joined(separator: ", "))
                        }
                        if !intro.words.isEmpty {
                            gold("Words you will hear")
                            ForEach(Array(intro.words.enumerated()), id: \.offset) { _, p in
                                HStack(spacing: 14) { Text(p.a).font(.rf(17, .heavy)).foregroundColor(Look.rust).frame(width: 76, alignment: .leading); Text(p.b).font(.rf(16)) }
                                    .padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).foregroundColor(Look.ink)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(Look.cream)).padding(.top, 10).accessibilityElement(children: .combine)
                            }
                        }
                    } else {
                        ForEach(Array((v.sheet.groups[.know] ?? []).enumerated()), id: \.offset) { _, g in
                            gold(g.name)
                            ForEach(Array(g.items.enumerated()), id: \.offset) { _, x in
                                Text(x.q).font(.rf(18, .bold)).padding(.top, 10)
                                ForEach(Array(x.long.enumerated()), id: \.offset) { Text($0.element).font(.rf(16)).padding(.top, 4) }
                            }
                        }
                    }
                }
                .foregroundColor(Look.cream).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 12)
            }
            ClaudeKey { cameFrom = [.know]; go(.talk(.know, nil)) }.padding(.top, 10)
        }
    }
    private func gold(_ t: String) -> some View { Text(t).font(.rf(16, .bold)).foregroundColor(Look.lamp).padding(.top, 28).accessibilityAddTraits(.isHeader) }

    // MARK: Talk to Claude about the question in front of him

    @ViewBuilder private func talk(_ v: PrepView, _ w: PrepSheet.Part, _ i: Int?, _ who: String, _ c: Company) -> some View {
        let q = i.map { w.rawValue + ":" + String($0) } ?? w.rawValue
        let rows = Array((store.shown?.talks[key] ?? []).filter { $0.q == q }.enumerated())
        VStack(spacing: 0) {
            bar("Claude", light: true, center: true) {
                backKey({ if let b = cameFrom.popLast(), b != .talk(w, i) { go(b) } else { dismiss() } })
            }
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if let i {
                            if w == .ask { Say(text: v.question(w, i), who: .me).opacity(0.92) }
                            else { HStack(alignment: .bottom, spacing: 10) { Face(name: who, said: true); bubble(v.question(w, i), them: true) }.padding(.top, 8) }
                        }
                        ForEach(rows, id: \.offset) { n, r in
                            if r.isHis { Say(text: r.text, who: .me) }
                            else if let as_ = r.as, !as_.isEmpty { HStack(alignment: .bottom, spacing: 10) { Face(name: as_, said: true); bubble(r.text, them: true) }.padding(.top, 14) }
                            else {
                                HStack(alignment: .bottom, spacing: 10) {
                                    ClaudeFace()
                                    VStack(alignment: .leading, spacing: 12) {
                                        Text(r.text).font(.rf(18)).foregroundColor(Look.claudeInk).textSelection(.enabled)
                                        if r.use == true, let i, w != .ask, w != .know, r.failed != true {
                                            Button { store.tap(.prepWords(key, w, i, r.text)); Buzz.went(); go(.card(w, at: pile(v, w).firstIndex(of: i) ?? 0)) } label: { HStack(spacing: 8) { IconView(.check); Text("Use this") } }
                                                .buttonStyle(KeyStyle(kind: .leaf)).accessibilityIdentifier("use")
                                        }
                                    }
                                    .padding(.horizontal, 16).padding(.vertical, 12).background(SayShape(mine: false).fill(Look.claudeSays))
                                    .accessibilityElement(children: .contain).accessibilityLabel("Claude: " + r.text)
                                }
                                .padding(.top, 14)
                            }
                            if n == rows.count - 1 { Color.clear.frame(height: 1).id("end") }
                        }
                        if rows.last?.element.isHis == true {
                            HStack(alignment: .bottom, spacing: 10) { ClaudeFace(); Dots3().padding(.horizontal, 18).padding(.vertical, 17).background(SayShape(mine: false).fill(Look.claudeSays)) }
                                .padding(.top, 14).accessibilityElement(children: .ignore).accessibilityLabel("Claude is answering")
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                }
                .onAppear { reader.scrollTo("bottom") }
                .onChange(of: rows.count) { _ in withAnimation(still ? nil : Look.arrive) { reader.scrollTo("bottom") } }
            }
            let waiting = rows.last?.element.isHis == true
            LazyVGrid(columns: keys(size.isAccessibilitySize ? 1 : w.chips(who).count), spacing: 8) {
                ForEach(w.chips(who), id: \.self) { chip in
                    Button { send(chip, c, w, i) } label: { Text(chip).lineLimit(1).minimumScaleFactor(0.7) }
                        .buttonStyle(KeyStyle(kind: .plate, wide: true)).disabled(waiting)
                }
            }
            .padding(.top, 10)
            HStack(spacing: 6) {
                TextField("", text: $said, prompt: Text("Say anything").foregroundColor(Look.brown)).focused($typing).font(.rf(16)).submitLabel(.send)
                    .onSubmit { send(said, c, w, i) }.accessibilityLabel("Talk to Claude").accessibilityIdentifier("say")
                Button { send(said, c, w, i) } label: { IconView(.send).frame(width: 44, height: 44) }.foregroundColor(Look.rust).accessibilityLabel("Send to Claude")
                    .disabled(said.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || waiting)
            }
            .padding(.leading, 12).frame(minHeight: 50).background(RoundedRectangle(cornerRadius: 10).fill(Look.card)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0xCDB487), lineWidth: 2)).padding(.top, 10)
        }
    }
    private func bubble(_ t: String, them: Bool) -> some View {
        Text(t).font(.rf(18)).foregroundColor(Look.ink).padding(.horizontal, 16).padding(.vertical, 12).background(SayShape(mine: false).fill(Look.cream)).textSelection(.enabled)
    }
    private func send(_ text: String, _ c: Company, _ w: PrepSheet.Part, _ i: Int?) {
        guard let t = Tap.ask(text, company: c.name, prep: w, i) else { return }
        store.tap(t); said = ""
    }
}

/// The beats of a story, numbered, joined by a dotted thread.
struct Beats: View {
    var beats: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(beats.enumerated()), id: \.offset) { n, b in
                HStack(alignment: .top, spacing: 11) {
                    Text("\(n + 1)").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundColor(Color(hex: 0xFFE7B0))
                        .frame(width: 23, height: 23).background(Circle().fill(Look.wood))
                        .frame(maxHeight: .infinity, alignment: .top)
                        .background(alignment: .top) { if n < beats.count - 1 { Dots(vertical: true).stroke(Look.brass, style: StrokeStyle(lineWidth: 2, dash: [2, 3])).frame(width: 2).padding(.top, 27) } }
                    Text(marked(b)).font(.rf(18)).fixedSize(horizontal: false, vertical: true).padding(.bottom, n < beats.count - 1 ? 12 : 2)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct ClaudeFace: View {
    var body: some View {
        TalkBubble().frame(width: 44, height: 44).background(Circle().fill(Color(hex: 0x2B2358)))
            .overlay(Circle().stroke(Color(hex: 0x0C0E26), lineWidth: 2).padding(-2)).overlay(Circle().stroke(Look.claude, lineWidth: 2).padding(-4)).padding(4)
            .accessibilityHidden(true)
    }
}

/// Three dots while Claude answers. Still when he wants things still.
struct Dots3: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { t in
            let k = Int(t.date.timeIntervalSinceReferenceDate * 5) % 6
            HStack(spacing: 6) { ForEach(0..<3, id: \.self) { n in Circle().fill(Color(hex: 0x6A5AA8)).frame(width: 8, height: 8).opacity(still ? 0.7 : (k / 2 == n ? 1 : 0.35)) } }
        }
    }
}

/// Words that wrap onto the next line when they run out of room.
struct Wrap: Layout {
    var spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, most: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x > 0, x + z.width > w { y += line + spacing; x = 0; line = 0 }
            x += z.width + spacing; line = max(line, z.height); most = max(most, x - spacing)
        }
        return CGSize(width: w.isFinite ? w : most, height: y + line)   // the full width, so placing wraps where measuring did
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, line: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x > b.minX, x + z.width > b.maxX + 0.5 { y += line + spacing; x = b.minX; line = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(z))
            x += z.width + spacing; line = max(line, z.height)
        }
    }
}
