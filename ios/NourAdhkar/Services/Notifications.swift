import Foundation
import UserNotifications

// Local notifications: daily adhkar reminders + prayer (adhan) alerts.
//
// Adhan sound: if a file named `adhan.caf` is in the app bundle it is used
// for prayer alerts, otherwise the system default sound. iOS caps custom
// notification sounds at 30 seconds and requires CAF/AIFF/WAV in the bundle
// root (not an asset catalog) — convert one of the Android recordings, e.g.
//   afconvert adhan.m4a -o adhan.caf -d ima4 -f caff --soundcheck-generate
// and add it to the NourAdhkar target's Copy Bundle Resources.
//
// Parent call site: call Notify.installDelegate() once at app launch
// (NourAdhkarApp.init) so the snooze/stop actions and foreground
// presentation work; categories are registered there too.
enum Notify {
    static let adhanCategoryID = "ADHAN"
    static let snoozeActionID = "ADHAN_SNOOZE"
    static let stopActionID = "ADHAN_STOP"
    static let snoozeMinutes = 5

    static func installDelegate() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        registerCategories()
    }

    static func registerCategories() {
        let snooze = UNNotificationAction(identifier: snoozeActionID,
                                          title: "تعویق \(snoozeMinutes) دقیقه",
                                          options: [])
        let stop = UNNotificationAction(identifier: stopActionID,
                                        title: "خواندم، توقف",
                                        options: [.destructive])
        let adhan = UNNotificationCategory(identifier: adhanCategoryID,
                                           actions: [snooze, stop],
                                           intentIdentifiers: [],
                                           options: [])
        UNUserNotificationCenter.current().setNotificationCategories([adhan])
    }

    static func request() {
        registerCategories()
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Bundled adhan recording when present, system default otherwise.
    static var adhanSound: UNNotificationSound {
        Bundle.main.url(forResource: "adhan", withExtension: "caf") != nil
            ? UNNotificationSound(named: UNNotificationSoundName(rawValue: "adhan.caf"))
            : .default
    }

    static func schedule(id: String, title: String, body: String,
                         hour: Int, minute: Int, weekday: Int? = nil) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        components.weekday = weekday
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func schedulePrayer(name: String, date: Date) {
        guard date > Date() else { return }
        registerCategories()
        let content = UNMutableNotificationContent()
        content.title = "وقت نماز \(name)"
        content.body = "حي على الصلاة"
        content.sound = adhanSound
        content.categoryIdentifier = adhanCategoryID
        content.userInfo = ["prayerName": name]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: date.timeIntervalSinceNow,
                                                        repeats: false)
        let id = "prayer-\(name)-\(Int(date.timeIntervalSince1970))"
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel(prefix: String) {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    /// Re-alerts the same prayer after the snooze interval (delegate action).
    fileprivate static func snooze(_ notification: UNNotification) {
        let original = notification.request.content
        guard let content = original.mutableCopy() as? UNMutableNotificationContent else { return }
        content.sound = adhanSound
        content.categoryIdentifier = adhanCategoryID
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(snoozeMinutes * 60), repeats: false)
        let id = "prayer-snooze-\(Int(Date().timeIntervalSince1970))"
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

/// Handles foreground presentation and the adhan snooze/stop actions.
/// Kept alive by the static `shared`; UNUserNotificationCenter holds its
/// delegate weakly, so do not replace this with a temporary instance.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    private override init() { super.init() }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler:
                                    @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        switch response.actionIdentifier {
        case Notify.snoozeActionID:
            Notify.snooze(response.notification)
        case Notify.stopActionID:
            // Dismiss this alert and drop any pending snooze for it.
            center.removeDeliveredNotifications(
                withIdentifiers: [response.notification.request.identifier])
            Notify.cancel(prefix: "prayer-snooze-")
        default:
            break // plain tap: app opens, nothing extra to do
        }
        completionHandler()
    }
}
