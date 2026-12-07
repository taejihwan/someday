import Foundation
import UserNotifications

/// `ScheduleStore.reminders(from:)`가 계산한 미리 알림과 `alarms(from:)`의 일정 알람을 예약한다.
/// - 알람: iOS 26 이상이면 AlarmKit(무음에서도 울리는 진짜 알람), 아니면 고른 소리의 로컬 알림으로 대신
/// - iOS는 앱 하나당 대기 알림을 64개까지만 보관하므로 가까운 것부터 `maxPending`개만 예약한다 (알람 먼저).
/// - 앱이 켜질 때, 앞으로 돌아올 때, 일정/결제가 바뀔 때마다 전부 지우고 다시 예약한다.
final class ReminderScheduler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderScheduler()

    private let center = UNUserNotificationCenter.current()
    private let maxPending = 60
    private var pending: Task<Void, Never>?

    private override init() {
        super.init()
        center.delegate = self
    }

    /// 처음 한 번 알림 권한을 묻는다. 이미 정해졌으면 그 값을 돌려준다.
    func requestAuthorization() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        @unknown default:
            return false
        }
    }

    /// 이전 예약 작업이 아직 돌고 있으면 취소하고 새 목록으로 다시 예약한다
    @MainActor
    func reschedule(_ reminders: [Reminder], alarms: [ScheduledAlarm] = [], calendar: Calendar) {
        pending?.cancel()
        pending = Task { await replaceAll(with: reminders, alarms: alarms, calendar: calendar) }
    }

    private func replaceAll(with reminders: [Reminder], alarms: [ScheduledAlarm], calendar: Calendar) async {
        // 1) 알람: 가능하면 AlarmKit으로 (권한이 없거나 iOS 26 미만이면 아래에서 알림으로 대신)
        let usedSystemAlarms = await AlarmSupport.scheduleSystemAlarms(alarms)
        guard await requestAuthorization(), !Task.isCancelled else { return }

        center.removeAllPendingNotificationRequests()

        // 2) 알림: 대신 울릴 알람 먼저, 그다음 미리 알림
        var items: [(id: String, title: String, body: String, fireDate: Date, sound: UNNotificationSound)] = []
        if !usedSystemAlarms {
            for alarm in alarms {
                let fileName = AlarmSoundLibrary.sound(id: alarm.soundID).fileName
                let sound = fileName.map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default
                items.append((alarm.id, "⏰ " + alarm.title, alarm.body, alarm.fireDate, sound))
            }
        }
        for reminder in reminders {
            items.append((reminder.id, reminder.title, reminder.body, reminder.fireDate, .default))
        }

        for item in items.prefix(maxPending) {
            if Task.isCancelled { return }
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = item.sound

            var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
            components.timeZone = calendar.timeZone
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)

            let request = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// 앱을 보고 있는 중에도 배너로 보여 준다
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
