#if TESTBUILD && os(iOS)
import SwiftUI
import UserNotifications

/// Test build only: the first time the app starts, the phone sets one alert for two minutes ahead. It should ring with the app closed.
/// The note shows until that alert is due, or until it's tapped, and never comes back.
struct TestAlert: View {
    @AppStorage("testAlertDue") private var due: Double = 0
    @AppStorage("testAlertDone") private var done = false
    @State private var says = ""
    var body: some View {
        // Never empty: work hung on a view with nothing in it never starts.
        VStack(spacing: 0) {
            Color.clear.frame(height: 1)
            if !done, !says.isEmpty {
                Text(says).font(.rf(15, .semibold)).foregroundColor(.white).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Look.off)).padding(.bottom, 8)
                    .contentShape(Rectangle()).onTapGesture { withAnimation(.easeIn(duration: 0.15)) { done = true } }
                    .accessibilityAddTraits(.isButton).accessibilityHint("Closes this note")
            }
        }
        .task { await show() }
    }
    private func show() async {
        if done { return }
        var at = Date(timeIntervalSince1970: due)
        if due == 0 {
            let (text, set) = await TestAlert.set()
            says = text
            guard let set else { return }
            at = set; due = set.timeIntervalSince1970
        } else {
            says = "Test alert rings at " + at.formatted(date: .omitted, time: .standard) + ". Close the app and wait."
        }
        let left = at.timeIntervalSinceNow
        if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000)) }
        if !Task.isCancelled { withAnimation(.easeIn(duration: 0.15)) { done = true } }
    }
    private static func set() async -> (String, Date?) {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return ("Alerts are off for this app. Turn them on in Settings, Notifications, then open it again.", nil) }
        let c = UNMutableNotificationContent()
        c.title = "Test alert"; c.body = "The phone rang this by itself."; c.sound = .default
        do { try await center.add(UNNotificationRequest(identifier: "test", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 120, repeats: false))) } catch { return ("The phone wouldn't set the alert: " + error.localizedDescription, nil) }
        let at = Date() + 120
        return ("Test alert rings at " + at.formatted(date: .omitted, time: .standard) + ". Close the app and wait.", at)
    }
}
#endif
