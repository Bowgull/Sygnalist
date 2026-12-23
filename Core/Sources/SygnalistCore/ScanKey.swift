import Foundation

/// The Scan key on the Home Screen widget, the same one the Claude widget had (2026-12-21): always two taps.
/// Scan (or Resume) asks "Start scan?" for 30 seconds and the second tap starts it. While it scans, a tap arms Stop
/// for 2 minutes and the second tap stops it. A stray tap never starts or stops anything.
public struct ScanKey: Codable, Equatable, Sendable {
    public static let askFor: TimeInterval = 30
    public static let armFor: TimeInterval = 120

    /// When the first tap asked, and when Stop was armed.
    public var sure: Date?
    public var arm: Date?
    public init(sure: Date? = nil, arm: Date? = nil) { self.sure = sure; self.arm = arm }

    public enum Face: Equatable, Sendable { case scan, resume, ask, askResume, scanning, stop, stopping }

    public func face(_ scan: Scan, now: Date) -> Face {
        if scan.stopping { return .stopping }
        if scan.isRunning { return armed(now) ? .stop : .scanning }
        let stopped = scan.status == .stopped
        if asking(now) { return stopped ? .askResume : .ask }
        return stopped ? .resume : .scan
    }

    /// One tap. Returns the key as it is after the tap, and the tap for the Mac when this one is the second.
    public func press(_ scan: Scan, now: Date) -> (key: ScanKey, tap: Tap?) {
        switch face(scan, now: now) {
        case .stopping: return (self, nil)
        case .scanning: return (ScanKey(arm: now), nil)
        case .stop: return (ScanKey(), Tap.stopScan())
        case .scan, .resume: return (ScanKey(sure: now), nil)
        case .ask: return (ScanKey(), Tap.scan())
        case .askResume: return (ScanKey(), Tap.resumeScan())
        }
    }

    /// When the key turns back by itself, so the widget can redraw then.
    public var turnsBack: Date? { sure.map { $0 + ScanKey.askFor } ?? arm.map { $0 + ScanKey.armFor } }

    func asking(_ now: Date) -> Bool { sure.map { now >= $0 && now.timeIntervalSince($0) < ScanKey.askFor } ?? false }
    func armed(_ now: Date) -> Bool { arm.map { now >= $0 && now.timeIntervalSince($0) < ScanKey.armFor } ?? false }
}

extension ScanKey.Face {
    /// The word on the key, and what VoiceOver says.
    public var word: String {
        switch self {
        case .scan: return "Scan"
        case .resume: return "Resume"
        case .ask: return "Start scan?"
        case .askResume: return "Resume scan?"
        case .scanning: return "Scanning"
        case .stop: return "Stop"
        case .stopping: return "Stopping"
        }
    }
}
