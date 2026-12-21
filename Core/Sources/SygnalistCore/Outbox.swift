import Foundation

/// His taps, kept on the phone until the Mac has them. Survives the app being closed.
public actor Outbox {
    public enum Trouble: Error { case tooLong }

    public struct News: Equatable, Sendable {
        public var done: [Tap] = []
        public var refused: [Tap] = []
        public var late: [Tap] = []      // waited too long and did not run: he is told
        public var changed: [Tap] = []   // what he said yes to is not what the Mac has any more: not sent, he is told
        public var unsure: [Tap] = []    // it left the phone, no answer ever came, and it is too old to send again: he is told
        public init() {}
        /// The ones he has to hear about.
        public var bad: [Tap] { late + changed + unsure }
    }

    private let file: URL
    private var taps: [Tap]
    private var running = false

    public init(file: URL) {
        self.file = file
        guard let data = try? Data(contentsOf: file) else { taps = []; return }
        if let read = try? JSONDecoder().decode(Lossy<Tap>.self, from: data) { taps = read.rows; return }
        taps = []
        try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("bad"))    // kept aside, never written over
    }

    public var waiting: [Tap] { taps }
    /// When the next one he can still take back is due.
    public var nextDue: Date? { taps.map(\.due).filter { $0 != .distantPast }.min() }

    /// Written down before it is sent. Throws if it can't be, so a tap is never shown as taken when it isn't.
    /// The same tap twice while the first still waits is one tap.
    @discardableResult
    public func add(_ tap: Tap) throws -> Bool {
        if taps.contains(where: { $0.path == tap.path && $0.body == tap.body }) { return false }
        guard try JSONEncoder().encode(tap.body).count <= Tap.most else { throw Trouble.tooLong }
        try write(taps.filter { $0.tried || $0.replaces == nil || $0.replaces != tap.replaces } + [tap])
        return true
    }

    /// Undo. False when it already left.
    @discardableResult
    public func takeBack(_ mark: String) throws -> Bool {
        guard let tap = taps.first(where: { $0.mark == mark }), !tap.tried else { return false }
        try write(taps.filter { $0.mark != mark })
        return true
    }

    /// Sends what waits, in the order he tapped. Stops at the first one that gets no answer, so nothing overtakes it.
    /// One he can still take back is left alone, and so is anything after it about the same card.
    public func flush(to mac: Mac, now: @Sendable () -> Date = { Date() }) async -> News {
        var news = News()
        guard !running else { return news }
        running = true
        defer { running = false }
        while let tap = next(now()) {
            if now().timeIntervalSince(tap.at) > tap.patience {
                if tap.tried { news.unsure.append(tap) } else { news.late.append(tap) }
                finish(tap)
                continue
            }
            if tap.needsALook {
                guard let state = try? await mac.state() else { return news }
                // He can press Undo while the Mac is being asked.
                guard taps.contains(where: { $0.mark == tap.mark }) else { continue }
                if !(tap.tried && state.knowsMarks) {
                    switch tap.look(at: state) {
                    case .landed: news.done.append(tap); finish(tap); continue
                    case .changed: news.changed.append(tap); finish(tap); continue
                    case .go: break
                    }
                }
            }
            // Written down as tried before it goes: if the app is killed now, the next start knows it may have run.
            guard (try? write(taps.map { t in var t = t; if t.mark == tap.mark { t.tried = true }; return t })) != nil else { return news }
            switch await mac.send(tap) {
            case .done: news.done.append(tap)
            // A second try the Mac says no to: the first one had landed. The next look shows how it stands.
            case .refused: if tap.tried { news.done.append(tap) } else { news.refused.append(tap) }
            case .notSent:
                if !tap.tried { try? write(taps.map { t in var t = t; if t.mark == tap.mark { t.tried = false }; return t }) }
                return news
            case .noAnswer: return news
            }
            finish(tap)
        }
        return news
    }

    private func next(_ now: Date) -> Tap? {
        var held: Set<String> = []
        for tap in taps {
            if tap.due > now { held.insert(tap.subject); continue }
            if !held.contains(tap.subject) { return tap }
        }
        return nil
    }

    /// If this can't be written the tap is looked at again later, already marked as tried.
    private func finish(_ tap: Tap) { try? write(taps.filter { $0.mark != tap.mark }) }

    private func write(_ new: [Tap]) throws {
        defer { if new.count < taps.count { taps = new } }          // a finished tap leaves the list even if the disk is full
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(new).write(to: file, options: .atomic)
        taps = new
    }
}

/// The Mac's last good answer, for when it can't be reached.
public struct Shelf: Sendable {
    private let file: URL
    public init(file: URL) { self.file = file }
    public func read() -> MacState? { (try? Data(contentsOf: file)).flatMap { try? MacState.read($0) } }
    /// Only a good answer is kept.
    public func keep(_ data: Data) throws {
        _ = try MacState.read(data)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}
