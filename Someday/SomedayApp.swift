import SwiftUI

@main
struct SomedayApp: App {
    @State private var store: ScheduleStore
    @State private var lock: AppLock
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
        // 스크린샷·테스트 중에는 잠그지 않는다
        _lock = State(initialValue: AppLock(disabled: DebugLaunch.disablesLock))
        self.persistence = persistence
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(lock)
                // 잠겨 있으면 전체를 가리고, 앱 전환 화면에서는 가림막
                .overlay {
                    if lock.isLocked {
                        LockScreen().environment(lock)
                    } else if lock.isEnabled && scenePhase != .active {
                        PrivacyCover()
                    }
                }
                // 날짜 선택기 등 시스템 UI도 기기 언어와 상관없이 한국어로 표시
                .environment(\.locale, Locale(identifier: "ko_KR"))
                .task {
                    KeyboardDismiss.shared.install()   // 입력칸 밖을 누르면 키보드 내리기
                    rescheduleReminders()
                    await lock.unlock()
                }
                // 바뀔 때마다 바로 저장하고 알림을 다시 예약
                .onChange(of: store.events) { dataChanged() }
                .onChange(of: store.payments) { dataChanged() }
                .onChange(of: store.categories) { dataChanged() }   // 알림에 카테고리 이름이 들어감
                .onChange(of: store.todos) { persistence.save(store) }
                .onChange(of: store.preferences) { dataChanged() }   // 알림 설정이 바뀌면 다시 예약
                .onChange(of: store.hiddenCategoryIDs) { persistence.save(store) }
                .onChange(of: scenePhase) { oldPhase, phase in
                    switch phase {
                    // 앱으로 돌아올 때마다 앞으로 30일 치 알림을 다시 채운다
                    case .active:
                        rescheduleReminders()
                        syncSystemCalendar()   // 날짜가 지나면 1년 뒤 회차를 더 채운다
                        // 백그라운드에서 돌아왔을 때만 바로 Face ID (Face ID 창 자체가 잠깐 비활성으로 만들어서,
                        // 취소했을 때 다시 뜨는 반복을 막으려고) — 취소하면 잠금 화면의 버튼으로 연다
                        if oldPhase == .background { Task { await lock.unlock() } }
                    // 혹시 남은 변경이 있으면 백그라운드로 가기 전에 저장, 그리고 잠금
                    case .background:
                        persistence.save(store)
                        if store.preferences.autoBackup && !DebugLaunch.usesSampleData {
                            try? AutoBackup.runIfNeeded(store: store)   // 하루 한 번
                        }
                        lock.lock()
                    default: break
                    }
                }
        }
    }

    @MainActor
    private func dataChanged() {
        persistence.save(store)
        rescheduleReminders()
        syncSystemCalendar()
    }

    /// 켜 두었으면 iPhone 캘린더의 Someday 캘린더도 맞춘다 (잠깐 모았다가 한 번에)
    @MainActor
    private func syncSystemCalendar() {
        guard store.preferences.exportToSystemCalendar, !DebugLaunch.usesSampleData else { return }
        CalendarExporter.shared.scheduleSync(store)
    }

    @MainActor
    private func rescheduleReminders() {
        guard !DebugLaunch.skipsNotificationPrompt else { return }
        ReminderScheduler.shared.reschedule(store.reminders(from: .now), alarms: store.alarms(from: .now), calendar: store.calendar)
    }
}
