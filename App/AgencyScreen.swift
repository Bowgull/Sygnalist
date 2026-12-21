import SwiftUI
import SygnalistCore

/// Someone who finds him jobs, on the pipeline.
struct AgencyRow: View {
    var agency: Agency
    @EnvironmentObject private var store: Store
    var body: some View {
        Button { Buzz.key(); store.path.append(agency.key) } label: {
            HStack(alignment: .top, spacing: 12) {
                Logo(named: agency.logo)
                Side(spacing: 8, alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(agency.name).font(.rf(17, .bold)).foregroundColor(Look.cream)
                        Text(agency.line).font(.rf(15)).foregroundColor(Look.lilac)
                        if !agency.jobs.isEmpty { Text(agency.jobs.map(\.name).joined(separator: ", ")).font(.rf(15, .bold)).foregroundColor(Look.leaf).padding(.top, 3) }
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    if let at = agency.at { Text(Words.ago(at, now: store.now)).font(.rf(14)).foregroundColor(Look.lilac) }
                }
            }
            .padding(.vertical, 10).frame(minHeight: 60)
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("agency-" + agency.key)
    }
}

/// The jobs that came through it, who he knows there, and what was said.
struct AgencyPage: View {
    var agency: Agency
    @EnvironmentObject private var store: Store
    var body: some View {
        let now = store.now
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Logo(named: agency.logo, size: 64)
                VStack(alignment: .leading, spacing: 0) {
                    Text(agency.name).font(.rf(28, .heavy)).foregroundColor(Look.cream).accessibilityAddTraits(.isHeader)
                    Text(agency.stands(now)).font(.rf(17)).foregroundColor(Look.lilac)
                    if let at = agency.at { Text("Last spoke " + Words.since(at, now: now)).font(.rf(17, .semibold)).foregroundColor(Look.cream) }
                }
            }
            if agency.jobs.isEmpty { Text("No jobs through them yet.").font(.rf(20, .bold)).foregroundColor(Look.cream).padding(.top, 20).padding(.bottom, 8) } else {
                Heading("Jobs through them")
                ForEach(Array(agency.jobs.enumerated()), id: \.offset) { i, j in
                    if i > 0 { Rectangle().fill(Look.line).frame(height: 1) }
                    job(j, now)
                }
            }
            if !agency.folk.isEmpty {
                Heading("People here")
                ForEach(Array(agency.folk.enumerated()), id: \.offset) { _, p in PersonRow(name: p.name, title: p.title, stands: p.at.map { Words.since($0, now: now) } ?? "", said: true) }
            }
            if !agency.story.isEmpty { Heading("So far"); ForEach(agency.story) { StoryRow(moment: $0, last: $0.id == agency.story.last?.id, company: agency.name) } }
            Button { store.tray = .ask(card: nil, key: agency.key, name: agency.name) } label: { HStack(spacing: 6) { TalkBubble(); Text("Ask about " + agency.name) } }.buttonStyle(LinkStyle()).padding(.top, 18)
        }
        .padding(.bottom, 36)
    }

    /// Opens the real company. One that isn't named yet has no page to open.
    @ViewBuilder private func job(_ j: Agency.Job, _ now: Date) -> some View {
        let c = store.shown?.company(j.key, at: now)
        let row = HStack(alignment: .top, spacing: 12) {
            Logo(named: j.logo)
            VStack(alignment: .leading, spacing: 0) {
                Text(j.name).font(.rf(17, .bold)).foregroundColor(Look.cream)
                if let role = j.role { Text(role).font(.rf(15)).foregroundColor(Look.lilac) }
                if let l = c?.interviewLine(now) { Text(l.text).font(.rf(15, .bold)).foregroundColor(l.tone == .his ? Look.lamp : Look.lilac).padding(.top, 3) }
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            if let c, c.number > 0 { Flap(text: String(c.number), size: .number).accessibilityLabel("Interview \(c.number)") } else if let at = j.at { Text(Words.ago(at, now: now)).font(.rf(14)).foregroundColor(Look.lilac) }
        }
        .padding(.vertical, 10).frame(minHeight: 60)
        if c != nil { Button { Buzz.key(); store.path.append(j.key) } label: { row }.buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("company-" + j.key) } else { row.accessibilityElement(children: .combine) }
    }
}
