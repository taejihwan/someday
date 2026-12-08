import Foundation
import SwiftData
import Testing
@testable import Someday

@Suite("백업·저장·가져오기")
struct DataTests {
    /// 여러 종류 데이터가 들어 있는 저장소
    private func filledStore() -> ScheduleStore {
        let store = emptyStore()
        store.addCategory(EventCategory(id: "gym", name: "운동", colorHex: 0x5B9A1E))
        var lecture = weeklyLecture()
        lecture.skippedDays = [date(2026, 12, 9)]
        lecture.alarm = EventAlarm(minutesBefore: 10, soundID: "builtin:alarm-sunrise")
        store.add(lecture)
        store.add(ScheduleEvent(title: "여행", start: date(2026, 12, 19, 8), categoryID: "personal",
                                endDay: date(2026, 12, 22), externalID: "ek:abc@1"))
        store.addPayment(Payment(name: "도메인", dayOfMonth: 5, amount: 18_000, cycle: .yearly(month: 3),
                                 memo: "카드", paidDueDates: [date(2027, 3, 5)], colorHex: 0xD43F8D))
        store.addTodo(TodoItem(title: "책 반납", dueDate: date(2026, 12, 3), createdAt: date(2026, 12, 1)))
        store.addTodo(TodoItem(title: "끝난 일", isDone: true, doneAt: date(2026, 12, 2), createdAt: date(2026, 12, 1)))
        store.hiddenCategoryIDs = ["gym"]
        return store
    }

    private func expectSameData(_ a: ScheduleStore, _ b: ScheduleStore) {
        #expect(a.categories == b.categories)
        #expect(Set(a.events.map(\.id)) == Set(b.events.map(\.id)))
        for event in a.events { #expect(b.event(id: event.id) == event) }
        #expect(a.payments == b.payments)
        #expect(a.todos.sorted { $0.title < $1.title } == b.todos.sorted { $0.title < $1.title })
        #expect(a.hiddenCategoryIDs == b.hiddenCategoryIDs)
    }

    @Test("백업 JSON으로 내보냈다가 가져오면 그대로")
    func backupRoundTrip() throws {
        let original = filledStore()
        let data = try BackupFile(store: original, now: date(2026, 12, 2)).encoded()
        let restored = emptyStore()
        try BackupFile.decode(data).apply(to: restored)
        expectSameData(original, restored)
    }

    @Test("다른 앱 파일, 더 새 버전 백업은 거절")
    func backupRejects() throws {
        var file = BackupFile(store: emptyStore())
        file.app = "Other"
        #expect(throws: BackupFile.BackupError.self) { try BackupFile.decode(try file.encoded()) }
        file.app = "Someday"
        file.version = BackupFile.currentVersion + 1
        #expect(throws: BackupFile.BackupError.self) { try BackupFile.decode(try file.encoded()) }
    }

    @Test("예전 백업(할 일·메모 없음)도 읽고, 없는 카테고리는 첫 카테고리로")
    func backupMinimal() throws {
        let json = """
        {"app":"Someday","version":1,"exportedAt":"2026-12-02T00:00:00Z",
         "categories":[{"id":"lecture","name":"수업","color":"#2F6BFF"}],
         "events":[{"id":"6C1E3F3A-1111-4C2B-9C1A-0B0B0B0B0B0B","title":"a","start":"2026-12-02T01:00:00Z","categoryID":"deleted"}],
         "payments":[{"id":"6C1E3F3A-2222-4C2B-9C1A-0B0B0B0B0B0B","name":"p","dayOfMonth":40,"amount":1}]}
        """
        let store = emptyStore()
        try BackupFile.decode(Data(json.utf8)).apply(to: store)
        #expect(store.events.first?.categoryID == "lecture")
        #expect(store.payments.first?.dayOfMonth == 31)
        #expect(store.payments.first?.cycle == .monthly)
        #expect(store.todos.isEmpty)
    }

    @Test("SwiftData에 저장했다가 불러오면 그대로")
    @MainActor
    func persistenceRoundTrip() {
        let original = filledStore()
        let persistence = PersistenceController(inMemory: true)
        persistence.save(original)

        let loaded = emptyStore()
        persistence.load(into: loaded)
        expectSameData(original, loaded)

        // 지우고 다시 저장하면 지운 것도 반영
        original.deleteTodo(id: original.todos[0].id)
        original.delete(eventID: original.events[0].id, on: date(2026, 12, 2), scope: .thisAndFollowing)
        persistence.save(original)
        let reloaded = emptyStore()
        persistence.load(into: reloaded)
        expectSameData(original, reloaded)
    }

    @Test("V1으로 저장된 데이터를 V2 앱이 열면 그대로 옮겨진다")
    @MainActor
    func migrationFromV1() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("someday-migration-\(UUID().uuidString).store")
        let eventID = UUID()
        let paymentID = UUID()

        do {
            let schema = Schema(versionedSchema: SomedaySchemaV1.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(container)
            context.insert(SomedaySchemaV1.CategoryRecord(id: "lecture", name: "수업", colorHex: 0x2F6BFF, order: 0))
            context.insert(SomedaySchemaV1.EventRecord(id: eventID, title: "옛 일정", start: date(2026, 12, 2, 10),
                                                       categoryID: "lecture", repeatUntil: nil, endDay: nil, skippedDays: []))
            context.insert(SomedaySchemaV1.PaymentRecord(id: paymentID, name: "옛 결제", dayOfMonth: 5, amount: 1000))
            try context.save()
        }

        let persistence = PersistenceController(url: url)
        #expect(!persistence.isInMemory)
        let store = emptyStore()
        persistence.load(into: store)
        #expect(store.event(id: eventID)?.title == "옛 일정")
        #expect(store.event(id: eventID)?.externalID == nil)
        #expect(store.payments.first?.id == paymentID)
        #expect(store.payments.first?.cycle == .monthly)
        #expect(store.payments.first?.memo == "")
        #expect(store.todos.isEmpty)
    }

    @Test("V2로 저장된 데이터를 V3 앱이 열면 결제 색은 기본(nil)으로")
    @MainActor
    func migrationFromV2() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("someday-migration-v2-\(UUID().uuidString).store")
        let paymentID = UUID()
        let todoID = UUID()

        do {
            let schema = Schema(versionedSchema: SomedaySchemaV2.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(container)
            context.insert(SomedaySchemaV2.CategoryRecord(id: "lecture", name: "수업", colorHex: 0x2F6BFF, order: 0))
            context.insert(SomedaySchemaV2.PaymentRecord(id: paymentID, name: "도메인", dayOfMonth: 5, amount: 18_000,
                                                         yearlyMonth: 3, memo: "카드", paidDueDates: [date(2027, 3, 5)]))
            context.insert(SomedaySchemaV2.TodoRecord(id: todoID, title: "책 반납", dueDate: date(2026, 12, 3),
                                                      isDone: false, doneAt: nil, createdAt: date(2026, 12, 1)))
            try context.save()
        }

        let persistence = PersistenceController(url: url)
        #expect(!persistence.isInMemory)
        let store = emptyStore()
        persistence.load(into: store)
        let payment = store.payments.first
        #expect(payment?.id == paymentID)
        #expect(payment?.cycle == .yearly(month: 3))
        #expect(payment?.memo == "카드")
        #expect(payment?.paidDueDates == [date(2027, 3, 5)])
        #expect(payment?.colorHex == nil)
        #expect(store.todos.map(\.id) == [todoID])
    }

    @Test("V3로 저장된 일정을 V4 앱이 열면 알람은 없음으로")
    @MainActor
    func migrationFromV3() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("someday-migration-v3-\(UUID().uuidString).store")
        let eventID = UUID()
        do {
            let schema = Schema(versionedSchema: SomedaySchemaV3.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(container)
            context.insert(SomedaySchemaV3.CategoryRecord(id: "lecture", name: "수업", colorHex: 0x2F6BFF, order: 0))
            context.insert(SomedaySchemaV3.EventRecord(id: eventID, title: "옛 일정", start: date(2026, 12, 2, 10),
                                                       categoryID: "lecture", repeatUntil: date(2026, 12, 23), endDay: nil,
                                                       skippedDays: [], externalID: nil))
            try context.save()
        }
        let persistence = PersistenceController(url: url)
        #expect(!persistence.isInMemory)
        let store = emptyStore()
        persistence.load(into: store)
        let event = store.event(id: eventID)
        #expect(event?.title == "옛 일정")
        #expect(event?.repeatRule == .weekly(until: date(2026, 12, 23)))
        #expect(event?.alarm == nil)
    }

    @Test("V4로 저장된 데이터를 V5 앱이 열면 반복·알람은 그대로, 새 칸과 설정은 기본값")
    @MainActor
    func migrationFromV4() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("someday-migration-v4-\(UUID().uuidString).store")
        let weeklyID = UUID()
        let onceID = UUID()
        do {
            let schema = Schema(versionedSchema: SomedaySchemaV4.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(container)
            context.insert(SomedaySchemaV4.CategoryRecord(id: "lecture", name: "수업", colorHex: 0x2F6BFF, order: 0))
            context.insert(SomedaySchemaV4.EventRecord(id: weeklyID, title: "매주 수업", start: date(2026, 12, 2, 10),
                                                       categoryID: "lecture", repeatUntil: date(2026, 12, 23), endDay: nil,
                                                       skippedDays: [date(2026, 12, 9)], externalID: nil,
                                                       alarmMinutes: 10, alarmSound: "chime"))
            context.insert(SomedaySchemaV4.EventRecord(id: onceID, title: "하루 일정", start: date(2026, 12, 3, 14),
                                                       categoryID: "lecture", repeatUntil: nil, endDay: nil,
                                                       skippedDays: [], externalID: nil,
                                                       alarmMinutes: nil, alarmSound: nil))
            context.insert(SomedaySchemaV4.SettingsRecord(hiddenCategoryIDs: ["lecture"]))
            try context.save()
        }
        let persistence = PersistenceController(url: url)
        #expect(!persistence.isInMemory)
        let store = emptyStore()
        persistence.load(into: store)

        let weekly = store.event(id: weeklyID)
        #expect(weekly?.repeatRule == .weekly(until: date(2026, 12, 23)))
        #expect(weekly?.skippedDays == [date(2026, 12, 9)])
        #expect(weekly?.alarm == EventAlarm(minutesBefore: 10, soundID: "chime"))
        #expect(weekly?.isAllDay == false)
        #expect(weekly?.endTime == nil)
        #expect(weekly?.memo == "")

        let once = store.event(id: onceID)
        #expect(once?.repeatRule == .once)
        #expect(once?.location == "")
        #expect(once?.pinnedDDay == false)

        #expect(store.hiddenCategoryIDs == ["lecture"])
        #expect(store.preferences == Preferences())
    }

    @Test("백업의 내 소리 id는 그대로 두고, 그 기기에 없으면 울릴 때 기본 소리")
    func backupAlarmSound() throws {
        let store = emptyStore()
        var event = weeklyLecture()
        event.alarm = EventAlarm(minutesBefore: 5, soundID: "custom:다른-기기")
        store.add(event)
        let restored = emptyStore()
        try BackupFile.decode(try BackupFile(store: store).encoded()).apply(to: restored)
        #expect(restored.events.first?.alarm == event.alarm)
        #expect(AlarmSoundLibrary.sound(id: "custom:다른-기기").id == AlarmSoundLibrary.defaultID)
    }

    @Test("기본 캘린더 일정 변환: 하루 종일 여러 날, 자정에 끝나는 일정")
    func calendarConversion() {
        // 하루 종일 3일 (EventKit은 마지막 날 23:59:59를 끝으로 준다)
        let allDay = CalendarImporter.convert(title: " 워크숍 ", start: date(2026, 12, 3), end: date(2026, 12, 5, 23, 59),
                                              isAllDay: true, categoryID: "task", externalID: "x", calendar: seoul)
        #expect(allDay.title == "워크숍")
        #expect(allDay.endDay == date(2026, 12, 5))
        #expect(allDay.isMultiDay(calendar: seoul))

        // 22시 ~ 다음 날 0시: 하루 일정
        let night = CalendarImporter.convert(title: "", start: date(2026, 12, 3, 22), end: date(2026, 12, 4),
                                             isAllDay: false, categoryID: "task", externalID: "y", calendar: seoul)
        #expect(night.title == "(제목 없음)")
        #expect(!night.isMultiDay(calendar: seoul))
        #expect(night.start == date(2026, 12, 3, 22))
    }

    @Test("할 일 D-day: 오늘 D-day, 내일 D-1, 어제 D+1")
    func todoDDay() {
        let store = emptyStore()
        let today = date(2026, 12, 2, 15)
        #expect(store.dDay(of: TodoItem(title: "a", dueDate: date(2026, 12, 2)), today: today) == 0)
        #expect(store.dDay(of: TodoItem(title: "b", dueDate: date(2026, 12, 3)), today: today) == 1)
        #expect(store.dDay(of: TodoItem(title: "c", dueDate: date(2026, 12, 1)), today: today) == -1)
        #expect(store.dDay(of: TodoItem(title: "d"), today: today) == nil)
        #expect(TodoItem.dDayText(0) == "D-day")
        #expect(TodoItem.dDayText(3) == "D-3")
        #expect(TodoItem.dDayText(-2) == "D+2")
    }

    @Test("사이드바 이번 주 할 일: 토요일까지 마감 + 지난 것, 완료·마감 없음·다음 주는 빼고 마감 순")
    func weekTodos() {
        let store = emptyStore()
        // 2026-12-02(수) 주: 11/29(일) ~ 12/5(토)
        store.addTodo(TodoItem(title: "토요일", dueDate: date(2026, 12, 5)))
        store.addTodo(TodoItem(title: "지난주", dueDate: date(2026, 11, 25)))
        store.addTodo(TodoItem(title: "다음 주 일요일", dueDate: date(2026, 12, 6)))
        store.addTodo(TodoItem(title: "마감 없음"))
        store.addTodo(TodoItem(title: "끝남", dueDate: date(2026, 12, 3), isDone: true))
        store.addTodo(TodoItem(title: "오늘", dueDate: date(2026, 12, 2)))
        #expect(store.weekTodos(today: date(2026, 12, 2, 9)).map(\.title) == ["지난주", "오늘", "토요일"])
    }

    @Test("할 일: 마감 지난 것만, 완료하면 빠짐")
    func todos() {
        let store = emptyStore()
        let late = TodoItem(title: "늦음", dueDate: date(2026, 12, 1))
        store.addTodo(late)
        store.addTodo(TodoItem(title: "오늘", dueDate: date(2026, 12, 2)))
        store.addTodo(TodoItem(title: "언젠가"))
        #expect(store.overdueTodos(today: date(2026, 12, 2, 9)).map(\.title) == ["늦음"])
        store.toggleTodo(id: late.id)
        #expect(store.overdueTodos(today: date(2026, 12, 2)).isEmpty)
        #expect(store.todosDue(on: date(2026, 12, 2, 18)).map(\.title) == ["오늘"])
    }
}
