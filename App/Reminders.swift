#if os(iOS)
import SygnalistCore
import UserNotifications

/// Keeps the phone's own alerts the same as what the Mac last said. News alerts are not here: the Home Screen icon has those.
enum Reminders {
    static func match(_ state: MacState) async {
        let center = UNUserNotificationCenter.current(), want = state.reminders(now: Date())
        let have = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("interview-") }
        let gone = have.filter { id in !want.contains { $0.id == id } }
        if !gone.isEmpty { center.removePendingNotificationRequests(withIdentifiers: gone) }
        let new = want.filter { !have.contains($0.id) }
        // iOS asks him once, the first time there is an interview to ring for.
        guard !new.isEmpty, (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        for r in new {
            let c = UNMutableNotificationContent()
            c.title = r.title; c.body = r.text; c.sound = .default; c.userInfo = ["company": r.company]
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: r.at)
            try? await center.add(UNNotificationRequest(identifier: r.id, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }
}
#endif
