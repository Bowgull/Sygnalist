import AppIntents
import SwiftUI
import SygnalistCore
import WidgetKit

/// The widget asks the Mac itself. It shares nothing with the app, so it carries its own copy of the address.
struct Asker: TimelineProvider {
    private static let files = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    /// One for the whole widget: the list and the keys run in the same place.
    static let box = Outbox(file: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("taps.json"))
    static var mac: Mac? { Mac(address: Bundle.main.object(forInfoDictionaryKey: "MacAddress") as? String ?? "") }
    /// What didn't make it, until the next tap or an hour has gone.
    static let trouble = files.appendingPathComponent("trouble.txt")
    private static let shelf = Shelf(file: files.appendingPathComponent("state.json"))
    /// Not oftener than iOS allows: about 40 to 70 times a day.
    private static let every: TimeInterval = 20 * 60
    /// A short trail of what the widget did, sent with the next ask so the Mac's log shows what happened on the phone.
    private static let trail = files.appendingPathComponent("trail.txt")
    /// What iOS counts against the widget's memory limit (about 30 MB), as "12.3MB".
    static func megabytes() -> String {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return ok == KERN_SUCCESS ? String(format: "%.1fMB", Double(info.phys_footprint) / 1_048_576) : "?"
    }
    static func note(_ what: String) {
        let kept = (try? String(contentsOf: trail)) ?? ""
        let line = Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).second(.twoDigits)) + " " + what
        try? String((kept + (kept.isEmpty ? "" : ", ") + line).suffix(200)).write(to: trail, atomically: true, encoding: .utf8)
    }

    struct Entry: TimelineEntry { var glance: Glance; var date: Date { glance.at } }

    func placeholder(in context: Context) -> Entry { Entry(glance: Glance(at: Date(), reached: true)) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { Task { completion(Entry(glance: await ask())) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let g = await ask()
            Asker.note("timeline " + (g.state == nil ? "empty" : "ok") + " mem " + Asker.megabytes())
            // The same answer again and again, so "5 min ago" stays true without asking.
            let ticks = (0..<10).map { Double($0) * 60 } + stride(from: 600.0, to: 7200, by: 300)
            completion(Timeline(entries: ticks.map { var e = g; e.at = g.at + $0; return Entry(glance: e) }, policy: .after(g.at + Asker.every)))
        }
    }

    func ask() async -> Glance {
        var g = Glance(at: Date())
        guard let mac = Asker.mac else { g.hasAddress = false; return g }
        await Asker.send(to: mac)               // anything that waited for the Mac goes first
        let said = (try? String(contentsOf: Asker.trail)) ?? ""
        try? FileManager.default.removeItem(at: Asker.trail)
        do {
            let data = try await mac.answer(why: said)
            g.state = try MacState.read(data)
            try? Asker.shelf.keep(data)
            Asker.note("read ok")
        } catch { g.reached = false; g.state = Asker.shelf.read(); Asker.note("failed " + String(describing: error).prefix(60)) }
        g.heard = g.state?.at
        g.state = g.state?.applying(await Asker.box.waiting, now: g.at)
        if let kept = try? FileManager.default.attributesOfItem(atPath: Asker.trouble.path)[.modificationDate] as? Date, g.at.timeIntervalSince(kept) < 3600 { g.trouble = try? String(contentsOf: Asker.trouble) }
        for name in Set((g.state?.today(now: g.at).feed(now: g.at, acting: true) ?? []).prefix(6).compactMap(\.logo)) { g.logos[name] = await logo(name, mac) }
        return g
    }
    static func send(to mac: Mac) async {
        let news = await box.flush(to: mac), bad = news.refused + news.bad
        if let last = bad.last { try? ("Didn't work: " + last.title).write(to: trouble, atomically: true, encoding: .utf8) }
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

/// A key on a row. It carries the whole tap as he saw it, so what he said yes to is what goes, or nothing does.
struct Act: AppIntent {
    static let title: LocalizedStringResource = "Act"
    static let isDiscoverable = false
    @Parameter(title: "Tap") var tap: String
    init() {}
    init(_ tap: Tap) { self.tap = (try? JSONEncoder().encode(tap)).map { String(decoding: $0, as: UTF8.self) } ?? "" }
    func perform() async throws -> some IntentResult {
        try? FileManager.default.removeItem(at: Asker.trouble)
        let made = try JSONDecoder().decode(Tap.self, from: Data(tap.utf8))
        try await Asker.box.add(made)                 // written down first: no Mac right now means it goes next time
        if let mac = Asker.mac { await Asker.send(to: mac) }
        return .result()
    }
}

struct Large: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "large", provider: Asker()) { e in
            let _ = Asker.note("large drew " + (e.glance.state == nil ? "empty" : "rows") + " mem " + Asker.megabytes())
            LargeFace(glance: e.glance) { Button(intent: AskAgain()) { AgainFace() }.buttonStyle(.plain).accessibilityLabel("Ask the Mac again") } key: { act in
                Button(intent: Act(act.tap)) { ActFace(act: act) }.buttonStyle(.plain).accessibilityLabel(act.tap.title)
            }
            .containerBackground(for: .widget) { WideForest(time: e.glance.state?.timeOfDay ?? .night, tall: true) }
        }
        .configurationDisplayName("Sygnalist").description("What needs you, with keys.")
        .supportedFamilies([.systemLarge]).contentMarginsDisabled()
    }
}

struct Medium: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "medium", provider: Asker()) { e in
            let _ = Asker.note("medium drew " + (e.glance.state == nil ? "empty" : "rows"))
            MediumFace(glance: e.glance) { Button(intent: AskAgain()) { AgainFace() }.buttonStyle(.plain).accessibilityLabel("Ask the Mac again") }
                .containerBackground(for: .widget) { WideForest(time: e.glance.state?.timeOfDay ?? .night) }
        }
        .configurationDisplayName("Sygnalist").description("What needs you.")
        .supportedFamilies([.systemMedium]).contentMarginsDisabled()
    }
}

/// The Lock Screen box: the next interview. Its own timeline turns the days over at midnight and counts down on the day,
/// from what the Mac last said, so none of that waits for the Mac.
struct LockAsker: TimelineProvider {
    struct Entry: TimelineEntry { var date: Date; var line: LockLine? }
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), line: nil) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        Task { let g = await Asker().ask(); completion(Entry(date: g.at, line: LockLine.of(g.state?.interview(now: g.at), now: g.at))) }
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let g = await Asker().ask(), iv = g.state?.interview(now: g.at)
            let entries = LockLine.changes(iv, from: g.at).map { Entry(date: $0, line: LockLine.of(iv, now: $0)) }
            completion(Timeline(entries: entries, policy: .after(g.at + 30 * 60)))
        }
    }
}

struct Lock: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "lock", provider: LockAsker()) { e in
            LockFace(line: e.line)
        }
        .configurationDisplayName("Next interview").description("How long until your next interview.")
        .supportedFamilies([.accessoryRectangular])
    }
}

@main struct Widgets: WidgetBundle {
    var body: some Widget {
        Medium()
        Lock()
        ScanLive()
        Large()
    }
}
