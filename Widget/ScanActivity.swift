import Foundation
import SygnalistCore
#if canImport(ActivityKit) && os(iOS)
import ActivityKit

/// The scan card, shared by the app (which starts, moves and ends it) and the widget (which draws it).
struct ScanActivity: ActivityAttributes {
    typealias ContentState = ScanCard
    var started: Date
}

/// There is no push for this copy of the app, so the card only moves while the app is open and reading the Mac.
/// Each update says how long it stays true; after that iOS marks it stale and the card says "Last seen on".
@MainActor enum ScanLiveCard {
    static let fresh: TimeInterval = 90
    static func follow(_ scan: Scan, now: Date = Date()) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let live = Activity<ScanActivity>.activities.first { $0.activityState == .active }
        guard let card = scan.card else {                               // stopped, failed or nothing: take it down
            if let live { Task { await live.end(nil, dismissalPolicy: .immediate) } }
            return
        }
        let content = ActivityContent(state: card, staleDate: card.done ? nil : now + fresh)
        if let live {
            Task {
                if card.done { await live.end(content, dismissalPolicy: .after(now + 4 * 60)) }      // green for a few minutes, then gone
                else { await live.update(content) }
            }
        } else if !card.done {
            _ = try? Activity.request(attributes: ScanActivity(started: scan.started ?? now), content: content)
        }
    }
}
#endif
