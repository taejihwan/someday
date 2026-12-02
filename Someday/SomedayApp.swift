import SwiftUI

@main
struct SomedayApp: App {
    @State private var store: ScheduleStore
    private let persistence: PersistenceController
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 알림 델리게이트를 앱 시작 때 등록 (앱을 보고 있을 때도 배너 표시)
        _ = ReminderScheduler.shared

        // 저장된 일정·결제·카테고리 불러오기 (스크린샷 모드는 예시 데이터를 메모리에만)
        let samples = DebugLaunch.usesSampleData
        let store = ScheduleStore(withSamples: samples)
        let persistence = PersistenceController(inMemory: samples)
        if !samples { persistence.load(into: store) }

        if DebugLaunch.addsSmokeTestEvent {
            let noon = store.calendar.date(bySettingHour: 12, minute: 0, second: 0, of: .now) ?? .now
            store.add(ScheduleEvent(title: "저장 확인용 일정", start: noon, categoryID: store.categories.first?.id ?? "personal"))
            persistence.save(store)
        }

        _store = State(initialValue: store)
        self.persistence = persistence
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                // 날짜 선택기 등 시스템 UI도 기기 언어와 상관없이 한국어로 표시
                .environment(\.locale, Locale(identifier: "ko_KR"))
                .task { rescheduleReminders() }
                // 바뀔 때마다 바로 저장하고 알림을 다시 예약
                .onChange(of: store.events) { dataChanged() }
                .onChange(of: store.payments) { dataChanged() }
                .onChange(of: store.categories) { dataChanged() }   // 알림에 카테고리 이름이 들어감
                .onChange(of: store.hiddenCategoryIDs) { persistence.save(store) }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    // 앱으로 돌아올 때마다 앞으로 30일 치 알림을 다시 채운다
                    case .active: rescheduleReminders()
                    // 혹시 남은 변경이 있으면 백그라운드로 가기 전에 저장
                    case .background: persistence.save(store)
                    default: break
                    }
                }
        }
    }

    @MainActor
    private func dataChanged() {
        persistence.save(store)
        rescheduleReminders()
    }

    @MainActor
    private func rescheduleReminders() {
        guard !DebugLaunch.skipsNotificationPrompt else { return }
        ReminderScheduler.shared.reschedule(store.reminders(from: .now), calendar: store.calendar)
    }
}
