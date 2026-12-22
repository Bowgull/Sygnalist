import SwiftUI
import SygnalistCore

/// Today v3: the forest behind the top, one pressing line, Due soon as a strip, Next up laid out, then the lanes.
struct TodayList: View {
    var state: MacState
    @EnvironmentObject private var store: Store
    @State private var openRow: String?
    @State private var shut: [String: Bool] = Dictionary(uniqueKeysWithValues: ["due", "talk", "add", "apply", "stop"].map { ($0, Folds.shut($0)) })
    @State private var allTalk = false
    @State private var addsOpen = false
    @State private var lookOpen = false

    var body: some View {
        let now = store.now, t = state.today(now: now, open: store.open), b = t.inbox(now: now, pending: store.counting, chrome: state.chrome)
        let work: [Today.Item] = store.landed.map(Today.Item.landed) + (t.line.map { [.line($0)] } ?? []) + t.sending.map(Today.Item.sending) + t.making.filter { !$0.hasFailed }.map(Today.Item.making)
        // A plain stack, not a lazy one: the sky band's negative padding and the row swipes need every row laid out.
        VStack(alignment: .leading, spacing: 0) {
          Group {
            SkyBand(time: state.timeOfDay)
            NewsList()
            if let l = store.noticed.first { Noticed(learned: l).id(l.id).transition(.opacity) }
            if let n = t.interview {
                if t.isInterviewDay { Board(at: n.at).frame(maxWidth: .infinity).padding(.bottom, 10) }
                NextUp(interview: n, isToday: t.isInterviewDay)
            }
            if !work.isEmpty { VStack(spacing: 8) { ForEach(work) { item($0) } }.opacity(0.92).padding(.bottom, 18).padding(.top, 6) }
            if let top = b.top { TopLine(text: top, hot: b.hot) }
            if !t.due.isEmpty {
                LaneHeading(key: "due", title: "Due soon", count: t.due.count, colour: Color(hex: 0xF08A5D), icon: .clock, shut: fold("due"))
                if shut["due"] != true { DueStrip(due: t.due).padding(.bottom, 20) }
            }
            ForEach(t.after) { HowDidItGo(company: $0).padding(.bottom, 12) }
            ForEach(t.reading) { ReadingRow(making: $0).padding(.bottom, 10) }
          }
          Group {
            if let n = b.next { NextUpFrame { CardView(card: n) } }
            ForEach(t.prep + t.other) { CardView(card: $0).padding(.bottom, 14) }
            lane(.talk, b.talk.count) {
                let l = allTalk || b.talk.count <= 5 ? b.talk : Array(b.talk.prefix(4))
                ForEach(l) { row($0, .talk) }
                if l.count < b.talk.count { more("Show \(b.talk.count - l.count) more", "show-all") { allTalk = true } }
            }
            lane(.add, b.add.count) {
                if addsOpen || b.add.count == 1 {
                    ForEach(b.add) { row($0, .add) }
                    if b.add.count > 1 { more("Fold them up", "adds-fold") { addsOpen = false } }
                } else { StackRow(cards: b.add, title: "\(b.add.count) companies", line: adders(b.add), id: "adders") { addsOpen = true } }
            }
            lane(.apply, b.ready.count + b.look.count) {
                ForEach(b.ready) { row($0, .apply) }
                if lookOpen { ForEach(b.look) { row($0, .apply) }; more("Fold them up", "look-fold") { lookOpen = false } }
                else if !b.look.isEmpty { StackRow(cards: b.look, title: "\(b.look.count) need a look", line: "Questions, sign-ins and checks", id: "need-a-look") { lookOpen = true } }
            }
            lane(.stop, b.stuck) {
                if let gate = b.chrome {
                    InboxRow(id: "chrome", logo: nil, badge: .stopped, colour: Inbox.Lane.stop.colour, name: ChromeGate.title, why: gate.line, bad: true, lines: 3) {
                        Buzz.key(); store.tray = .stuck(id: "chrome")
                    }
                }
                ForEach(b.stopped) { m in
                    if let tap = store.pending(m.id) { GoneRow(logo: m.logo, name: m.title, tap: tap) } else {
                        InboxRow(id: m.id, logo: m.logo, badge: .stopped, colour: Inbox.Lane.stop.colour, name: m.title, why: m.problem, bad: true,
                                 later: .takeOut(m, .later), out: .takeOut(m)) { Buzz.key(); store.tray = .stuck(id: m.id) }
                    }
                }
            }
          }
          Group {
            if b.isEmpty, t.reading.isEmpty, t.after.isEmpty, t.prep.isEmpty, t.other.isEmpty {
                Text("Nothing needs you right now.").font(.rf(17)).foregroundColor(Look.lilac).padding(.vertical, 18).accessibilityIdentifier("calm")
            }
            if !t.jobs.isEmpty {
                Heading("New jobs", t.jobs.count)
                let laid = Today.laidOut(t.jobs.map(\.id), opened: store.opened.job)
                ForEach(t.jobs) { j in
                    if j.id == laid { Notice(job: j).transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity))) }
                    else {
                        FoldedRow(id: "job-" + j.id, logo: j.logo, title: j.role ?? j.company, line: [j.company, j.pay?.isEmpty == false ? Words.pay(j.pay) : nil].compactMap { $0 }.joined(separator: ", "),
                                  flag: j.repostLine(now: now) ?? (j.cover == true ? "Asks for a cover letter" : nil), flagHot: j.repost != nil) { store.lay { $0.job = j.id } }
                            .padding(.bottom, 8)
                    }
                }
            }
          }
        }
        .padding(.bottom, 36)
    }

    private func fold(_ k: String) -> Binding<Bool> { Binding(get: { shut[k] ?? false }, set: { shut[k] = $0 }) }
    @ViewBuilder private func lane<Rows: View>(_ l: Inbox.Lane, _ n: Int, @ViewBuilder rows: () -> Rows) -> some View {
        if n > 0 {
            LaneHeading(key: l.rawValue, title: l.title, count: n, colour: l.colour, icon: l.icon, shut: fold(l.rawValue))
            if shut[l.rawValue] != true { rows() }
            Color.clear.frame(height: 10)
        }
    }
    /// A row, or the whole card once he opens it, or what's happening to it while its ten seconds run.
    @ViewBuilder private func row(_ c: Card, _ l: Inbox.Lane) -> some View {
        if let tap = store.pending(c.id), tap.path == "act" { GoneRow(logo: c.logo, name: name(c), tap: tap) }
        else if openRow == c.id || store.pending(c.id) != nil || c.send?.state != nil || store.open?.id == c.id {
            CardView(card: c).padding(.bottom, 14).transition(.opacity)
        } else {
            let why = Inbox.why(c), unread: Bool = { if case .unread? = c.talkStep { return true }; return false }()
            InboxRow(id: c.companyKey, logo: c.logo, badge: Inbox.badge(c), colour: l.colour, name: name(c), why: why.text, bad: why.bad, lit: unread,
                     ago: [.reply, .accepted, .invite, .followup].contains(c.kind) ? ago(c.at) : nil, later: .putAway(c, .later), out: .putAway(c, .drop)) {
                Buzz.key()
                if case .unread(_?)? = c.talkStep { store.tray = .stuck(id: c.id) }
                else if unread { store.tap(.open(c)) }
                else { withAnimation(UIStill.on ? nil : Look.arrive) { openRow = c.id; if c.kind == .resume { store.open = (c.id, c.group) } } }
            }
        }
    }
    private func name(_ c: Card) -> String { c.kind == .people || c.kind == .resume ? c.companyName : store.person(c).name }
    private func adders(_ l: [Card]) -> String {
        let firsts = l.prefix(3).compactMap { ($0.people ?? []).first { $0.state != "no" }.map { Words.first($0.name) } }
        return firsts.isEmpty ? "People to add" : firsts.joined(separator: ", ") + (l.count > 3 ? " and more to add" : " to add")
    }
    private func ago(_ ms: Double?) -> String? {
        guard let ms else { return nil }
        let m = store.now.timeIntervalSince1970 / 60 - ms / 60000
        return m < 60 ? "\(max(1, Int(m)))m" : m < 1440 ? "\(Int(m / 60))h" : "\(Int(m / 1440))d"
    }
    private func more(_ t: String, _ id: String, _ go: @escaping () -> Void) -> some View {
        Button { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { go() } } label: { Text(t).font(.rf(15, .bold)).foregroundColor(Look.lilac).frame(maxWidth: .infinity, minHeight: 44) }
            .buttonStyle(RowStyle()).accessibilityIdentifier(id)
    }
    @ViewBuilder private func item(_ i: Today.Item) -> some View {
        switch i {
        case .landed(let c): Button { store.path.append(c.companyKey) } label: { WorkRow(logo: c.logo, title: c.title, line: c.role ?? "", tag: .sent) }.buttonStyle(RowStyle())
        case .sending(let c): SendingRow(card: c)
        case .making(let m): MakingRow(making: m)
        case .line(let l): LineCard(line: l)
        default: EmptyView()
        }
    }
}

/// Many logos stacked into one row. A tap opens them.
struct StackRow: View {
    var cards: [Card]
    var title: String
    var line: String
    var id: String
    var tap: () -> Void
    var body: some View {
        Button { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { tap() } } label: {
            HStack(spacing: 12) {
                HStack(spacing: -12) { ForEach(cards.prefix(5)) { Logo(named: $0.logo, size: 34).overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.parchment, lineWidth: 2.5)) } }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.rf(17, .bold))
                    Text(line).font(.rf(15)).foregroundColor(Look.brown).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                IconView(.next, size: 16).foregroundColor(Look.brown)
            }
            .foregroundColor(Look.ink).padding(.horizontal, 12).frame(minHeight: 64).background(RoundedRectangle(cornerRadius: 14).fill(Look.parchment))
        }
        .buttonStyle(RowStyle()).padding(.bottom, 10).accessibilityElement(children: .combine).accessibilityIdentifier(id)
    }
}

/// The top Yapping row, laid out in a gold frame with its "Next up" tab.
struct NextUpFrame<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(.horizontal, 14).padding(.top, 16).padding(.bottom, 14)
            .background(RoundedRectangle(cornerRadius: 16).fill(Look.night).shadow(color: Look.gold.opacity(0.12), radius: 15, y: 10).overlay(RoundedRectangle(cornerRadius: 16).fill(Look.gold.opacity(0.07))))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Look.gold, lineWidth: 2.5))
            .overlay(alignment: .topLeading) {
                HStack(spacing: 6) { IconView(.go, size: 15); Text("Next up").font(.rf(14, .heavy)) }
                    .foregroundColor(Look.goldInk).padding(.horizontal, 12).frame(height: 28)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Look.gold)).offset(x: 14, y: -14)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("next-up")
            }
            .padding(.top, 22).padding(.bottom, 26)
    }
}

/// Due soon, one strip of cards that scrolls sideways, the closest first.
struct DueStrip: View {
    var due: [Due]
    @EnvironmentObject private var store: Store
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) { ForEach(due) { DueChip(due: $0) } }.padding(.horizontal, 20).padding(.vertical, 2)
        }
        .padding(.horizontal, -20)
    }
}
struct DueChip: View {
    var due: Due
    @EnvironmentObject private var store: Store
    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { _ in
            let u = due.urgency(store.now)
            Button { Buzz.key(); store.tray = .due(id: due.id) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(due.left(store.now)).font(.rf(15, .bold)).foregroundColor(DueRow.ink(u)).frame(maxWidth: .infinity, alignment: .trailing)
                    HStack(alignment: .top, spacing: 8) {
                        Logo(named: due.logo, size: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(due.name).font(.rf(16, .bold)).lineLimit(1)
                            Text(due.what).font(.rf(14)).foregroundColor(Look.brown).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .foregroundColor(Look.ink).padding(12).frame(width: 168, alignment: .topLeading).frame(minHeight: 110, alignment: .top)
                .background(RoundedRectangle(cornerRadius: 12).fill(Look.parchment))
                .overlay { if u >= .today { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0xB8431E), lineWidth: 3) } }
            }
            .buttonStyle(RowStyle())
            .accessibilityElement(children: .combine).accessibilityLabel("\(due.name), \(due.what), due in \(due.left(store.now))").accessibilityIdentifier("due-" + due.id)
        }
    }
}

/// One line that lays its card out.
struct FoldedRow: View {
    var id: String
    var logo: String?
    var title: String
    var line: String
    var flag: String? = nil          // reposted, or a cover letter: one more short line
    var flagHot = false
    var tap: () -> Void
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        Button(action: tap) {
            Sheet(padding: 10) {
                HStack(spacing: 10) {
                    Logo(named: logo)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.rf(17, .bold))
                        if !line.isEmpty { Text(line).font(.rf(15)).foregroundColor(Look.brown).lineLimit(size.isAccessibilitySize ? 3 : 1) }
                        if let flag { Text(flag).font(.rf(15, .bold)).foregroundColor(flagHot ? Color(hex: 0xA3361A) : Look.wood).lineLimit(size.isAccessibilitySize ? 3 : 1) }
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    IconView(.next, size: 16).foregroundColor(Look.brown)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("folded-" + id)
    }
}

/// Every company with people to add, as one row of logos.
struct AddersRow: View {
    var cards: [Card]
    @EnvironmentObject private var store: Store
    var body: some View {
        Button { store.lay { $0.adders = true } } label: {
            Sheet(padding: 10) {
                HStack(spacing: 6) {
                    ForEach(cards.prefix(6)) { Logo(named: $0.logo, size: 34) }
                    if cards.count > 6 { Text("+\(cards.count - 6)").font(.rf(16, .bold)).padding(.leading, 4) }
                    Spacer(minLength: 0)
                    IconView(.next, size: 16).foregroundColor(Look.brown)
                }
                .frame(minHeight: 44)
            }
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .ignore).accessibilityLabel("\(cards.count) companies with people to add").accessibilityAddTraits(.isButton).accessibilityIdentifier("adders")
    }
}

struct Gap: View { var body: some View { Hairline().padding(.vertical, 18) } }

/// Taps that didn't make it. A tap on one puts it away.
struct NewsList: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        ForEach(store.news, id: \.self) { text in
            Button { store.hush(text) } label: {
                HStack(spacing: 10) { Text(text).font(.rf(15, .semibold)).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); IconView(.x, size: 16) }
                    .foregroundColor(.white).padding(10).background(RoundedRectangle(cornerRadius: 10).fill(Look.off))
            }
            .buttonStyle(RowStyle()).padding(.bottom, 8).accessibilityHint("Puts this away")
        }
    }
}

struct Board: View {
    var at: Date
    @EnvironmentObject private var store: Store
    var body: some View {
        TimelineView(.periodic(from: .now, by: 20)) { _ in
            Flap(text: Words.countdown(to: at, now: store.now), size: .big)
                .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 11)
                .background(KeyFace(fill: Color(hex: 0x4A2C16), lip: 5))
        }
        .accessibilityHint("Until the interview")
    }
}

/// The next interview, pinned on top.
struct NextUp: View {
    var interview: Interview
    var isToday: Bool
    @EnvironmentObject private var store: Store
    var body: some View {
        Side {
            Button { Buzz.key(); store.path.append(Company.key(interview.company)) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(interview.company).font(.rf(20, .bold)).foregroundColor(Look.cream)
                    Text(Words.when(interview.at, now: store.now) + (interview.who.map { ", with " + $0 } ?? "")).font(.rf(15, .bold)).foregroundColor(Look.lamp)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(RowStyle()).accessibilityElement(children: .combine)
            if isToday, let join = interview.join { JoinKey(url: join) } else {
                Button { Buzz.key(); store.path.append(Company.key(interview.company)) } label: { HStack(spacing: 6) { IconView(.file); Text("Prep").fixedSize() } }.buttonStyle(KeyStyle(kind: .gold))
            }
        }
        .padding(.bottom, 4)
    }
}

struct JoinKey: View {
    var url: URL
    var body: some View { Link(destination: url) { HStack(spacing: 6) { IconView(.video); Text("Join").fixedSize() } }.buttonStyle(KeyStyle(kind: .gold)) }
}

/// Just after an interview: his notes, then what comes next.
struct HowDidItGo: View {
    var company: Company
    var onPage = false
    @EnvironmentObject private var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !onPage {
                CardHead(key: company.key, logo: company.logo, title: company.name, line: "Interview \(company.number)" + (company.current?.who.map { ", with " + $0 } ?? ""), onPage: false)
            }
            Text("How did it go?").font(.rf(20, .heavy)).foregroundColor(Look.cream).padding(.top, 8).padding(.bottom, 10).accessibilityAddTraits(.isHeader)
            NoteBox(company: company, ink: Look.lilac)
            AfterKeys(company: company) {
                Side {
                    Button { store.tap(.round(company, .next)) } label: { HStack(spacing: 8) { IconView(.plus); Text("Next interview") } }.buttonStyle(KeyStyle(kind: .gold, wide: true)).accessibilityIdentifier("next-interview")
                    Button { store.tap(.round(company, .wait)) } label: { HStack(spacing: 8) { IconView(.clock); Text("Waiting") } }.buttonStyle(KeyStyle(kind: .no))
                }
            }
            .padding(.top, 10)
        }
    }
}

/// The keys after an interview, with "Not moving on" under them. Ten seconds to take that back.
struct AfterKeys<Keys: View>: View {
    var company: Company
    @ViewBuilder var keys: Keys
    @EnvironmentObject private var store: Store
    var body: some View {
        if let tap = store.pending(company.key), tap.path == "round" { Countdown(tap: tap, word: "Leaving") } else {
            VStack(spacing: 4) {
                keys
                Button { store.tap(.moveOff(company)) } label: { HStack(spacing: 5) { IconView(.x, size: 16); Text("Not moving on") } }.buttonStyle(LinkStyle())
            }
        }
    }
}

/// Lined paper. Saved as he types.
struct NoteBox: View {
    var company: Company
    var ink = Look.rust
    @EnvironmentObject private var store: Store
    @State private var text = ""
    @State private var saved = ""
    @FocusState private var typing: Bool
    @ScaledMetric(relativeTo: .body) private var tall: CGFloat = 112

    var body: some View {
        let n = company.number
        VStack(alignment: .leading, spacing: 6) {
            Text("Notes, interview \(n)").font(.rf(15, .bold)).foregroundColor(ink)
            TextEditor(text: $text).focused($typing)
                .font(.rf(17)).foregroundColor(Look.ink).scrollContentBackground(.hidden)
                .padding(.horizontal, 6).frame(minHeight: tall)
                .background(Look.card).clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(alignment: .topLeading) { if text.isEmpty { Text("Write anything").font(.rf(17)).foregroundColor(Look.brown.opacity(0.75)).padding(.horizontal, 11).padding(.top, 8).allowsHitTesting(false).accessibilityHidden(true) } }
                .overlay { if typing { RoundedRectangle(cornerRadius: 4).stroke(Look.gold, lineWidth: 2) } }
                .accessibilityLabel("Your notes for interview \(n)").accessibilityIdentifier("notes")
        }
        .onAppear { text = company.current?.note ?? ""; saved = text }
        .onChange(of: company.current?.note ?? "") { new in if !typing, text == saved { text = new; saved = new } }
        .onChange(of: typing) { if !$0 { save(n) } }
        .onDisappear { save(n) }
        .task(id: text) {
            // A pause in the typing saves it.
            guard text != saved, (try? await Task.sleep(nanoseconds: 900_000_000)) != nil else { return }
            save(n)
        }
    }
    private func save(_ n: Int) {
        guard text != saved else { return }
        saved = text
        store.tap(.note(company, n, text))
    }
}
