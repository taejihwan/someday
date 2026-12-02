import SwiftUI

@main
struct SomedayApp: App {
    @State private var store = ScheduleStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 알림 델리게이트를 앱 시작 때 등록 (앱을 보고 있을 때도 배너 표시)
        _ = ReminderScheduler.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                // 날짜 선택기 등 시스템 UI도 기기 언어와 상관없이 한국어로 표시
                .environment(\.locale, Locale(identifier: "ko_KR"))
                .task { rescheduleReminders() }
                .onChange(of: store.events) { rescheduleReminders() }
                .onChange(of: store.payments) { rescheduleReminders() }
                .onChange(of: store.categories) { rescheduleReminders() }   // 알림에 카테고리 이름이 들어감
                .onChange(of: scenePhase) { _, phase in
                    // 앱으로 돌아올 때마다 앞으로 30일 치 알림을 다시 채운다
                    if phase == .active { rescheduleReminders() }
                }
        }
    }

    @MainActor
    private func rescheduleReminders() {
        guard !DebugLaunch.skipsNotificationPrompt else { return }
        ReminderScheduler.shared.reschedule(store.reminders(from: .now), calendar: store.calendar)
    }
}
