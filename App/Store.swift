import SwiftUI
import SygnalistCore

/// What slides up from the bottom.
enum Tray: Identifiable, Equatable {
    case ask(card: String?, key: String, name: String)
    case change(card: String, start: String? = nil)
    case questions(card: String)
    case paper(String, title: String)
    case time(company: String)
    case prep(company: String, start: PrepPlace)
    case due(id: String)
    case cover(card: String)
    case addInterview
    case stuck(id: String)
    var id: String { "\(self)" }
}

/// The one place that knows what the Mac said and what he tapped. Screens only read it.
@MainActor final class Store: ObservableObject {
    @Published private(set) var shown: MacState?
    @Published private(set) var offline = false
    @Published private(set) var waiting: [Tap] = []
    /// Things he has to hear about: a tap that didn't make it.
    @Published private(set) var news: [String] = []
    @Published private(set) var landed: [Card] = []
    @Published var path: [String] = []
    @Published var tab = 0
    @Published var tray: Tray?
    @Published var opened = Today.Opened()
    @Published var open: (id: String, group: ResumeGroup)?
    @Published var pick = Trail.Pick.all
    @Published var find = ""
    @Published var agenciesOpen = false
    @Published var quietOpen = false
    /// Each interview's prep as the Mac last sent it, by company key.
    @Published private(set) var preps: [String: PrepAnswer] = [:]
    /// What the Mac noticed: waiting for his Keep, or kept.
    @Published private(set) var learned: [Learned] = []
    private var learnedAt = Date.distantPast

    private(set) var mac: Mac?
    private let box: Outbox
    private let shelf: Shelf
    private let pictures: URL?
    private var raw: MacState?
    private var settled: [(tap: Tap, at: Date)] = []       // done on the Mac, not yet in what it said
    private var asked = 0, heard = 0
    private var wake = 0, pumping = false
    private var cache: [String: Image] = [:]
    /// Made-up data stands still in time, so its days always read the same.
    private let frozen: Bool
    private let launched = Date()

    init(mac: Mac?, folder: URL, pictures: URL?, frozen: Bool = false) {
        self.mac = mac; self.frozen = frozen; self.pictures = pictures
        box = Outbox(file: folder.appendingPathComponent("taps.json"))
        shelf = Shelf(file: folder.appendingPathComponent("state.json"))
        if !frozen { raw = shelf.read(); show() }
    }

    /// For pictures of a screen with nothing running behind it.
    init(showing state: MacState) {
        mac = nil; frozen = true; pictures = nil
        let nowhere = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        box = Outbox(file: nowhere); shelf = Shelf(file: nowhere)
        raw = state; shown = state
    }

    var now: Date { frozen ? (raw?.at ?? launched) + Date().timeIntervalSince(launched) : Date() }
    var hasAddress: Bool { mac != nil }

    func use(_ mac: Mac) { self.mac = mac; load(); poke() }

    /// Changed in the phone's Settings while the app was away.
    func moved(to address: String) { if !frozen, let new = Mac(address: address), new.address != mac?.address { use(new) } }

    /// From a row on the widget. It only ever opens something, never says yes to anything.
    func go(_ place: Place) {
        // Opened cold from the widget, the Mac hasn't answered yet: go once it has.
        guard shown != nil else { goLater = place; return }
        tray = nil; path = []; tab = 0
        let card: (String) -> Card? = { id in self.shown?.needs.first { $0.id == id } }
        switch place {
        case .today: break
        case .company(let key): if shown?.company(key, at: now) != nil { path = [key] }
        case .job(let id): opened.job = id
        case .questions(let id): if let c = card(id) { open = (id, c.group); if c.answers?.isEmpty == false { tray = .questions(card: id) } }
        case .card(let id):
            guard let c = card(id) else { return }
            switch c.kind {
            case .resume: open = (id, c.group)
            case .people: opened.adders = true; opened.adder = id
            default: opened.person = id
            }
        }
    }

    // MARK: Reading

    func load() { Task { await read() } }

    func read() async {
        guard let mac else { return }
        asked += 1
        let turn = asked, began = Date()
        do {
            let data = try await mac.answer()
            let state = try await Task.detached(priority: .userInitiated) { try MacState.read(data) }.value
            guard turn > heard else { return }              // a slow answer never replaces a newer one
            heard = turn
            if !frozen { try? shelf.keep(data) }
            if let raw { land(state.landed(since: raw)) }
            let news = !state.sameNews(as: raw)
            raw = state
            settled.removeAll { $0.at < began }
            #if os(iOS) && !TESTBUILD
            if !frozen { Task { await Reminders.match(state) } }
            #endif
            offline = false
            Buzz.on = state.settings["Tap buzz"] != "off"
            show()
            // The widgets redraw live while the app is open, and that costs them nothing: only when the Mac said something new.
            if news, !frozen { Finish.tellWidgets() }
            await loadLearned()
            if let key = path.last, !key.hasPrefix("~"), let s = shown, s.company(key, at: now) == nil, !s.agencies.contains(where: { $0.key == key }) { path.removeLast() }
        } catch is CancellationError {
        } catch { if turn > heard { offline = true } }
    }

    /// While the app is on screen: often when something is moving, now and then when nothing is.
    func watch() async {
        poke()
        while !Task.isCancelled {
            await read()
            let s = shown
            let talking = s?.talks.values.contains { $0.last?.isHis == true } == true
            let busy = s?.scan.isRunning == true || s?.line?.paused == false || s?.preparing.contains { !$0.hasFailed } == true || s?.needs.contains { $0.isSending || $0.send?.isBusy == true } == true
            try? await Task.sleep(nanoseconds: (talking ? 3 : busy ? 5 : 30) * 1_000_000_000)
        }
    }

    private var taps: [Tap] { settled.map(\.tap) + waiting }
    private var goLater: Place?
    private func show() {
        withAnimation(shown == nil || UIStill.on ? nil : Look.arrive) { shown = raw?.applying(taps) }
        #if canImport(ActivityKit) && os(iOS)
        if let s = shown { ScanLiveCard.follow(s.scan) }
        #endif
        if shown != nil, let p = goLater { goLater = nil; go(p) }
    }
    private func land(_ cards: [Card]) {
        guard !cards.isEmpty else { return }
        landed += cards
        Buzz.went()
        let ids = Set(cards.map(\.id))
        Task { try? await Task.sleep(nanoseconds: 20_000_000_000); withAnimation(Look.leave) { landed.removeAll { ids.contains($0.id) } } }
    }

    // MARK: Prep

    /// The prep with his taps that haven't reached the Mac yet.
    func prep(_ co: String) -> PrepAnswer? { preps[co]?.applying(taps, co: co) }
    func loadPrep(_ co: String) async {
        guard let mac, let got = try? await mac.prep(co) else { return }
        if preps[co] != got { withAnimation(UIStill.on ? nil : Look.arrive) { preps[co] = got } }
    }

    func loadLearned(now force: Bool = false) async {
        guard let mac, force || Date().timeIntervalSince(learnedAt) > 60 else { return }
        learnedAt = Date()
        if let got = try? await mac.learned(), got != learned { withAnimation(UIStill.on ? nil : Look.arrive) { learned = got } }
    }
    /// Waiting for his Keep or Forget, the ones he just answered gone at once.
    var noticed: [Learned] {
        let answered = Set(taps.filter { $0.path == "learn" }.compactMap(\.about))
        var seen = Set<String>()
        return (learned + preps.values.flatMap(\.learn)).filter { $0.isWaiting && !answered.contains($0.id) && seen.insert($0.id).inserted }
    }
    var kept: [Learned] {
        let answered = taps.filter { $0.path == "learn" }
        return learned.compactMap { l in
            if let t = answered.last(where: { $0.about == l.id }) { if t.text("do") == "forget" { return nil }; var k = l; k.state = "kept"; return k }
            return l.isKept ? l : nil
        }
    }

    // MARK: Tapping

    /// Written down first, then shown, then sent.
    func tap(_ tap: Tap?) {
        guard let tap else { Buzz.trouble(); load(); return }
        Buzz.key()
        if ["act", "approve", "applyforme", "invite", "due", "cover", "learn"].contains(tap.path) { Tock.play() }    // something cleared
        Task {
            do { try await box.add(tap) } catch Outbox.Trouble.tooLong { tell("Too long to send: " + tap.title); return } catch { tell("The phone couldn't save that tap: " + tap.title); return }
            waiting = await box.waiting
            show(); poke()
        }
    }
    /// Several that must reach the Mac in this order.
    func tap(_ taps: [Tap]) {
        guard !taps.isEmpty else { Buzz.trouble(); load(); return }
        Buzz.key()
        Task {
            for tap in taps {
                do { try await box.add(tap) } catch { tell("The phone couldn't save that tap: " + tap.title); break }
            }
            waiting = await box.waiting
            show(); poke()
        }
    }
    func undo(_ tap: Tap) {
        Buzz.key()
        Task {
            if (try? await box.takeBack(tap.mark)) != true { tell("Too late to undo: " + tap.title) }
            waiting = await box.waiting
            show(); poke()
        }
    }
    /// The one he can still take back, about this card or company.
    func pending(_ id: String) -> Tap? { waiting.first { ($0.about == id || $0.about == nil && $0.company == id) && !$0.tried && $0.due > Date() } }

    /// Everything counting down.
    var counting: Set<String> { Set(waiting.filter { !$0.tried && $0.due > Date() }.compactMap(\.about)) }
    /// Lays one out, and the one before folds.
    func lay(_ change: (inout Today.Opened) -> Void) { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { change(&opened) } }

    /// Sends what waits. One runner, woken by every tap.
    func poke() { wake += 1; if !pumping { pumping = true; Task { await pump() } } }
    private func pump() async {
        defer { pumping = false }
        while let mac {
            let seen = wake
            let got = await box.flush(to: mac)
            waiting = await box.waiting
            if !got.done.isEmpty || !got.refused.isEmpty || !got.bad.isEmpty {
                settled += got.done.map { ($0, Date()) }
                for t in got.refused where ["change", "okanswers", "note", "time", "ask", "prepmine", "prepq", "slot", "learn"].contains(t.path) { tell("The Mac didn't take it: " + t.title) }
                for t in got.late { tell("Didn't reach the Mac: " + t.title) }
                for t in got.changed { tell("It changed, so it wasn't sent. Look again: " + t.title) }
                for t in got.unsure { tell("No answer from the Mac, so check this one: " + t.title) }
                if got.done.contains(where: { ["approve", "applyforme", "person", "invite"].contains($0.path) }) { Buzz.went() }
                // The prep first: the next read lets go of the taps it was showing.
                if got.done.contains(where: { ["learn", "prepq"].contains($0.path) }) { await loadLearned(now: true) }
                var cos = Set(got.done.filter { ["prepmine", "prepq"].contains($0.path) }.compactMap(\.company))
                if got.done.contains(where: { $0.path == "learn" }) { cos.formUnion(preps.filter { !$0.value.learn.isEmpty }.keys) }   // his answer leaves the sheet's list too
                for co in cos { await loadPrep(co) }
                await read()
            }
            show()
            if wake != seen { continue }
            if waiting.isEmpty { return }
            let until = min(await box.nextDue.flatMap { $0 > Date() ? $0 : nil } ?? .distantFuture, Date() + 15)
            while Date() < until, wake == seen { try? await Task.sleep(nanoseconds: 200_000_000) }
        }
    }

    private func tell(_ text: String) { Buzz.trouble(); withAnimation(Look.arrive) { news.append(text) } }
    func hush(_ text: String) { withAnimation(Look.leave) { news.removeAll { $0 == text } } }

    // MARK: Pictures

    func pictureNow(_ named: String?) -> Image? { named.flatMap { cache[$0] } }
    func picture(_ named: String?) async -> Image? {
        guard let named, let path = Mac.picturePath(named) else { return nil }
        // The version is in the name, so a new logo is a new file.
        let file = pictures?.appendingPathComponent(String(named.map { $0.isLetter || $0.isNumber ? $0 : "_" }) + ".png")
        if path.hasPrefix("logo"), let file, let data = try? Data(contentsOf: file), let image = Image(data: data) { cache[named] = image; return image }
        guard let data = try? await mac?.picture(named), let image = Image(data: data) else { return nil }
        if path.hasPrefix("logo") {
            cache[named] = image
            if let file { try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true); try? data.write(to: file) }
        }
        return image
    }
    func preload(_ pictures: [String: Image]) { cache.merge(pictures) { $1 } }
}

/// Reduce Motion, for the moves that aren't inside a view.
enum UIStill {
    @MainActor static var on: Bool {
        #if os(iOS)
        return UIAccessibility.isReduceMotionEnabled
        #else
        return true
        #endif
    }
}
