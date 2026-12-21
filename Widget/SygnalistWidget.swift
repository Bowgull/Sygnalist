import AppIntents
import SwiftUI
import SygnalistCore
import WidgetKit

/// The widget asks the Mac itself. It shares nothing with the app, so it carries its own copy of the address.
struct Asker: TimelineProvider {
    private static let files = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    private static let shelf = Shelf(file: files.appendingPathComponent("state.json"))
    /// Not oftener than iOS allows: about 40 to 70 times a day.
    private static let every: TimeInterval = 20 * 60

    struct Entry: TimelineEntry { var glance: Glance; var date: Date { glance.at } }

    func placeholder(in context: Context) -> Entry { Entry(glance: Glance(at: Date(), reached: true)) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { Task { completion(Entry(glance: await ask())) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let g = await ask()
            // The same answer again and again, so "5 min ago" stays true without asking.
            let ticks = (0..<10).map { Double($0) * 60 } + stride(from: 600.0, to: 7200, by: 300)
            completion(Timeline(entries: ticks.map { var e = g; e.at = g.at + $0; return Entry(glance: e) }, policy: .after(g.at + Asker.every)))
        }
    }

    private func ask() async -> Glance {
        var g = Glance(at: Date())
        let address = Bundle.main.object(forInfoDictionaryKey: "MacAddress") as? String ?? ""
        guard let mac = Mac(address: address) else { g.hasAddress = false; return g }
        do {
            let data = try await mac.answer()
            g.state = try MacState.read(data)
            try? Asker.shelf.keep(data)
        } catch { g.reached = false; g.state = Asker.shelf.read() }
        g.heard = g.state?.at
        for name in Set((g.state?.today(now: g.at).feed(now: g.at) ?? []).prefix(2).compactMap(\.logo)) { g.logos[name] = await logo(name, mac) }
        return g
    }
    private func logo(_ name: String, _ mac: Mac) async -> Data? {
        let file = Asker.files.appendingPathComponent(String(name.map { $0.isLetter || $0.isNumber ? $0 : "_" }))
        if let kept = try? Data(contentsOf: file) { return kept }
        guard let data = try? await mac.picture(name), UIImage(data: data) != nil else { return nil }
        try? data.write(to: file)
        return data
    }
}

/// A tap on the key. iOS asks the widget for a new answer as soon as this ends.
struct AskAgain: AppIntent {
    static let title: LocalizedStringResource = "Ask the Mac again"
    static let isDiscoverable = false
    func perform() async throws -> some IntentResult { .result() }
}

struct Medium: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "medium", provider: Asker()) { e in
            MediumFace(glance: e.glance) { Button(intent: AskAgain()) { AgainFace() }.buttonStyle(.plain).accessibilityLabel("Ask the Mac again") }
                .containerBackground(for: .widget) { WideForest(time: e.glance.state?.timeOfDay ?? .night) }
        }
        .configurationDisplayName("Sygnalist").description("What needs you.")
        .supportedFamilies([.systemMedium]).contentMarginsDisabled()
    }
}

@main struct Widgets: WidgetBundle { var body: some Widget { Medium() } }
