import SwiftUI
import SygnalistCore
import WidgetKit
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// The Lock Screen box. iOS draws it in one tint over the wallpaper, so no colours and no logos.
struct LockFace: View {
    var line: LockLine?
    var body: some View {
        if let line {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) { IconView(.video, size: 13); Text(line.head) }
                    .font(.system(size: 12, weight: .bold, design: .rounded)).opacity(0.75)
                Text(line.big).font(.system(size: 22, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7).widgetAccentable()
                Text(line.foot).font(.system(size: 13, weight: .semibold, design: .rounded)).opacity(0.85).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(line.head), \(line.big). \(line.foot)")
            .widgetURL(line.place.url)
            .containerBackground(for: .widget) { AccessoryWidgetBackground() }
        } else {
            Color.clear.containerBackground(for: .widget) { Color.clear }       // no interview: nothing at all
        }
    }
}

/// The scan card, on the Lock Screen and in the Dynamic Island.
struct ScanFace: View {
    var card: ScanCard
    var stale = false
    var body: some View {
        let ink = card.done ? Color(hex: 0x8FD18B) : Look.gold
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                IconView(card.done ? .check : .binoculars, size: 22).foregroundColor(Color(hex: card.done ? 0x0E3A1C : 0x2A1C00))
                    .frame(width: 34, height: 34).background(RoundedRectangle(cornerRadius: 9).fill(ink))
                VStack(alignment: .leading, spacing: 1) {
                    Text(card.title).font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundColor(Look.cream)
                    Text(stale && !card.done ? (card.board.map { "Last seen on " + $0 } ?? "Starting") : card.line)
                        .font(.system(size: 13, design: .rounded)).foregroundColor(Look.lilac).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(card.count).font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundColor(ink).monospacedDigit()
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6).fill(Look.lilac.opacity(0.18))
                    RoundedRectangle(cornerRadius: 6).fill(ink).frame(width: max(10, g.size.width * card.share))
                }
            }
            .frame(height: 10)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 16)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(card.title). \(card.line). \(card.count)")
    }
}

#if canImport(ActivityKit) && os(iOS)
struct ScanLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ScanActivity.self) { c in
            ScanFace(card: c.state, stale: c.isStale)
                .activityBackgroundTint(Look.plate).activitySystemActionForegroundColor(Look.cream)
                .widgetURL(Place.today.url)
        } dynamicIsland: { c in
            let ink = c.state.done ? Color(hex: 0x8FD18B) : Look.gold
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { ScanFace(card: c.state, stale: c.isStale).padding(.horizontal, -16).padding(.vertical, -10) }
            } compactLeading: {
                IconView(c.state.done ? .check : .binoculars, size: 18).foregroundColor(ink)
            } compactTrailing: {
                Text(c.state.count).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(ink).monospacedDigit()
            } minimal: {
                IconView(c.state.done ? .check : .binoculars, size: 16).foregroundColor(ink)
            }
            .widgetURL(Place.today.url)
        }
    }
}
#endif
