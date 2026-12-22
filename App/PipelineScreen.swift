import SwiftUI
import SygnalistCore

/// Every company on one trail, the closest to a job at the top.
struct PipelineList: View {
    var state: MacState
    @EnvironmentObject private var store: Store
    @FocusState private var typing: Bool

    var body: some View {
        let now = store.now, all = state.companies(at: now), finding = !store.find.trimmingCharacters(in: .whitespaces).isEmpty
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                IconView(.find)
                TextField("", text: $store.find, prompt: Text("Find a company or person").foregroundColor(Look.lilac)).focused($typing)
                    .font(.rf(17)).foregroundColor(Look.cream).autocorrectionDisabled().submitLabel(.search)
                    .accessibilityLabel("Find a company or person").accessibilityIdentifier("find")
                if finding { Button { store.find = ""; typing = false } label: { IconView(.x).frame(width: 44, height: 44) }.accessibilityLabel("Clear") }
            }
            .foregroundColor(Look.lilac).padding(.leading, 12).padding(.trailing, finding ? 0 : 12).frame(minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0x1D2050)))
            .overlay { if typing { RoundedRectangle(cornerRadius: 12).stroke(Look.gold, lineWidth: 2) } }

            if finding {
                let hits = Trail.find(store.find, in: all)
                if hits.isEmpty { calm("Nothing by that name.") } else { rows(hits).padding(.top, 6) }
            } else {
                Picks(all: all, people: state.connections.count)
                switch store.pick {
                case .all: trail(Trail(all, now: now))
                case .mine: let l = all.filter(store.pick.takes); if l.isEmpty { calm("Nothing is on you right now.") } else { rows(l).padding(.top, 6) }
                case .people: connections(now)
                }
            }
        }
        .padding(.bottom, 36)
    }

    private func calm(_ text: String) -> some View { Text(text).font(.rf(17)).foregroundColor(Look.lilac).padding(.vertical, 18) }
    private func rows(_ l: [Company]) -> some View {
        VStack(spacing: 0) {
            ForEach(l) { c in
                if c.key != l.first?.key { Rectangle().fill(Look.line).frame(height: 1) }
                CompanyRow(company: c)
            }
        }
    }
    @ViewBuilder private func trail(_ t: Trail) -> some View {
        ForEach(t.legs) { leg in
            HStack(alignment: .top, spacing: 14) {
                // The path runs from this dot to the next one down.
                VStack(spacing: 4) {
                    Circle().fill(leg.lit ? Look.brass : Color(hex: 0x4A4A7E)).frame(width: 11, height: 11).padding(.top, 9)
                    if leg.id != t.legs.last?.id { Dots(vertical: true).stroke(leg.lit ? Look.brass : Color(hex: 0x4A4A7E), style: Dots.style).frame(width: 3).frame(maxHeight: .infinity) }
                }
                .frame(width: 24)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(leg.title).font(.rf(22, .heavy)).foregroundColor(leg.lit ? Look.lamp : Look.cream)
                            Text("\(leg.count)").font(.rf(17, .bold)).foregroundColor(Look.lilac)
                        }
                        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                        if leg.title == "Interview" {
                            Spacer()
                            Button { Buzz.key(); store.tray = .addInterview } label: { IconView(.plus) }.buttonStyle(KeyStyle(kind: .plate, square: true))
                                .accessibilityLabel("Add an interview").accessibilityIdentifier("add-interview")
                        }
                    }
                    rows(leg.companies)
                }
                .padding(.bottom, 14)
            }
        }
        .padding(.top, 18)
        if !t.quiet.isEmpty {
            Hairline().padding(.top, 16)
            Drawer(title: "No word in 2 weeks", logos: t.quiet.map(\.logo), id: "quiet", open: $store.quietOpen) { rows(t.quiet) }
        }
    }
    /// The agencies, folded, then everyone he knows. The person leads, the company is the small line.
    @ViewBuilder private func connections(_ now: Date) -> some View {
        let l = state.connections
        if !state.agencies.isEmpty {
            Drawer(title: "Agencies", logos: state.agencies.map(\.logo), id: "agencies", big: true, open: $store.agenciesOpen) {
                VStack(spacing: 0) { ForEach(state.agencies) { a in if a.id != state.agencies.first?.id { Rectangle().fill(Look.line).frame(height: 1) }; AgencyRow(agency: a) } }
            }
            .padding(.top, 6)
        }
        if l.isEmpty { calm("No connections yet.") } else {
            Heading("People", l.count)
            ForEach(l) { p in
                if p.id != l.first?.id { Rectangle().fill(Look.line).frame(height: 1) }
                KnownRow(person: p, now: now)
            }
        }
    }
}

/// Someone he knows. Gold only when they wrote last.
struct KnownRow: View {
    var person: Folk
    var now: Date
    @EnvironmentObject private var store: Store
    var body: some View {
        Button { Buzz.key(); store.path.append(person.home) } label: {
            HStack(spacing: 12) {
                Logo(named: person.logo)
                Side(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(person.name).font(.rf(17, .bold)).foregroundColor(Look.cream)
                        Text(person.place).font(.rf(15)).foregroundColor(Look.lilac)
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    Text(person.stands(now)).font(.rf(14, person.isHisMove ? .bold : .regular)).foregroundColor(person.isHisMove ? Look.gold : Look.lilac).multilineTextAlignment(.trailing).frame(maxWidth: 92, alignment: .trailing)
                }
            }
            .padding(.vertical, 10).frame(minHeight: 60)
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("known-" + person.home)
    }
}

/// A list that folds to its logos.
struct Drawer<Rows: View>: View {
    var title: String
    var logos: [String?]
    var id: String
    var big = false
    @Binding var open: Bool
    @ViewBuilder var rows: Rows
    var body: some View {
        Button { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { open.toggle() } } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 7) {
                    Text(title).font(.rf(big ? 21 : 17, big ? .heavy : .bold)).foregroundColor(big ? Look.cream : Look.lilac); Text("\(logos.count)").font(.rf(17)); Spacer()
                    IconView(.next, size: 16).rotationEffect(.degrees(open ? 90 : 0))
                }
                if !open {
                    HStack(spacing: 7) { ForEach(Array(logos.prefix(5).enumerated()), id: \.offset) { Logo(named: $0.element, size: 34).opacity(big ? 1 : 0.7) }; if logos.count > 5 { Text("+\(logos.count - 5)").font(.rf(15, .semibold)) } }
                }
            }
            .foregroundColor(Look.lilac).padding(.vertical, 12)
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityValue(open ? "Open" : "Folded").accessibilityIdentifier(id)
        if open { rows }
    }
}

struct Dots: Shape {
    var vertical: Bool
    static let style = StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.1, 6.5])
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: vertical ? CGPoint(x: r.midX, y: r.minY + 2) : CGPoint(x: r.minX + 2, y: r.midY))
        p.addLine(to: vertical ? CGPoint(x: r.midX, y: r.maxY - 2) : CGPoint(x: r.maxX - 2, y: r.midY))
        return p
    }
}

/// All, Your move, Connections. The first two count companies, the last one people.
struct Picks: View {
    var all: [Company]
    var people: Int
    @EnvironmentObject private var store: Store
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) { row }
            .overlay(alignment: .bottom) { Hairline().allowsHitTesting(false) }
    }
    var row: some View {
        HStack(spacing: 18) {
            ForEach(Trail.Pick.allCases, id: \.self) { p in
                let on = store.pick == p
                Button { Buzz.turn(); store.pick = p } label: {
                    HStack(spacing: 5) { Text(p.rawValue).font(.rf(15, .semibold)); Text("\(p == .people ? people : all.filter(p.takes).count)").font(.rf(15)) }
                        .foregroundColor(on ? Look.cream : Look.lilac).frame(minHeight: 48).contentShape(Rectangle())
                        .overlay(alignment: .bottom) { if on { Look.gold.frame(height: 3) } }
                }
                .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("pick-\(p)")
            }
        }
    }
}

struct CompanyRow: View {
    var company: Company
    @EnvironmentObject private var store: Store
    var body: some View {
        let now = store.now
        Button { Buzz.key(); store.path.append(company.key) } label: {
            HStack(alignment: .top, spacing: 12) {
                Logo(named: company.logo)
                Side(spacing: 8, alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(company.name).font(.rf(17, .bold)).foregroundColor(Look.cream)
                        if !company.role.isEmpty { Text(company.role).font(.rf(15)).foregroundColor(Look.lilac).lineLimit(2) }
                        if let l = company.interviewLine(now) { say(l) }
                        if let l = company.line(now, find: store.find) { say(l) }
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    if company.number > 0 { Flap(text: String(company.number), size: .number).accessibilityLabel("Interview \(company.number)") }
                    else if let at = company.at { Text(Words.ago(at, now: now)).font(.rf(14)).foregroundColor(Look.lilac) }
                }
            }
            .padding(.vertical, 10).frame(minHeight: 60)
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("company-" + company.key)
    }
    private func say(_ l: CompanyLine) -> some View {
        Text(l.text).font(.rf(15, .bold)).foregroundColor(l.tone == .his ? Look.lamp : l.tone == .person ? Look.leaf : Look.lilac).padding(.top, 3)
    }
}
