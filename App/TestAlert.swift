#if TESTBUILD && os(iOS)
import SwiftUI
import UserNotifications

/// Test build only: each time the app starts, the phone sets one alert for two minutes ahead. It should ring with the app closed.
struct TestAlert: View {
    @State private var says = ""
    var body: some View {
        // Never empty: work hung on a view with nothing in it never starts.
        VStack(spacing: 0) { Color.clear.frame(height: 1); if !says.isEmpty { Text(says).font(.rf(15, .semibold)).foregroundColor(.white).padding(10).frame(maxWidth: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: 10).fill(Look.off)).padding(.bottom, 8) } }
            .task { if says.isEmpty { says = await TestAlert.set() } }
    }
    private static func set() async -> String {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return "Alerts are off for this app. Turn them on in Settings, Notifications, then open it again." }
        let c = UNMutableNotificationContent()
        c.title = "Test alert"; c.body = "The phone rang this by itself."; c.sound = .default
        do { try await center.add(UNNotificationRequest(identifier: "test", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 120, repeats: false))) } catch { return "The phone wouldn't set the alert: " + error.localizedDescription }
        return "Test alert rings at " + (Date() + 120).formatted(date: .omitted, time: .standard) + ". Close the app and wait."
    }
}
#endif
