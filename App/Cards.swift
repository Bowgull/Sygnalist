import SwiftUI
import SygnalistCore

/// The company or person at the top of a card. On a company's own page it doesn't lead anywhere, so it has no arrow.
struct CardHead: View {
    var key: String
    var logo: String?
    var face: (name: String, said: Bool)?
    var title: String
    var line: String?
    var onPage: Bool
    var ink = Look.cream, dim = Look.lilac
    @EnvironmentObject private var store: Store
    var body: some View {
        if onPage { row } else {
            Button { Buzz.key(); store.path.append(key) } label: { row }.buttonStyle(RowStyle()).accessibilityHint("Opens the company")
        }
    }
    private var row: some View {
        HStack(spacing: 10) {
            if let face { Face(name: face.name, said: face.said) } else { Logo(named: logo) }
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.rf(17, .bold)).foregroundColor(ink)
                if let line, !line.isEmpty { Text(line).font(.rf(15)).foregroundColor(dim) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !onPage { IconView(.next, size: 16).foregroundColor(dim) }
        }
        .frame(minHeight: 44).accessibilityElement(children: .combine)
    }
}

extension Store {
    /// Who is on the other end of a card: their name, and what they do as LinkedIn has it.
    func person(_ c: Card) -> (name: String, line: String, yes: Date?) {
        let p = c.who.flatMap { who in shown?.folk.first { $0.home == c.companyKey && $0.name == who } }
        let line = [p?.title, c.who == nil ? nil : c.companyName].compactMap { $0 }.joined(separator: " at ")
        return (c.who ?? c.companyName, line.isEmpty ? c.line ?? "" : line, p?.yes)
    }
}

/// A message is a talk: what they said, and his answer in outline until it goes.
struct TalkCard: View {
    var card: Card
    var onPage = false
    @EnvironmentObject private var store: Store
    @State private var more = false
    var body: some View {
        let who = store.person(card)
        VStack(alignment: .leading, spacing: 0) {
            CardHead(key: card.companyKey, logo: card.logo, face: onPage ? (who.name, true) : nil, title: who.name, line: who.line, onPage: onPage)
            if let wrote = card.wrote { Say(text: wrote, who: .them) } else if let yes = who.yes {
                Text("Connected " + Words.since(yes, now: store.now)).font(.rf(14, .semibold)).foregroundColor(Look.leaf).padding(.top, 8).padding(.leading, 50)
            }
            if card.wrote == nil, card.kind == .accepted || (card.talkStep != .approve && card.talkStep != .sending), let line = card.line, line != who.line {
                Text(line).font(.rf(14, .semibold)).foregroundColor(Look.leaf).padding(.top, 8).padding(.leading, 50)
            }
            if let draft = card.draft { Say(text: draft, who: card.talkStep == .sending ? .me : .draft) }
            if card.send?.state == "failed" { Trouble("Didn't go. " + (card.send?.error ?? "")) }
            Group {
                if let tap = store.pending(card.id) { Countdown(tap: tap, word: tap.path == "approve" ? "Sending" : tap.word) }
                else if card.send?.isBusy == true {
                    BusyKey(text: "Sending")
                    if card.send?.state == "queued", let why = store.shown?.waitReason(linkedin: card.via == "linkedin") { Text(why).font(.rf(14)).foregroundColor(Look.lilac).padding(.top, 6) }
                } else {
                    Side {
                        if card.talkStep == .approve {
                            Button { store.tap(.approve(card)) } label: { HStack(spacing: 8) { IconView(.send); Text("Approve") } }
                                .buttonStyle(KeyStyle(kind: .leaf, wide: true))
                                .accessibilityLabel("Approve, sends this to \(who.name)").accessibilityIdentifier("approve")
                        }
                        Button { store.tray = .change(card: card.id) } label: { HStack(spacing: 8) { IconView(.pen); Text("Change") } }.buttonStyle(KeyStyle(kind: .no))
                        Button { withAnimation(Look.arrive) { more.toggle() } } label: { IconView(.more) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel(more ? "Less" : "More")
                    }
                    if more { PutAway(card: card, done: "Done") }
                }
            }
            .padding(.top, 12)
        }
    }
}

/// They offered times. He picks one, reads the yes, and only his Approve sends it. A booking page is picked on their page.
struct TimeCard: View {
    var card: Card
    var onPage = false
    @EnvironmentObject private var store: Store
    @State private var picked: Date?
    @State private var more = false
    private let grid = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
    var body: some View {
        let who = store.person(card), at = picked ?? card.slot, waiting = store.pending(card.id), days = card.days(now: store.now)
        VStack(alignment: .leading, spacing: 0) {
            CardHead(key: card.companyKey, logo: card.logo, face: onPage ? (who.name, true) : nil, title: who.name, line: who.line, onPage: onPage)
            if let wrote = card.wrote { Say(text: wrote, who: .them) }
            if waiting == nil, card.send?.isBusy != true {
                ForEach(days, id: \.day) { d in
                    Text(d.day).font(.rf(16, .bold)).foregroundColor(Look.cream).padding(.top, 16).accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: grid, spacing: 8) {
                        ForEach(d.times, id: \.self) { t in
                            Button { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { picked = t } } label: { Text(Words.clock(t)).lineLimit(1).minimumScaleFactor(0.7) }
                                .buttonStyle(SlotStyle(on: t == at)).disabled(card.book != nil)
                                .accessibilityLabel(d.day + ", " + Words.clock(t)).accessibilityAddTraits(t == at ? [.isSelected] : [])
                                .accessibilityIdentifier("slot-\(Int(t.timeIntervalSince1970))")
                        }
                    }
                    .padding(.top, 8)
                }
            }
            if card.book == nil, let at { Say(text: waiting != nil || card.send?.isBusy == true ? card.draft ?? card.yes(to: at) : card.yes(to: at), who: card.send?.isBusy == true ? .me : .draft) }
            if card.send?.state == "failed" { Trouble("Didn't go. " + (card.send?.error ?? "")) }
            Group {
                if let tap = waiting { Countdown(tap: tap, word: tap.path == "approve" ? "Sending" : tap.word) }
                else if card.send?.isBusy == true { BusyKey(text: "Sending") }
                else {
                    Side {
                        if let book = card.book {
                            OutLink(url: book.absoluteString) { HStack(spacing: 8) { IconView(.out); Text("Open link") } }.buttonStyle(KeyStyle(kind: .gold, wide: true)).accessibilityIdentifier("open-link")
                        } else if let at {
                            Button { store.tap(Tap.slot(card, at: at, text: card.yes(to: at))) } label: { HStack(spacing: 8) { IconView(.send); Text("Approve") } }
                                .buttonStyle(KeyStyle(kind: .leaf, wide: true))
                                .accessibilityLabel("Approve, sends this to \(who.name)").accessibilityIdentifier("approve")
                        }
                        Button { store.tray = .change(card: card.id, start: card.draft ?? "Hey " + Words.first(who.name) + (days.isEmpty ? ", " : ", none of those work for me, sorry. Do you have anything on ")) } label: {
                            HStack(spacing: 8) { IconView(.pen); Text(days.isEmpty && card.book == nil ? "Write back" : "None of these").lineLimit(1).minimumScaleFactor(0.75) }
                        }
                        .buttonStyle(KeyStyle(kind: at == nil && card.book == nil ? .gold : .no, wide: at == nil && card.book == nil)).accessibilityIdentifier("none")
                        Button { withAnimation(Look.arrive) { more.toggle() } } label: { IconView(.more) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel(more ? "Less" : "More")
                    }
                    if more { PutAway(card: card, done: "Done") }
                }
            }
            .padding(.top, 14)
        }
    }
}

/// A time to pick: a plate that goes down, cream when picked.
struct SlotStyle: ButtonStyle {
    var on: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.rf(16, .bold)).foregroundColor(on ? Look.ink : Look.cream)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 10).fill(on ? Look.cream : Look.plate))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Look.leaf : Look.lilac.opacity(0.4), lineWidth: on ? 3 : 1.5))
            .offset(y: configuration.isPressed ? 3 : 0)
            .animation(still ? nil : .easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// A message nobody has read yet: one slim row, and the row is the tap. The Mac reads it and drafts an answer.
struct NewMessage: View {
    var card: Card
    @EnvironmentObject private var store: Store
    var body: some View {
        Sheet(padding: 10) {
            Button {
                // Once it has stopped, a tap shows why. It never just starts the reading again.
                if case .unread(_?)? = card.talkStep { Buzz.key(); store.tray = .stuck(id: card.id) } else { store.tap(.open(card)) }
            } label: {
                HStack(spacing: 10) {
                    Logo(named: card.logo)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(card.who ?? card.title).font(.rf(17, .bold))
                        TimelineView(.periodic(from: .now, by: 60)) { _ in Text(card.newMessage(store.now)).font(.rf(15)).foregroundColor(Look.brown) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    IconView(.mail, size: 24).foregroundColor(Color(hex: 0x2F6B4A))
                    IconView(.next, size: 16).foregroundColor(Look.brown)
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityHint("Your Mac reads it and writes an answer").accessibilityIdentifier("new-message-" + card.companyKey)
            if case .unread(let why?)? = card.talkStep { Text(why).font(.rf(15, .semibold)).foregroundColor(Color(hex: 0xA3211B)).padding(.top, 4) }
        }
    }
}
/// The same row while the Mac reads it.
struct ReadingRow: View {
    var making: Making
    @EnvironmentObject private var store: Store
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            WorkRow(logo: making.logo, title: making.person,
                    line: making.isMaking ? "Reading it" + (making.startedAt.map { " " + Words.timer($0, now: store.now) } ?? "") : store.shown?.waitReason(linkedin: true) ?? "In line")
        }
        .accessibilityIdentifier("reading")
    }
}

/// The quiet words under a card.
struct PutAway: View {
    var card: Card
    var done: String
    @EnvironmentObject private var store: Store
    var body: some View {
        Side(spacing: 0) {
            Button { store.tray = .ask(card: card.id, key: card.co ?? card.companyKey, name: card.companyName) } label: { HStack(spacing: 5) { TalkBubble(); Text("Ask") } }
            Button { store.tap(.putAway(card, .later)) } label: { HStack(spacing: 5) { IconView(.clock, size: 16); Text("Later") } }
            Button { store.tap(.putAway(card, .done)) } label: { HStack(spacing: 5) { IconView(.check, size: 16); Text(done) } }
            Button { store.tap(.putAway(card, .drop)) } label: { HStack(spacing: 5) { IconView(.trash, size: 16); Text("Drop") } }
            if card.kind != .resume { OutLink(url: card.url) { HStack(spacing: 3) { Text(card.page?.host?.hasSuffix("linkedin.com") == true ? "LinkedIn" : "Open"); IconView(.next, size: 14) } } }
        }
        .buttonStyle(LinkStyle())
        .font(.rf(15, .semibold)).foregroundColor(Look.lilac)
    }
}

extension Tap {
    /// What the countdown says.
    var word: String {
        switch path {
        case "approve": return "Sending"
        case "applyforme": return "Applying"
        case "round": return "Leaving"
        default:
            if case .text(let what)? = body["what"] { return what == "later" ? "Later" : what == "done" ? "Done" : "Dropping" }
            return "Going"
        }
    }
}

struct Trouble: View {
    var text: String
    var ink = Look.ember
    init(_ text: String, ink: Color = Look.ember) { self.text = text; self.ink = ink }
    var body: some View { Text(text.trimmingCharacters(in: .whitespaces)).font(.rf(15, .semibold)).foregroundColor(ink).padding(.top, 8) }
}

/// People to add. Add is his yes for that one person.
struct PickCard: View {
    var card: Card
    var onPage = false
    @EnvironmentObject private var store: Store
    var body: some View {
        let people = Array((card.people ?? []).enumerated()).filter { $0.element.state != "no" }
        VStack(alignment: .leading, spacing: 0) {
            CardHead(key: card.companyKey, logo: card.logo, title: "Add someone at " + card.companyName,
                     line: card.pick == 1 && people.count > 1 ? "Pick one, one is already added" : nil, onPage: onPage)
            if let paused = store.shown?.linkedinPaused { Trouble(paused) }
            ForEach(people, id: \.offset) { i, p in
                VStack(alignment: .leading, spacing: 2) {
                    Side {
                        HStack(spacing: 12) {
                            Face(name: p.name)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(p.name).font(.rf(17, .bold)).foregroundColor(Look.cream)
                                if let t = p.title { Text(t.components(separatedBy: " at ")[0]).font(.rf(15)).foregroundColor(Look.lilac) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                        }
                        keys(i, p)
                    }
                    Group {
                        if let why = p.why, !why.isEmpty { Text(why) }
                        if p.state == "failed" { Trouble("Didn't go. " + (p.error ?? "")) }
                        if p.state == "queued", let why = store.shown?.waitReason(linkedin: true) { Text(why).foregroundColor(Look.lilac) }
                        if let note = p.note, !note.isEmpty, p.state != "sent" { Text("\"\(note)\"").foregroundColor(Look.lilac) }
                    }
                    .font(.rf(15)).foregroundColor(Look.cream).padding(.leading, 56)
                }
                .padding(.top, 14)
            }
        }
    }
    @ViewBuilder private func keys(_ i: Int, _ p: Card.Person) -> some View {
        switch p.state {
        case "queued", "sending": Text("Sending").font(.rf(15, .bold)).foregroundColor(Look.leaf).frame(minHeight: 48)
        case "sent": HStack(spacing: 4) { IconView(.check); Text("Asked") }.font(.rf(15, .bold)).foregroundColor(Look.leaf).frame(minHeight: 48)
        default:
            HStack(spacing: 6) {
                Button { store.tap(.person(card, i, add: true)) } label: { HStack(spacing: 5) { IconView(.plus); Text(p.state == "failed" ? "Try again" : "Add").fixedSize() } }
                    .buttonStyle(KeyStyle(kind: .leaf)).accessibilityLabel("Add \(p.name)")
                Button { store.tap(.person(card, i, add: false)) } label: { IconView(.x) }.buttonStyle(KeyStyle(kind: .no, square: true)).accessibilityLabel("Pass on \(p.name)")
            }
        }
    }
}

/// Someone who asked to connect with him.
struct InviteCard: View {
    var card: Card
    @EnvironmentObject private var store: Store
    var body: some View {
        let name = card.who ?? card.title
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Face(name: name)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.rf(17, .bold)).foregroundColor(Look.cream)
                    Text(card.line ?? card.companyName).font(.rf(15)).foregroundColor(Look.lilac)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            if card.send?.state == "failed" { Trouble("Didn't go. " + (card.send?.error ?? "")) }
            Group {
                if card.send?.isBusy == true { BusyKey(text: "Sending") } else {
                    Side {
                        Button { store.tap(.invite(card, accept: true)) } label: { HStack(spacing: 8) { IconView(.check); Text("Accept") } }
                            .buttonStyle(KeyStyle(kind: .leaf, wide: true)).accessibilityLabel("Accept \(name)")
                        Button { store.tap(.invite(card, accept: false)) } label: { HStack(spacing: 8) { IconView(.x); Text("Pass") } }
                            .buttonStyle(KeyStyle(kind: .no)).accessibilityLabel("Pass on \(name)")
                    }
                }
            }
            .padding(.top, 12)
            OutLink(url: card.url) { HStack(spacing: 5) { Text("Open their profile"); IconView(.next, size: 16) }.font(.rf(15, .semibold)).foregroundColor(Look.lilac).frame(maxWidth: .infinity, minHeight: 44) }
        }
    }
}

/// A card of a kind this app doesn't know yet.
struct PlainCard: View {
    var card: Card
    var onPage = false
    var body: some View { CardHead(key: card.companyKey, logo: card.logo, title: card.title, line: card.line, onPage: onPage) }
}

/// Any card, in its own shape.
struct CardView: View {
    var card: Card
    var onPage = false
    var body: some View {
        switch card.kind {
        case .resume: ResumeCard(card: card, onPage: onPage)
        case .people: PickCard(card: card, onPage: onPage)
        case .invite: InviteCard(card: card)
        case .reply, .accepted, .followup:
            if case .unread? = card.talkStep { NewMessage(card: card) } else if card.isPicking { TimeCard(card: card, onPage: onPage) } else { TalkCard(card: card, onPage: onPage) }
        case .prep, .other: PlainCard(card: card, onPage: onPage)
        }
    }
}

// MARK: - Resumes

/// One resume. On Today it is a short row that unfolds; on its company's page it is open.
struct ResumeCard: View {
    var card: Card
    var onPage = false
    @EnvironmentObject private var store: Store

    private var isOpen: Bool { onPage || store.open?.id == card.id }
    private var ground: Color {
        if isOpen { return Look.parchment }
        if let b = card.block { return b.move == .mine ? Color(hex: 0xC6CFDF) : b.move == .wait ? Color(hex: 0xDCCFB2) : Look.parchment }
        return card.tag == .pc ? Color(hex: 0xC6CFDF) : Look.parchment
    }

    var body: some View {
        if let tap = store.pending(card.id) {
            Sheet {
                CardHead(key: card.companyKey, logo: card.logo, title: card.title, line: card.role, onPage: onPage, ink: Look.ink, dim: Look.brown)
                Countdown(tap: tap, word: tap.word).padding(.top, 10)
            }
        } else {
            VStack(spacing: 0) {
                Sheet(fill: ground, padding: isOpen ? 14 : 10) {
                    if onPage {
                        Side { Text("Your resume").font(.rf(17, .bold)).frame(maxWidth: .infinity, alignment: .leading); TagView(tag: card.tag) }.accessibilityElement(children: .combine)
                    } else { head }
                    if isOpen { ApplyBody(card: card).padding(.top, 10) }
                }
                .overlay { if card.isReady, !isOpen { RoundedRectangle(cornerRadius: 10).strokeBorder(Color(hex: 0x1E93AB), lineWidth: 3) } }
                if isOpen, card.apply?.state == nil { PutAway(card: card, done: "I applied") }
            }
        }
    }

    private var head: some View {
        let line = card.rowLine
        return Button {
            Buzz.key()
            withAnimation(UIStill.on ? nil : isOpen ? Look.leave : Look.arrive) { store.open = isOpen ? nil : (card.id, card.group) }
        } label: {
            HStack(spacing: 10) {
                Logo(named: card.logo)
                Side(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(card.title).font(.rf(17, .bold))
                        let text = isOpen ? card.role ?? "" : line.text
                        if !text.isEmpty { Text(text).font(.rf(15, line.bad && !isOpen ? .bold : .regular)).foregroundColor(line.bad && !isOpen ? (card.block?.move == .mine ? Color(hex: 0x38415A) : Look.rust) : Look.brown) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    TagView(tag: card.tag)
                }
                IconView(.next, size: 16).foregroundColor(Look.brown).rotationEffect(.degrees(isOpen ? 90 : 0))
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(RowStyle())
        .accessibilityElement(children: .combine).accessibilityValue(isOpen ? "Open" : "Folded")
        .accessibilityIdentifier("resume-" + card.companyKey)
    }
}

/// What he is missing in one red line. With nothing left to approve the send comes next, else what needs his yes does.
struct ApplyBody: View {
    var card: Card
    @EnvironmentObject private var store: Store
    @State private var allGaps = false
    @State private var twice = Twice()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            missing
            if card.left > 0 || card.pdf == nil { questions; resume; foot } else { foot; Color.clear.frame(height: 14); questions; resume }
            OutLink(url: card.url) { slot("Open the posting") }.padding(.top, 8)
        }
    }

    @ViewBuilder private var missing: some View {
        if let gaps = card.gaps, let first = gaps.first {
            Button { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { allGaps.toggle() } } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(first).font(.rf(15, .semibold)).foregroundColor(Color(hex: 0xA3211B))
                    if allGaps { ForEach(Array(gaps.dropFirst().enumerated()), id: \.offset) { Text($0.element).font(.rf(15, .medium)).foregroundColor(Look.ink).padding(.top, 7) } }
                    else if gaps.count > 1 { Text("and \(gaps.count - 1) more").font(.rf(14, .medium)).foregroundColor(Look.brown).padding(.top, 2) }
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(RowStyle()).disabled(gaps.count < 2).padding(.bottom, 12)
            .accessibilityElement(children: .combine).accessibilityLabel("They want, you don't have: " + (allGaps ? gaps.joined(separator: ". ") : first + (gaps.count > 1 ? ", and \(gaps.count - 1) more" : ""))).accessibilityIdentifier("missing")
        }
    }
    @ViewBuilder private var questions: some View {
        if let word = card.questionsWord, !card.isSending {
            Group {
                if card.ok?.answers == true { Button(action: ask) { slot(word, done: true) }.buttonStyle(RowStyle()) }
                else { Button(action: ask) { HStack(spacing: 8) { IconView(.pen); Text(word) } }.buttonStyle(KeyStyle(kind: .leaf, wide: true)) }
            }
            .accessibilityIdentifier("questions").padding(.bottom, 8)
        }
    }
    @ViewBuilder private var resume: some View {
        if let pdf = card.pdf {
            let done = card.ok?.pdf == true
            Button { Buzz.key(); store.tray = .paper(pdf, title: card.title) } label: { slot(done ? "Your resume" : "Read the resume", done: done) }.buttonStyle(RowStyle()).accessibilityIdentifier("read-resume")
            if !done {
                Side {
                    Button { store.tap(.okResume(card)) } label: { HStack(spacing: 8) { IconView(.check); Text("Approve") } }.buttonStyle(KeyStyle(kind: .leaf, wide: true))
                        .accessibilityLabel("Approve the resume").accessibilityIdentifier("approve-resume")
                    Button { store.tray = .ask(card: card.id, key: card.co ?? card.companyKey, name: card.companyName) } label: { HStack(spacing: 8) { IconView(.pen); Text("Change") } }
                        .buttonStyle(KeyStyle(kind: .no)).accessibilityLabel("Change the resume")
                }
                .padding(.top, 10)
            }
        } else { Text("The resume didn't build. Ask Claude to try again.").font(.rf(15)).foregroundColor(Look.rust) }
        if let cover = card.cover {
            let done = cover.isApproved
            Button { Buzz.key(); store.tray = .cover(card: card.id) } label: { slot(done ? "Your cover letter" : "Read the cover letter", done: done) }.buttonStyle(RowStyle())
                .padding(.top, 8).accessibilityIdentifier("read-cover")
            if !done {
                Side {
                    Button { store.tap(.coverOK(card)) } label: { HStack(spacing: 8) { IconView(.check); Text("Approve") } }.buttonStyle(KeyStyle(kind: .leaf, wide: true))
                        .accessibilityLabel("Approve the cover letter").accessibilityIdentifier("approve-cover")
                    Button { store.tray = .ask(card: card.id, key: card.co ?? card.companyKey, name: card.companyName) } label: { HStack(spacing: 8) { IconView(.pen); Text("Change") } }
                        .buttonStyle(KeyStyle(kind: .no)).accessibilityLabel("Change the cover letter")
                }
                .padding(.top, 10)
            }
        }
    }

    private func ask() { Buzz.key(); store.tray = .questions(card: card.id) }

    @ViewBuilder private var foot: some View {
        switch card.applyStep {
        case .applying(let sure)?: BusyKey(text: sure ? "Making sure it went" : card.apply?.state == "queued" ? "In line to apply" : "Applying").padding(.top, 12)
        case .atComputer(let left, let failed)?:
            why("This site makes you sign up first, so this one is yours to send at your computer.")
            if let failed { why("The email didn't go. " + failed) }
            Button { store.tap(.atComputer(card)) } label: { HStack(spacing: 8) { IconView(.send); Text(failed == nil ? "Do it at my computer" : "Try again") } }
                .buttonStyle(KeyStyle(kind: .gold, wide: true)).disabled(Tap.atComputer(card) == nil).padding(.top, 10)
            toGo(left)
        case .emailing?: BusyKey(text: "Emailing it to you").padding(.top, 12)
        case .emailed?: yes("Emailed to you"); applied("I applied")
        case .byHand?:
            why("I couldn't find this company's own job page, so the Mac can't apply here. Open the posting, apply yourself, then tap I applied.")
            applied("I applied")
        case .blocked(let b, let left)?:
            why(b.says)
            if b.move == .mine {
                Side {
                    Button { store.tap(.putAway(card, .done)) } label: { HStack(spacing: 8) { IconView(.check); Text("I sent it") } }.buttonStyle(KeyStyle(kind: .leaf, wide: true))
                    Button { store.tap(.applyForMe(card)) } label: { Text("Try again") }.buttonStyle(KeyStyle(kind: .no)).disabled(Tap.applyForMe(card) == nil)
                }
                .padding(.top, 10)
            } else if b.move == .again { send("Try again", left) }
            takeOut
        case .stopped(let text, let more, let canRetry, let left)?:
            why(text)
            ForEach(more, id: \.self) { Text($0).font(.rf(15)) }
            if canRetry { send("Try again", left) } else { applied("I applied") }
            takeOut
        case .send(let left)?: send("Send application", left)
        case nil: EmptyView()
        }
    }

    /// A stopped one is never a dead end: two taps take it off his list.
    private var takeOut: some View {
        let armed = twice.isArmed("out", at: Date())
        return Button { if twice.tap("out", at: Date()) { store.tap(.putAway(card, .drop)) } else { Buzz.key() } } label: {
            HStack(spacing: 8) { IconView(.x); Text(armed ? "Tap again to take it out" : "Take out").lineLimit(1).minimumScaleFactor(0.75) }
        }
        .buttonStyle(KeyStyle(kind: armed ? .rust : .no, wide: true)).padding(.top, 10).accessibilityIdentifier("take-out")
        .task(id: twice) {
            guard twice.key != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(Twice.holds * 1e9))
            if !Task.isCancelled { twice.off() }
        }
    }
    /// The one key here that sends something to a company. Big and gold.
    @ViewBuilder private func send(_ word: String, _ left: Int) -> some View {
        Button { store.tap(.applyForMe(card)) } label: { HStack(spacing: 8) { IconView(.send, size: 22); Text(word).font(.rf(19, .heavy)) }.padding(.vertical, 5) }
            .buttonStyle(KeyStyle(kind: .gold, wide: true)).disabled(Tap.applyForMe(card) == nil).padding(.top, 12).accessibilityIdentifier("send-application")
        toGo(left)
    }
    @ViewBuilder private func toGo(_ left: Int) -> some View {
        if left > 0 { Text("\(left) left to approve").font(.rf(14, .semibold)).foregroundColor(Look.brown).frame(maxWidth: .infinity).padding(.top, 6) }
    }
    private func applied(_ word: String) -> some View {
        Button { store.tap(.putAway(card, .done)) } label: { HStack(spacing: 8) { IconView(.check); Text(word) } }.buttonStyle(KeyStyle(kind: .leaf, wide: true)).padding(.top, 10)
    }
    private func why(_ text: String) -> some View { Text(text).font(.rf(15, .semibold)).foregroundColor(Look.rust).padding(.top, 10).fixedSize(horizontal: false, vertical: true) }
    private func yes(_ text: String) -> some View { HStack(spacing: 6) { IconView(.check, size: 18); Text(text) }.font(.rf(15, .bold)).foregroundColor(Look.yes).frame(minHeight: 40) }
    private func slot(_ text: String, done: Bool = false) -> some View {
        HStack { Text(text); Spacer(); if done { IconView(.check, size: 20).foregroundColor(Look.yes) }; IconView(.next, size: 16).foregroundColor(Look.brown) }.font(.rf(15, .semibold)).foregroundColor(Look.ink)
            .accessibilityElement(children: .combine).accessibilityValue(done ? "Approved" : "")
            .padding(.horizontal, 10).frame(minHeight: 44).background(RoundedRectangle(cornerRadius: 10).fill(Look.peek))
    }
}

// MARK: - New jobs

/// A job is a notice, pinned up. What it pays and how he'd get in decide it, so they are the loudest.
struct Notice: View {
    var job: Job
    @EnvironmentObject private var store: Store
    var body: some View {
        let pay = Words.pay(job.pay), none = job.pay?.isEmpty != false
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Logo(named: job.logo)
                Text(job.company).font(.rf(17, .bold)).frame(maxWidth: .infinity, alignment: .leading)
                if job.repost != nil { Text("Reposted").font(.rf(14, .heavy)).foregroundColor(Color(hex: 0xA3361A)) }
                else if let p = Words.posted(job.posted) { Text(p).font(.rf(15)).foregroundColor(Look.brown) }
            }
            Text(job.role ?? "").font(.rf(20, .heavy)).padding(.top, 10).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
            Side(spacing: 10, alignment: .firstTextBaseline) {
                Text(pay).font(.rf(none ? 17 : 24, .heavy)).foregroundColor(none ? Look.brown : Look.rust)
                Text(Words.place(job.place) ?? "Place not listed").font(.rf(16, .semibold)).foregroundColor(Look.brown)
            }
            .padding(.bottom, 8)
            if let age = job.ageLine(now: store.now) { Text(age).font(.rf(15, .semibold)).foregroundColor(job.isOld(now: store.now) ? Color(hex: 0xA3361A) : Look.brown).padding(.top, -2).padding(.bottom, 8) }
            if let why = job.why, !why.isEmpty { Text(why).font(.rf(16)) }
            if job.cover == true {
                HStack(alignment: .top, spacing: 8) { IconView(.file, size: 18).foregroundColor(Look.rust); Text("The form asks for a cover letter. The Mac writes it for your yes.") }
                    .font(.rf(15, .semibold)).padding(.top, 8).accessibilityElement(children: .combine)
            }
            if let past = store.shown?.past(job, now: store.now) { Text(past).font(.rf(16, .bold)).foregroundColor(Look.rust).padding(.top, 4) }
            Side {
                if let way = Words.way(job.how) { WayTag(way: way).frame(maxWidth: .infinity, alignment: .leading) } else { Spacer(minLength: 0) }
                OutLink(url: job.url) { HStack(spacing: 3) { Text("Read the posting"); IconView(.next, size: 16) }.font(.rf(15, .semibold)).foregroundColor(Look.brown).frame(minHeight: 44) }
            }
            .padding(.top, 2)
            Side {
                Button { store.tap(.apply(job)) } label: { HStack(spacing: 8) { IconView(.file); Text("Make my resume") } }
                    .buttonStyle(KeyStyle(kind: .paper, wide: true)).accessibilityLabel("Make my resume for \(job.company)").accessibilityIdentifier("make-" + job.id)
                Button { store.tap(.skip(job)) } label: { HStack(spacing: 8) { IconView(.x); Text("Skip") } }
                    .buttonStyle(KeyStyle(kind: .no)).accessibilityLabel("Skip \(job.company)").accessibilityIdentifier("skip-" + job.id)
            }
        }
        .foregroundColor(Look.ink)
        .padding(14).padding(.top, 4)
        .background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment))
        .overlay(alignment: .top) {
            Circle().fill(Color(hex: 0xD9A25A)).overlay(alignment: .top) { Circle().fill(Color(hex: 0xFFE9A0)).frame(width: 6, height: 4).padding(.top, 1) }
                .overlay(Circle().stroke(Color(hex: 0x120803), lineWidth: 2)).frame(width: 14, height: 14).offset(y: -6).accessibilityHidden(true)
        }
        .padding(.bottom, 18)
    }
}

/// How he would get in. Plain coloured words, no box.
struct WayTag: View {
    var way: Words.Way
    var body: some View {
        HStack(spacing: 6) {
            IconView(way == .easy ? .check : way == .slow ? .key : .out, size: 18)
            Text(way.word)
        }
        .font(.rf(15, .bold)).foregroundColor(way == .easy ? Color(hex: 0x0A5A6B) : way == .slow ? Look.rust : Look.brown)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - What the Mac is working on

/// Dark: the Mac has it, nothing for him to do.
struct WorkRow: View {
    var logo: String?
    var title: String
    var line: String
    var bad = false
    var tag: Tag?
    var part: Double = 0
    var body: some View {
        HStack(spacing: 10) {
            Logo(named: logo)
            Side(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.rf(17, .bold)).foregroundColor(Look.cream)
                    if !line.isEmpty { Text(line).font(.rf(15)).monospacedDigit().foregroundColor(bad ? Look.ember : Look.lilac) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let tag { TagView(tag: tag, onPaper: false, part: part) }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8).frame(minHeight: 60)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x1A1B3E).opacity(0.82)))
        .accessibilityElement(children: .combine)
    }
}

struct MakingRow: View {
    var making: Making
    @EnvironmentObject private var store: Store
    var body: some View {
        if making.hasFailed {
            Button { Buzz.key(); store.tray = .stuck(id: making.id) } label: { WorkRow(logo: making.logo, title: making.title, line: making.problem, bad: true, tag: .stop) }.buttonStyle(RowStyle())
                .accessibilityHint("Opens why it stopped").accessibilityIdentifier("stuck-" + making.id)
        } else if making.isMaking {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                WorkRow(logo: making.logo, title: making.title, line: making.doing + (making.startedAt.map { " " + Words.timer($0, now: store.now) } ?? ""), tag: .make, part: making.part(now: store.now))
            }
        } else {
            WorkRow(logo: making.logo, title: making.title, line: (making.kind == "people" ? store.shown?.linkedinPaused : nil) ?? store.shown?.waitReason(linkedin: false) ?? making.doing, tag: .line)
        }
    }
}

struct SendingRow: View {
    var card: Card
    @EnvironmentObject private var store: Store
    var body: some View {
        let going = card.apply?.state != "queued"
        Button { if going { store.path.append(card.companyKey) } else { Buzz.key(); store.tray = .stuck(id: card.id) } } label: {
            WorkRow(logo: card.logo, title: card.title, line: card.apply?.sure == true ? "Making sure it went" : going ? card.role ?? "" : store.shown?.waitReason(linkedin: false) ?? card.role ?? "In line to apply", tag: card.tag)
        }
        .buttonStyle(RowStyle()).accessibilityIdentifier("sending-" + card.companyKey)
    }
}
