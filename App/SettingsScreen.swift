import SwiftUI
import SygnalistCore
#if os(iOS)
import UserNotifications
#endif

/// The app's own settings, as the web app has them, ending with what Claude learned. Nothing is learned without his Keep.
struct SettingsPage: View {
    var state: MacState
    @EnvironmentObject private var store: Store
    @State private var editing: String?
    @State private var text = ""
    @State private var pings = "…"
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Settings").font(.rf(26, .heavy)).foregroundColor(Look.cream).padding(.horizontal, 12).frame(minHeight: 46)
                .background(KeyFace(fill: Look.plate, lip: 4)).accessibilityAddTraits(.isHeader)
            Button { Buzz.key(); store.path.append("~done") } label: {
                SetRow("Done") { HStack(spacing: 2) { Text("What went out"); IconView(.next, size: 16) } }
            }
            .buttonStyle(RowStyle()).accessibilityIdentifier("done-log")
            Section_("Pings and quiet hours") {
                SetRow("This phone") {
                    if pings == "Turn on" { Button { ask() } label: { HStack(spacing: 6) { IconView(.check, size: 16); Text("Turn on") } }.buttonStyle(KeyStyle(kind: .gold)) }
                    else { Text(pings).foregroundColor(pings == "On" ? Look.yes : Look.brown).fontWeight(pings == "On" ? .bold : .regular) }
                }
                ForEach(["Scan finished", "A recruiter replied", "New interview", "Day before an interview"], id: \.self) { switchRow($0, on: true) }
                switchRow("Quiet hours", on: false)
            }
            Section_("What I'm looking for") { ForEach(["Pay floor", "Places", "Job types", "Never list"], id: \.self) { valueRow($0) } }
            Section_("Look and feel") {
                switchRow("Tap buzz", on: true)
                SetRow("Sounds") {
                    Button { Buzz.key(); sounds.toggle(); if sounds { Tock.play() } } label: { Text(sounds ? "On" : "Off").font(.rf(13, .bold)).frame(minWidth: 52, minHeight: 30) }
                        .buttonStyle(SwitchStyle(on: sounds)).accessibilityLabel("Sounds").accessibilityValue(sounds ? "On" : "Off").accessibilityHint("A soft tock when something is cleared. The silent switch mutes it.")
                        .accessibilityIdentifier("switch-Sounds")
                }
                SetRow("Motion") { Text("Follows your iPhone") }
                SetRow("Light") { Text("Follows the clock") }
            }
            Section_("The Mac") {
                SetRow("Mac") { Text(store.offline ? "Can't reach" : "Awake").fontWeight(.bold).foregroundColor(store.offline ? Look.rust : Color(hex: 0x1E5E8A)) }
                SetRow("Last Gmail sort") { Text(state.mailSorted.map { day($0) } ?? "Not yet") }
                SetRow("Last scan") { Text(state.scan.isRunning ? "Scanning" : state.scan.status == .failed ? "Stopped early" : state.scan.finished.map { day($0) } ?? "Not yet") }
                switchRow("Pause sorting", on: false)
            }
            Section_("What Claude learned") {
                let kept = store.kept
                if kept.isEmpty { SetRow("Nothing yet. When Claude notices something, it asks you first.", plain: true) { EmptyView() } }
                ForEach(kept) { k in
                    SetRow(k.text, plain: true) {
                        Button { store.tap(.learn(k.id, keep: false)) } label: { Text("Forget") }.buttonStyle(KeyStyle(kind: .plate)).accessibilityLabel("Forget: " + k.text)
                    }
                }
            }
        }
        .padding(.bottom, 120)   // the last row can scroll clear of the frame
        .task { await store.loadLearned(now: true); await look() }
    }

    private func day(_ at: Date) -> String { DoneLog.dayWord(at, now: store.now) + " " + Words.clock(at) }

    @AppStorage("sounds") private var sounds = true
    private func switchRow(_ k: String, on start: Bool) -> some View {
        let on = state.settings[k].map { $0 != "off" } ?? start
        return SetRow(k) {
            Button { Buzz.key(); store.tap(.setting(k, on ? "off" : "on")) } label: { Text(on ? "On" : "Off").font(.rf(13, .bold)).frame(minWidth: 52, minHeight: 30) }
                .buttonStyle(SwitchStyle(on: on)).accessibilityLabel(k).accessibilityValue(on ? "On" : "Off").accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("switch-" + k)
        }
    }

    @ViewBuilder private func valueRow(_ k: String) -> some View {
        if editing == k {
            VStack(alignment: .leading, spacing: 8) {
                Text(k).font(.rf(15, .semibold))
                TextField("", text: $text).font(.rf(16)).padding(10).background(RoundedRectangle(cornerRadius: 8).fill(Look.card))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0xCDB487), lineWidth: 2)).accessibilityLabel(k)
                HStack(spacing: 8) {
                    Button { store.tap(.setting(k, text.trimmingCharacters(in: .whitespacesAndNewlines))); editing = nil } label: { HStack(spacing: 6) { IconView(.check); Text("Save") } }.buttonStyle(KeyStyle(kind: .gold, wide: true))
                    Button { Buzz.key(); editing = nil } label: { HStack(spacing: 6) { IconView(.x); Text("Cancel") } }.buttonStyle(KeyStyle(kind: .no, wide: true))
                }
            }
            .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment)).foregroundColor(Look.ink)
        } else {
            Button { Buzz.key(); text = state.settings[k] ?? ""; editing = k } label: {
                SetRow(k) { HStack(spacing: 2) { Text(state.settings[k] ?? "").lineLimit(1); IconView(.next, size: 16) } }
            }
            .buttonStyle(RowStyle())
        }
    }

    private func look() async {
        #if os(iOS)
        let s = await UNUserNotificationCenter.current().notificationSettings()
        switch s.authorizationStatus {
        case .authorized, .provisional, .ephemeral: pings = "On"
        case .denied: pings = "Off in iPhone Settings"
        default: pings = "Turn on"
        }
        #else
        pings = "Not on this computer"
        #endif
    }
    private func ask() {
        Buzz.key()
        #if os(iOS)
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]); await look() }
        #endif
    }
}

/// A gold label on a plate, then its rows.
struct Section_<Rows: View>: View {
    var title: String
    @ViewBuilder var rows: Rows
    init(_ title: String, @ViewBuilder rows: () -> Rows) { self.title = title; self.rows = rows() }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.rf(15, .bold)).foregroundColor(Look.gold).padding(.horizontal, 9).frame(minHeight: 26)
                .background(KeyFace(fill: Look.plate, lip: 2)).accessibilityAddTraits(.isHeader)
            rows
        }
    }
}

/// One setting: its name on the left, its value or key on the right, on parchment.
struct SetRow<Right: View>: View {
    var name: String
    var plain = false
    @ViewBuilder var right: Right
    init(_ name: String, plain: Bool = false, @ViewBuilder right: () -> Right) { self.name = name; self.plain = plain; self.right = right() }
    var body: some View {
        Side(spacing: 8) {
            Text(name).font(.rf(plain ? 16 : 15, plain ? .regular : .semibold)).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            right.font(.rf(15)).foregroundColor(Look.brown)
        }
        .padding(.horizontal, 10).padding(.vertical, 6).frame(minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 10).fill(Look.parchment)).foregroundColor(Look.ink)
        .accessibilityElement(children: .combine)
    }
}

/// On is gold, Off is grey. A little key that goes down.
struct SwitchStyle: ButtonStyle {
    var on: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundColor(on ? Look.goldInk : .white)
            .offset(y: configuration.isPressed ? 1 : -1)
            .background(KeyFace(fill: on ? Look.gold : Look.off, lip: configuration.isPressed ? 2 : 4))
    }
}

/// What went out, by day.
struct DoneLog: View {
    var state: MacState
    @EnvironmentObject private var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Done").font(.rf(26, .heavy)).foregroundColor(Look.cream).padding(.horizontal, 12).frame(minHeight: 46)
                .background(KeyFace(fill: Look.plate, lip: 4)).accessibilityAddTraits(.isHeader).padding(.bottom, 10)
            if state.done.isEmpty { Text("Nothing yet").font(.rf(15)).foregroundColor(Look.lilac) }
            let rows = state.done.map { (at: Date(timeIntervalSince1970: $0.at / 1000), text: $0.text) }
            ForEach(Array(rows.enumerated()), id: \.offset) { n, r in
                let d = DoneLog.dayWord(r.at, now: store.now)
                if n == 0 || DoneLog.dayWord(rows[n - 1].at, now: store.now) != d {
                    Text(d).font(.rf(15, .bold)).foregroundColor(Look.gold).padding(.horizontal, 9).frame(minHeight: 26).background(KeyFace(fill: Look.plate, lip: 2))
                        .padding(.top, n == 0 ? 0 : 14).accessibilityAddTraits(.isHeader)
                }
                SetRow(r.text, plain: true) { Text(Words.clock(r.at)) }
            }
        }
        .padding(.bottom, 36)
    }
    /// "Today", "Yesterday", "Mon Dec 15"
    static func dayWord(_ at: Date, now: Date) -> String {
        let d = Words.days(from: at, to: now)
        if d == 0 { return "Today" }
        if d == 1 { return "Yesterday" }
        return Words.weekday(at).prefix(3) + " " + Words.day(at)
    }
}

/// On Today: Claude noticed something about what he likes or skips, and asks before it keeps it.
struct Noticed: View {
    var learned: Learned
    @EnvironmentObject private var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Claude noticed").font(.rf(15, .bold)).foregroundColor(Look.rust)
            Text(learned.text).font(.rf(17)).padding(.top, 6).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button { store.tap(.learn(learned.id, keep: false)) } label: { Text("Forget") }.buttonStyle(KeyStyle(kind: .plate, wide: true)).accessibilityIdentifier("forget")
                Button { store.tap(.learn(learned.id, keep: true)) } label: { Text("Keep") }.buttonStyle(KeyStyle(kind: .leaf, wide: true)).accessibilityIdentifier("keep")
            }
            .padding(.top, 12)
        }
        .padding(.horizontal, 16).padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
        .foregroundColor(Look.ink)
        .background(RoundedRectangle(cornerRadius: 14).fill(Look.parchment))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Look.wood, lineWidth: 3))
        .padding(3).padding(.bottom, 18)
        .accessibilityElement(children: .contain)
    }
}
