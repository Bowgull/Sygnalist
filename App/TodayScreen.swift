import SwiftUI
import SygnalistCore

/// What needs him, in the order Core gives it.
struct TodayList: View {
    var state: MacState
    @EnvironmentObject private var store: Store

    var body: some View {
        let t = state.today(now: store.now, open: store.open)
        LazyVStack(alignment: .leading, spacing: 0) {
            NewsList()
            if let l = store.noticed.first { Noticed(learned: l).id(l.id).transition(.opacity) }
            if let n = t.interview {
                if t.isInterviewDay { Board(at: n.at).frame(maxWidth: .infinity).padding(.bottom, 10) }
                NextUp(interview: n, isToday: t.isInterviewDay)
            }
            ForEach(t.sections(opened: store.opened, pending: store.counting, landed: store.landed, now: store.now)) { s in
                Heading(s.title, s.count > 0 ? s.count : nil)
                ForEach(s.items) { i in
                    row(i)
                    // Rows sit close together. A laid-out card gets a line on both sides.
                    if let n = s.items.firstIndex(of: i).map({ $0 + 1 }), n < s.items.count { if isSlim(i), isSlim(s.items[n]) { Color.clear.frame(height: 8) } else { Gap() } }
                }
            }
        }
        .padding(.bottom, 36)
    }

    @ViewBuilder private func row(_ item: Today.Item) -> some View {
        switch item {
        case .reading(let m): ReadingRow(making: m)
        case .due(let d): DueRow(due: d)
        case .card(let c): CardView(card: c)
        case .folded(let c):
            FoldedRow(id: c.companyKey, logo: c.logo, title: c.kind == .people ? c.companyName : c.who ?? c.title, line: c.foldedLine) {
                store.lay { if c.kind == .people { $0.adder = c.id } else { $0.person = c.id } }
            }
        case .adders(let l): AddersRow(cards: l)
        case .foldedJob(let j):
            FoldedRow(id: "job-" + j.id, logo: j.logo, title: j.role ?? j.company, line: [j.company, j.pay?.isEmpty == false ? Words.pay(j.pay) : nil].compactMap { $0 }.joined(separator: ", "),
                      flag: j.repostLine(now: store.now) ?? (j.cover == true ? "Asks for a cover letter" : nil), flagHot: j.repost != nil) { store.lay { $0.job = j.id } }
        case .after(let c): HowDidItGo(company: c)
        case .landed(let c): Button { store.path.append(c.companyKey) } label: { WorkRow(logo: c.logo, title: c.title, line: c.role ?? "", tag: .sent) }.buttonStyle(RowStyle())
        case .sending(let c): SendingRow(card: c)
        case .making(let m): MakingRow(making: m)
        case .line(let l): LineCard(line: l)
        case .job(let j): Notice(job: j).transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
        }
    }
    private func isSlim(_ item: Today.Item) -> Bool {
        switch item {
        case .card(let c): if case .unread? = c.talkStep { return true }; return c.kind == .resume
        case .after: return false
        default: return true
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
