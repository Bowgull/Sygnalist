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
    /// Where the Scan key's two taps stand.
    static let keyFile = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("scankey.json")
    static var key: ScanKey {
        get { (try? Data(contentsOf: keyFile)).flatMap { try? JSONDecoder().decode(ScanKey.self, from: $0) } ?? ScanKey() }
        set {
            try? FileManager.default.createDirectory(at: keyFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(newValue).write(to: keyFile, options: .atomic)
        }
    }
    /// Which page a size is on, and small's side. One file per size.
    private static func pagerFile(_ size: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("pages-" + size + ".json")
    }
    static func pager(_ size: String) -> Pager {
        (try? Data(contentsOf: pagerFile(size))).flatMap { try? JSONDecoder().decode(Pager.self, from: $0) } ?? Pager()
    }
    /// Changes the size's pager, and writes it only when something changed.
    @discardableResult static func pager(_ size: String, _ change: (inout Pager) -> Void) -> Pager {
        let old = pager(size)
        var new = old
        change(&new)
        if new != old {
            try? FileManager.default.createDirectory(at: pagerFile(size).deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(new).write(to: pagerFile(size), options: .atomic)
        }
        return new
    }
    /// A page or flip tap reaches nothing: the redraw after it reads what the phone has, once.
    private static func localFile(_ size: String) -> URL { files.appendingPathComponent("local-" + size) }
    static func drawLocally(_ size: String) { try? Data().write(to: localFile(size)) }
    /// True once after a page or flip tap, then cleared.
    static func takeLocal(_ size: String) -> Bool {
        guard FileManager.default.fileExists(atPath: localFile(size).path) else { return false }
        try? FileManager.default.removeItem(at: localFile(size))
        return true
    }
    static func size(_ family: WidgetFamily) -> String? {
        switch family {
        case .systemSmall: return "small"
        case .systemMedium: return "medium"
        case .systemLarge: return "large"
        default: return nil
        }
    }
    static let shelf = Shelf(file: files.appendingPathComponent("state.json"))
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
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { Task { completion(Entry(glance: await ask(context.family, context.displaySize))) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let g = await ask(context.family, context.displaySize)
            Asker.note("timeline " + (g.state == nil ? "empty" : "ok") + " mem " + Asker.megabytes())
            // Asks again sooner while a scan runs or on an interview's day, later at night: iOS allows about 40 to 70 a day.
            // The same answer again and again, so "5 min ago" stays true without asking.
            // And once more when the Scan key turns back by itself.
            var ticks = (0..<10).map { Double($0) * 60 } + stride(from: 600.0, to: 7200, by: 300)
            if let back = g.key.turnsBack, back > g.at { ticks.append(back.timeIntervalSince(g.at) + 0.5) }
            // And when an interview card turns by itself: into "today" at midnight, NOW at the start, gone an hour after.
            ticks += (g.state?.interviewTurns(after: g.at) ?? []).map { $0.timeIntervalSince(g.at) + 0.5 }
            completion(Timeline(entries: ticks.sorted().map { var e = g; e.at = g.at + $0; return Entry(glance: e) }, policy: .after(g.at + Refresh.wait(g.state, now: g.at))))
        }
    }

    /// - Parameters: family and display: the size asking, so only the page it shows has its pictures fetched.
    func ask(_ family: WidgetFamily? = nil, _ display: CGSize = .zero) async -> Glance {
        var g = Glance(at: Date())
        g.key = Asker.key
        guard let mac = Asker.mac else { g.hasAddress = false; return g }
        let size = family.flatMap(Asker.size)
        // After a page or flip tap: the last answer and the taps still waiting, no network, so the page turns at once.
        let local = size.map(Asker.takeLocal) ?? false
        if local {
            g.state = Asker.shelf.read()
            g.reached = false
            Asker.note("local " + (size ?? ""))
        } else {
            await Asker.send(to: mac)               // anything that waited for the Mac goes first
            let said = (try? String(contentsOf: Asker.trail)) ?? ""
            try? FileManager.default.removeItem(at: Asker.trail)
            do {
                let data = try await mac.answer(why: said)
                g.state = try MacState.read(data)
                try? Asker.shelf.keep(data)
                Asker.note("read ok")
            } catch { g.reached = false; g.state = Asker.shelf.read(); Asker.note("failed " + String(describing: error).prefix(60)) }
        }
        g.heard = g.state?.at
        g.taps = await Asker.box.waiting
        g.seen = g.state
        g.state = g.state?.applying(g.taps, now: g.at)
        guard let size, let shown = g.glimpse else { return g }
        // A new list goes back to the first page. A page or a flip tap brings the same list, so it stays.
        g.pager = Asker.pager(size) { $0.settle(size, sig: shown.sig) }
        if display.width > 0, display.height > 0 { g.size = display }
        // About 12 small pictures at most: the widget has about 30 MB. After a page tap only the ones already kept.
        for name in Glimpse.few(g.pictures(size)) { g.logos[name] = await logo(name, mac, kept: local) }
        return g
    }
    /// After a page or flip tap: the latest from the Mac, kept on the shelf so the next redraw shows it. Four seconds at most,
    /// and never in the tap's way: the tap has already redrawn from what the phone had.
    static func pull() async -> Bool {
        guard let mac = Mac(address: Bundle.main.object(forInfoDictionaryKey: "MacAddress") as? String ?? "", wire: WebWire(timeout: 4)) else { return false }
        let data: Data? = await withTaskGroup(of: Data?.self) { group in
            group.addTask { try? await mac.answer(why: "tap") }
            group.addTask { try? await Task.sleep(nanoseconds: 4_000_000_000); return nil }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        guard let data, (try? shelf.keep(data)) != nil else { note("pull none"); return false }
        note("pull ok")
        return true
    }
    /// Pulls in the background, then redraws that size from the phone again, with the fresh answer.
    static func pullThenRedraw(_ size: String) {
        Task.detached {
            guard await pull() else { return }
            drawLocally(size)
            WidgetCenter.shared.reloadTimelines(ofKind: size)
        }
    }
    static func send(to mac: Mac) async {
        let news = await box.flush(to: mac)
        for t in news.refused + news.bad { note("refused " + t.path) }
    }
    private func logo(_ name: String, _ mac: Mac, kept only: Bool = false) async -> Data? {
        let file = Asker.files.appendingPathComponent(String(name.map { $0.isLetter || $0.isNumber ? $0 : "_" }))
        if let kept = try? Data(contentsOf: file) { return kept }
        guard !only, let data = try? await mac.picture(name), UIImage(data: data) != nil else { return nil }
        try? data.write(to: file)
        return data
    }
}

/// A tap on Scan. The first only asks; the second sends the scan (or the stop) straight to the Mac.
/// iOS asks the widget for a new answer as soon as this ends, so the key changes at once.
struct ScanPress: AppIntent {
    static let title: LocalizedStringResource = "Scan"
    static let isDiscoverable = false
    func perform() async throws -> some IntentResult {
        let scan = Asker.shelf.read()?.applying(await Asker.box.waiting).scan ?? Scan()
        let r = Asker.key.press(scan, now: Date())
        Asker.key = r.key
        if let tap = r.tap {
            try await Asker.box.add(tap)
            if let mac = Asker.mac { await Asker.send(to: mac) }
        }
        return .result()
    }
}

/// A key on a row. It carries the whole tap as he saw it, so what he said yes to is what goes, or nothing does.
struct Act: AppIntent {
    static let title: LocalizedStringResource = "Act"
    static let isDiscoverable = false
    @Parameter(title: "Tap") var tap: String
    init() {}
    init(_ tap: Tap) { self.tap = (try? JSONEncoder().encode(tap)).map { String(decoding: $0, as: UTF8.self) } ?? "" }
    func perform() async throws -> some IntentResult {
        let made = try JSONDecoder().decode(Tap.self, from: Data(tap.utf8))
        try await Asker.box.add(made)                 // written down first: no Mac right now means it goes next time
        if let mac = Asker.mac { await Asker.send(to: mac) }
        return .result()
    }
}

/// The page key: the next page for that size, and back round after the last. It reaches nothing.
struct PagePress: AppIntent {
    static let title: LocalizedStringResource = "Next page"
    static let isDiscoverable = false
    @Parameter(title: "Size") var size: String
    @Parameter(title: "Pages") var of: Int
    init() {}
    init(_ size: String, of: Int) { self.size = size; self.of = of }
    func perform() async throws -> some IntentResult {
        Asker.drawLocally(size)
        Asker.pager(size) { $0.turn(size, of: of) }
        Asker.pullThenRedraw(size)             // the page has turned already; fresh news follows if the Mac answers
        return .result()
    }
}

/// Small's flip key: Needs you or New jobs.
struct FlipPress: AppIntent {
    static let title: LocalizedStringResource = "Needs or New"
    static let isDiscoverable = false
    @Parameter(title: "Size") var size: String
    init() {}
    init(_ size: String) { self.size = size }
    func perform() async throws -> some IntentResult {
        Asker.drawLocally(size)
        Asker.pager(size) { $0.flip(size) }
        Asker.pullThenRedraw(size)
        return .result()
    }
}

/// The real keys, for one size.
func keys(_ g: Glance, _ size: String) -> Keys {
    Keys(scan: { AnyView(scanKey(g, $0)) },
         act: { act, face in AnyView(Button(intent: Act(act.tap)) { face }.buttonStyle(.plain).accessibilityLabel(face.label)) },
         page: { of, face in AnyView(Button(intent: PagePress(size, of: of)) { face }.buttonStyle(.plain)) },
         flip: { face in AnyView(Button(intent: FlipPress(size)) { face }.buttonStyle(.plain)) })
}

func scanKey(_ g: Glance, _ height: CGFloat) -> some View {
    let face = ScanKeyFace(glance: g, height: height)
    return Button(intent: ScanPress()) { face }.buttonStyle(.plain).accessibilityLabel(face.label)
}

struct Large: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "large", provider: Asker()) { e in
            let _ = Asker.note("large drew " + (e.glance.state == nil ? "empty" : "rows") + " mem " + Asker.megabytes())
            LargeFace(glance: e.glance, keys: keys(e.glance, "large"))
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
            MediumFace(glance: e.glance, keys: keys(e.glance, "medium"))
                .containerBackground(for: .widget) { WideForest(time: e.glance.state?.timeOfDay ?? .night) }
        }
        .configurationDisplayName("Sygnalist").description("What needs you.")
        .supportedFamilies([.systemMedium]).contentMarginsDisabled()
    }
}

struct Small: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "small", provider: Asker()) { e in
            let _ = Asker.note("small drew " + (e.glance.state == nil ? "empty" : "rows"))
            SmallFace(glance: e.glance, keys: keys(e.glance, "small"))
                .containerBackground(for: .widget) { WideForest(time: e.glance.state?.timeOfDay ?? .night, square: true) }
        }
        .configurationDisplayName("Sygnalist").description("What needs you, one at a time.")
        .supportedFamilies([.systemSmall]).contentMarginsDisabled()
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
        Small()             // last, so medium stays the first page of the gallery
    }
}
