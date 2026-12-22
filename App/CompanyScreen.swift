import SwiftUI
import SygnalistCore

/// One company: where it stands, what is next, then the whole story.
struct CompanyPage: View {
    var company: Company
    @EnvironmentObject private var store: Store

    var body: some View {
        let c = company, now = store.now
        VStack(alignment: .leading, spacing: 0) {
            head
            if !c.stage.isEmpty { Steps(company: c) }
            let due = (store.shown?.due ?? []).filter { $0.co == c.key && $0.isLive(now) }
            if !due.isEmpty { Heading("Due"); VStack(spacing: 8) { ForEach(due) { DueRow(due: $0, onPage: true) } }.padding(.bottom, 8) }
            NewsList()
            if c.number > 0 {
                interview
                // On the day, the prep and notes come straight after the clock. Any other day, what needs an answer does.
                if c.now == .soon, let at = c.current?.at, Words.days(from: now, to: at) == 0 { kit; if !c.needs.isEmpty { Gap() }; asks } else { asks; kit }
                earlier
            } else if c.needs.isEmpty, c.making == nil {
                calm(c.step > 0 && !c.stage.isEmpty ? "Their move. " + (c.stage == "offer" ? "Offer" : c.stage == "confirmed" ? "Confirmed" : "Applied") + (c.at.map { " " + Words.since($0, now: now) + "." } ?? ".") : c.isTalk ? "Their move." : "Nothing to do here right now.")
            } else { asks }
            if !c.folk.isEmpty {
                Heading("People here")
                ForEach(c.folk) { p in PersonRow(name: p.name, title: p.title, stands: p.stands(now), said: p.state != .asked) }
            }
            let story = c.story(now)
            if !story.isEmpty { Heading("So far"); ForEach(story) { StoryRow(moment: $0, last: $0.id == story.last?.id, company: c.name) } }
            Button { store.tray = .ask(card: nil, key: c.key, name: c.name) } label: { HStack(spacing: 6) { TalkBubble(); Text("Ask about " + c.name) } }.buttonStyle(LinkStyle()).padding(.top, 18).accessibilityIdentifier("ask")
        }
        .padding(.bottom, 36)
        .task(id: company.key) {
            // While the page is open: now, then again now and then, sooner while the Mac is making it.
            guard company.number > 0 else { return }
            while !Task.isCancelled {
                await store.loadPrep(company.key)
                try? await Task.sleep(nanoseconds: (store.prep(company.key)?.making == true ? 8 : 60) * 1_000_000_000)
            }
        }
    }

    private var head: some View {
        let deal = [company.row?.pay.map { Words.pay($0) }, Words.place(company.row?.place)].compactMap { $0 }.joined(separator: ", ")
        return HStack(spacing: 14) {
            Logo(named: company.logo, size: 64)
            VStack(alignment: .leading, spacing: 0) {
                Text(company.name).font(.rf(28, .heavy)).foregroundColor(Look.cream).accessibilityAddTraits(.isHeader)
                if !company.role.isEmpty { Text(company.role).font(.rf(17)).foregroundColor(Look.lilac) }
                if !deal.isEmpty { Text(deal).font(.rf(17, .semibold)).foregroundColor(Look.cream) }
                if let a = store.shown?.agency(for: company.key) { Text("Through " + a.name).font(.rf(17, .semibold)).foregroundColor(Look.cream) }
            }
        }
    }

    @ViewBuilder private var asks: some View {
        ForEach(company.needs) { card in
            CardView(card: card, onPage: true)
            if card.id != company.needs.last?.id { Gap() }
        }
        if let m = company.making { Group { if m.read == true { ReadingRow(making: m) } else { MakingRow(making: m) } }.padding(.top, company.needs.isEmpty ? 0 : 18) }
    }

    @ViewBuilder private var interview: some View {
        let c = company, now = store.now
        switch c.now {
        case .soon:
            VStack(spacing: 8) {
                if let at = c.current?.at { TimelineView(.periodic(from: .now, by: 20)) { _ in Flap(text: Words.countdown(to: at, now: store.now), size: .big) } }
                Text(c.interviewLine(now)?.text ?? "").font(.rf(17, .bold)).foregroundColor(Look.lamp).multilineTextAlignment(.center)
                if let join = c.current?.join { JoinKey(url: join) }
            }
            .frame(maxWidth: .infinity).padding(.bottom, 20)
        case .how: HowDidItGo(company: c, onPage: true); Gap()
        case .open:
            VStack(spacing: 10) {
                Text("Interview \(c.number), no time yet").font(.rf(22, .heavy)).foregroundColor(Look.lamp)
                AfterKeys(company: c) { Button { store.tray = .time(company: c.key) } label: { HStack(spacing: 8) { IconView(.clock); Text("Add the time") } }.buttonStyle(KeyStyle(kind: .gold)) }
            }
            .frame(maxWidth: .infinity).padding(.bottom, 20)
        case .wait:
            calm("Their move." + (c.current?.at.map { " Interview \(c.number) was " + Words.since($0, now: now) + "." } ?? ""))
            AfterKeys(company: c) { Button { store.tap(.round(c, .next)) } label: { HStack(spacing: 8) { IconView(.plus); Text("Next interview") } }.buttonStyle(KeyStyle(kind: .gold, wide: true)) }.padding(.bottom, 18)
        case .none: EmptyView()
        }
    }

    @ViewBuilder private var kit: some View {
        if company.now == .soon || company.now == .open, let a = store.prep(company.key), a.sheet != nil {
            PrepRows(company: company, prep: a)
        } else if company.now == .soon || company.now == .open, store.prep(company.key)?.making == true {
            Heading("Prep")
            BusyKey(text: "Making your prep sheet")
        } else if company.now == .soon, let p = company.row?.prep, !p.stories.isEmpty {
            Heading("Prep sheet")
            Sheet {
                part("Your \(min(3, p.stories.count)) stories")
                ForEach(Array(p.stories.prefix(3).enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .firstTextBaseline, spacing: 8) { Text("\(i + 1).").monospacedDigit(); Text(s) }.font(.rf(17)).padding(.top, 4).accessibilityElement(children: .combine)
                }
                if !p.ask.isEmpty { part("Ask " + (company.current?.who ?? "them")).padding(.top, 16); ForEach(p.ask, id: \.self) { Text($0).font(.rf(17)).padding(.top, 4) } }
                if let about = p.about { part("Who they are").padding(.top, 16); Text(about).font(.rf(17)).padding(.top, 4) }
            }
        }
        if company.now == .soon || company.now == .wait { Sheet { NoteBox(company: company) }.padding(.top, 18) }
    }
    private func part(_ text: String) -> some View { Text(text).font(.rf(17, .heavy)).foregroundColor(Look.rust).accessibilityAddTraits(.isHeader) }

    @ViewBuilder private var earlier: some View {
        let l = company.rounds.prefix(max(0, company.number - 1)).enumerated().reversed()
        if !l.isEmpty {
            Heading("Earlier")
            ForEach(Array(l), id: \.offset) { i, r in
                HStack(alignment: .top, spacing: 14) {
                    Flap(text: String(i + 1), size: .number).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(r.who.map { "With " + $0 } ?? "Interview \(i + 1)").font(.rf(17, .bold)).foregroundColor(Look.cream)
                        if let at = r.at { Text(Words.day(at)).font(.rf(15)).foregroundColor(Look.lilac) }
                        if !r.note.isEmpty { Text(r.note).font(.rf(16)).foregroundColor(Look.cream).padding(.top, 4) }
                    }
                }
                .padding(.vertical, 6).accessibilityElement(children: .combine)
            }
        }
    }
    private func calm(_ text: String) -> some View { Text(text).font(.rf(20, .bold)).foregroundColor(Look.cream).padding(.top, 20).padding(.bottom, 8) }
}

/// Resume, Applied, Interview, Offer. The big dot is where it is now.
struct Steps: View {
    var company: Company
    var body: some View {
        let at = company.step
        HStack(alignment: .top, spacing: 0) {
            ForEach(0..<Company.steps.count, id: \.self) { i in
                VStack(spacing: 4) {
                    ZStack {
                        HStack(spacing: 28) {
                            Dots(vertical: false).stroke(i <= at ? Look.brass : Color(hex: 0x4A4A7E), style: Dots.style).opacity(i == 0 ? 0 : 1)
                            Dots(vertical: false).stroke(i < at ? Look.brass : Color(hex: 0x4A4A7E), style: Dots.style).opacity(i == Company.steps.count - 1 ? 0 : 1)
                        }
                        if i == at { Circle().fill(Look.lamp).overlay(Circle().stroke(Color(hex: 0x120803), lineWidth: 2)).frame(width: 15, height: 15) } else { Circle().fill(i < at ? Look.brass : Color(hex: 0x4A4A7E)).frame(width: 9, height: 9) }
                    }
                    .frame(height: 27)
                    // Its word may be wider than its share of the path.
                    Text(i == at ? Company.steps[i] + (i == 2 && company.number > 0 ? " \(company.number)" : "") : " ").font(.rf(15, .bold)).foregroundColor(Look.lamp).lineLimit(1).fixedSize().frame(width: 1)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 22).padding(.bottom, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Company.steps[at])\(at == 2 && company.number > 0 ? " \(company.number)" : ""), step \(at + 1) of \(Company.steps.count)")
    }
}

struct PersonRow: View {
    var name: String
    var title: String?
    var stands: String
    var said: Bool
    var body: some View {
        HStack(spacing: 12) {
            Face(name: name, said: said)
            Side(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.rf(16, .bold)).foregroundColor(Look.cream)
                    if let title { Text(title).font(.rf(15)).foregroundColor(Look.lilac) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(stands).font(.rf(14, .semibold)).foregroundColor(said ? Look.leaf : Look.lilac).multilineTextAlignment(.trailing).frame(maxWidth: 110, alignment: .trailing)
            }
        }
        .padding(.vertical, 7).accessibilityElement(children: .combine)
    }
}

struct StoryRow: View {
    var moment: Company.Moment
    var last: Bool
    var company: String
    @EnvironmentObject private var store: Store
    @ScaledMetric(relativeTo: .footnote) private var day: CGFloat = 50
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(Words.day(moment.at)).font(.rf(14)).foregroundColor(Look.lilac).frame(width: min(day, 96), alignment: .leading).padding(.top, 2)
            VStack(spacing: 0) {
                Circle().fill(moment.kind == .person ? Look.leaf : moment.kind == .big ? Look.brass : Color(hex: 0x6A69A0)).frame(width: 10, height: 10).padding(.top, 6)
                if !last { Color(hex: 0x33346A).frame(width: 2).frame(maxHeight: .infinity) }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(moment.text).font(.rf(16, .semibold)).foregroundColor(Look.cream)
                if let them = moment.them { Say(text: them, who: .them, small: true) }
                if let me = moment.me { Say(text: me, who: .me, small: true) }
                if let cv = moment.cv {
                    Button { Buzz.key(); store.tray = .paper(cv, title: company) } label: {
                        HStack(spacing: 8) { IconView(.file); Text("The resume you sent"); IconView(.next, size: 16) }.font(.rf(15, .semibold)).foregroundColor(Look.lilac).frame(minHeight: 44)
                    }
                    .buttonStyle(RowStyle()).accessibilityIdentifier("sent-resume")
                }
            }
            .padding(.leading, 4).padding(.bottom, 18).frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
