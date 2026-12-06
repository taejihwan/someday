import Foundation
import SwiftData

// MARK: - 저장 스키마 (SwiftData)
//
// 앱 안에서는 값 타입(ScheduleEvent, Payment, EventCategory)과 ScheduleStore를 그대로 쓰고,
// 디스크에 저장할 때만 아래 Record 클래스로 바꿔 담는다.
// 저장 형식을 바꿀 때는 이전 버전(V1, V2…)을 고치지 말고 새 버전을 만들어 MigrationPlan에 단계를 추가한다.

/// V1: 처음 버전 (고치지 않음 — 이미 저장된 데이터를 읽는 데 필요)
enum SomedaySchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [EventRecord.self, PaymentRecord.self, CategoryRecord.self, SettingsRecord.self]
    }

    @Model
    final class EventRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var start: Date
        var categoryID: String
        /// 매주 반복 종료일 (nil이면 반복 없음)
        var repeatUntil: Date?
        /// 여러 날 일정의 마지막 날
        var endDay: Date?
        /// 매주 반복에서 빠진 날
        var skippedDays: [Date]

        init(id: UUID, title: String, start: Date, categoryID: String,
             repeatUntil: Date?, endDay: Date?, skippedDays: [Date]) {
            self.id = id
            self.title = title
            self.start = start
            self.categoryID = categoryID
            self.repeatUntil = repeatUntil
            self.endDay = endDay
            self.skippedDays = skippedDays
        }
    }

    @Model
    final class PaymentRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var dayOfMonth: Int
        var amount: Int

        init(id: UUID, name: String, dayOfMonth: Int, amount: Int) {
            self.id = id
            self.name = name
            self.dayOfMonth = dayOfMonth
            self.amount = amount
        }
    }

    @Model
    final class CategoryRecord {
        @Attribute(.unique) var id: String
        var name: String
        var colorHex: Int
        /// 목록 순서
        var order: Int

        init(id: String, name: String, colorHex: Int, order: Int) {
            self.id = id
            self.name = name
            self.colorHex = colorHex
            self.order = order
        }
    }

    /// 앱 설정 (한 개만 저장)
    @Model
    final class SettingsRecord {
        var hiddenCategoryIDs: [String]

        init(hiddenCategoryIDs: [String]) {
            self.hiddenCategoryIDs = hiddenCategoryIDs
        }
    }
}

/// V2: 결제 주기·메모·결제 완료, 할 일, 기본 캘린더에서 가져온 일정 표시
/// V1에서 필드 추가만 했으므로 자동(lightweight) 마이그레이션
enum SomedaySchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [EventRecord.self, PaymentRecord.self, CategoryRecord.self, SettingsRecord.self, TodoRecord.self]
    }

    @Model
    final class EventRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var start: Date
        var categoryID: String
        var repeatUntil: Date?
        var endDay: Date?
        var skippedDays: [Date]
        /// iPhone 기본 캘린더에서 가져온 일정의 식별자
        var externalID: String?

        init(id: UUID, title: String, start: Date, categoryID: String,
             repeatUntil: Date?, endDay: Date?, skippedDays: [Date], externalID: String?) {
            self.id = id
            self.title = title
            self.start = start
            self.categoryID = categoryID
            self.repeatUntil = repeatUntil
            self.endDay = endDay
            self.skippedDays = skippedDays
            self.externalID = externalID
        }
    }

    @Model
    final class PaymentRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var dayOfMonth: Int
        var amount: Int
        /// 0이면 매월, 1~12면 매년 그 달
        var yearlyMonth: Int = 0
        var memo: String = ""
        var paidDueDates: [Date] = []

        init(id: UUID, name: String, dayOfMonth: Int, amount: Int, yearlyMonth: Int, memo: String, paidDueDates: [Date]) {
            self.id = id
            self.name = name
            self.dayOfMonth = dayOfMonth
            self.amount = amount
            self.yearlyMonth = yearlyMonth
            self.memo = memo
            self.paidDueDates = paidDueDates
        }
    }

    @Model
    final class CategoryRecord {
        @Attribute(.unique) var id: String
        var name: String
        var colorHex: Int
        var order: Int

        init(id: String, name: String, colorHex: Int, order: Int) {
            self.id = id
            self.name = name
            self.colorHex = colorHex
            self.order = order
        }
    }

    @Model
    final class SettingsRecord {
        var hiddenCategoryIDs: [String]

        init(hiddenCategoryIDs: [String]) {
            self.hiddenCategoryIDs = hiddenCategoryIDs
        }
    }

    @Model
    final class TodoRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var dueDate: Date?
        var isDone: Bool
        var doneAt: Date?
        var createdAt: Date

        init(id: UUID, title: String, dueDate: Date?, isDone: Bool, doneAt: Date?, createdAt: Date) {
            self.id = id
            self.title = title
            self.dueDate = dueDate
            self.isDone = isDone
            self.doneAt = doneAt
            self.createdAt = createdAt
        }
    }
}

/// V3: 결제 그래프 색 (V2에서 필드 추가만 → 자동 마이그레이션)
enum SomedaySchemaV3: VersionedSchema {
    static var versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [EventRecord.self, PaymentRecord.self, CategoryRecord.self, SettingsRecord.self, TodoRecord.self]
    }

    @Model
    final class EventRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var start: Date
        var categoryID: String
        var repeatUntil: Date?
        var endDay: Date?
        var skippedDays: [Date]
        /// iPhone 기본 캘린더에서 가져온 일정의 식별자
        var externalID: String?

        init(id: UUID, title: String, start: Date, categoryID: String,
             repeatUntil: Date?, endDay: Date?, skippedDays: [Date], externalID: String?) {
            self.id = id
            self.title = title
            self.start = start
            self.categoryID = categoryID
            self.repeatUntil = repeatUntil
            self.endDay = endDay
            self.skippedDays = skippedDays
            self.externalID = externalID
        }
    }

    @Model
    final class PaymentRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var dayOfMonth: Int
        var amount: Int
        /// 0이면 매월, 1~12면 매년 그 달
        var yearlyMonth: Int = 0
        var memo: String = ""
        var paidDueDates: [Date] = []
        /// 그래프 색 (nil이면 기본)
        var colorHex: Int?

        init(id: UUID, name: String, dayOfMonth: Int, amount: Int, yearlyMonth: Int, memo: String,
             paidDueDates: [Date], colorHex: Int?) {
            self.id = id
            self.name = name
            self.dayOfMonth = dayOfMonth
            self.amount = amount
            self.yearlyMonth = yearlyMonth
            self.memo = memo
            self.paidDueDates = paidDueDates
            self.colorHex = colorHex
        }
    }

    @Model
    final class CategoryRecord {
        @Attribute(.unique) var id: String
        var name: String
        var colorHex: Int
        var order: Int

        init(id: String, name: String, colorHex: Int, order: Int) {
            self.id = id
            self.name = name
            self.colorHex = colorHex
            self.order = order
        }
    }

    @Model
    final class SettingsRecord {
        var hiddenCategoryIDs: [String]

        init(hiddenCategoryIDs: [String]) {
            self.hiddenCategoryIDs = hiddenCategoryIDs
        }
    }

    @Model
    final class TodoRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var dueDate: Date?
        var isDone: Bool
        var doneAt: Date?
        var createdAt: Date

        init(id: UUID, title: String, dueDate: Date?, isDone: Bool, doneAt: Date?, createdAt: Date) {
            self.id = id
            self.title = title
            self.dueDate = dueDate
            self.isDone = isDone
            self.doneAt = doneAt
            self.createdAt = createdAt
        }
    }
}

/// V4: 일정 알람 (V3에서 필드 추가만 → 자동 마이그레이션)
enum SomedaySchemaV4: VersionedSchema {
    static var versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [EventRecord.self, PaymentRecord.self, CategoryRecord.self, SettingsRecord.self, TodoRecord.self]
    }

    @Model
    final class EventRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var start: Date
        var categoryID: String
        var repeatUntil: Date?
        var endDay: Date?
        var skippedDays: [Date]
        /// iPhone 기본 캘린더에서 가져온 일정의 식별자
        var externalID: String?
        /// 알람: 시작 몇 분 전 (nil이면 알람 없음)
        var alarmMinutes: Int?
        /// 알람 소리 id
        var alarmSound: String?

        init(id: UUID, title: String, start: Date, categoryID: String,
             repeatUntil: Date?, endDay: Date?, skippedDays: [Date], externalID: String?,
             alarmMinutes: Int?, alarmSound: String?) {
            self.id = id
            self.title = title
            self.start = start
            self.categoryID = categoryID
            self.repeatUntil = repeatUntil
            self.endDay = endDay
            self.skippedDays = skippedDays
            self.externalID = externalID
            self.alarmMinutes = alarmMinutes
            self.alarmSound = alarmSound
        }
    }

    @Model
    final class PaymentRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var dayOfMonth: Int
        var amount: Int
        /// 0이면 매월, 1~12면 매년 그 달
        var yearlyMonth: Int = 0
        var memo: String = ""
        var paidDueDates: [Date] = []
        /// 그래프 색 (nil이면 기본)
        var colorHex: Int?

        init(id: UUID, name: String, dayOfMonth: Int, amount: Int, yearlyMonth: Int, memo: String,
             paidDueDates: [Date], colorHex: Int?) {
            self.id = id
            self.name = name
            self.dayOfMonth = dayOfMonth
            self.amount = amount
            self.yearlyMonth = yearlyMonth
            self.memo = memo
            self.paidDueDates = paidDueDates
            self.colorHex = colorHex
        }
    }

    @Model
    final class CategoryRecord {
        @Attribute(.unique) var id: String
        var name: String
        var colorHex: Int
        var order: Int

        init(id: String, name: String, colorHex: Int, order: Int) {
            self.id = id
            self.name = name
            self.colorHex = colorHex
            self.order = order
        }
    }

    @Model
    final class SettingsRecord {
        var hiddenCategoryIDs: [String]

        init(hiddenCategoryIDs: [String]) {
            self.hiddenCategoryIDs = hiddenCategoryIDs
        }
    }

    @Model
    final class TodoRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var dueDate: Date?
        var isDone: Bool
        var doneAt: Date?
        var createdAt: Date

        init(id: UUID, title: String, dueDate: Date?, isDone: Bool, doneAt: Date?, createdAt: Date) {
            self.id = id
            self.title = title
            self.dueDate = dueDate
            self.isDone = isDone
            self.doneAt = doneAt
            self.createdAt = createdAt
        }
    }
}

enum SomedayMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SomedaySchemaV1.self, SomedaySchemaV2.self, SomedaySchemaV3.self, SomedaySchemaV4.self] }
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SomedaySchemaV1.self, toVersion: SomedaySchemaV2.self),
            .lightweight(fromVersion: SomedaySchemaV2.self, toVersion: SomedaySchemaV3.self),
            .lightweight(fromVersion: SomedaySchemaV3.self, toVersion: SomedaySchemaV4.self),
        ]
    }
}

// 앱 코드는 항상 최신 스키마를 쓴다
typealias EventRecord = SomedaySchemaV4.EventRecord
typealias PaymentRecord = SomedaySchemaV4.PaymentRecord
typealias CategoryRecord = SomedaySchemaV4.CategoryRecord
typealias SettingsRecord = SomedaySchemaV4.SettingsRecord
typealias TodoRecord = SomedaySchemaV4.TodoRecord

// MARK: - 불러오기 / 저장

/// ScheduleStore ↔ SwiftData 사이를 옮겨 담는다.
/// - 앱 시작: `load(into:)` — 저장된 게 없으면(처음 설치) 기본 카테고리만 저장해 둔다
/// - 데이터가 바뀔 때마다: `save(_:)` — id로 비교해 바뀐 것만 고치고, 없어진 건 지운다
@MainActor
final class PersistenceController {
    let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    /// 디스크 저장소를 못 열면 nil 대신 메모리 저장소로 열어 앱은 계속 쓸 수 있게 한다
    private(set) var isInMemory: Bool

    /// - url: 저장 파일 위치 (테스트용, 기본은 앱의 Application Support/default.store)
    init(inMemory: Bool = false, url: URL? = nil) {
        let schema = Schema(versionedSchema: SomedaySchemaV4.self)
        func make(_ memory: Bool) throws -> ModelContainer {
            try ModelContainer(
                for: schema,
                migrationPlan: SomedayMigrationPlan.self,
                configurations: memory || url == nil
                    ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: memory)
                    : ModelConfiguration(schema: schema, url: url!)
            )
        }
        do {
            container = try make(inMemory)
            isInMemory = inMemory
        } catch {
            print("⚠️ 저장소를 열지 못해 메모리에만 저장합니다: \(error)")
            // 메모리 저장소는 실패할 일이 거의 없다
            container = try! make(true)
            isInMemory = true
        }
    }

    // MARK: 불러오기

    func load(into store: ScheduleStore) {
        let categoryRecords = (try? context.fetch(FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\.order)]))) ?? []

        // 처음 설치: 기본 카테고리를 저장해 두고 끝
        guard !categoryRecords.isEmpty else {
            save(store)
            return
        }

        store.categories = categoryRecords.map {
            EventCategory(id: $0.id, name: $0.name, colorHex: UInt32(truncatingIfNeeded: $0.colorHex))
        }
        store.events = ((try? context.fetch(FetchDescriptor<EventRecord>(sortBy: [SortDescriptor(\.start)]))) ?? []).map { record in
            ScheduleEvent(
                id: record.id,
                title: record.title,
                start: record.start,
                categoryID: record.categoryID,
                repeatRule: record.repeatUntil.map { .weekly(until: $0) } ?? .once,
                endDay: record.endDay,
                skippedDays: Set(record.skippedDays),
                externalID: record.externalID,
                alarm: record.alarmMinutes.map { EventAlarm(minutesBefore: $0, soundID: record.alarmSound ?? AlarmSoundLibrary.defaultID) }
            )
        }
        store.payments = ((try? context.fetch(FetchDescriptor<PaymentRecord>())) ?? []).map { record in
            Payment(
                id: record.id, name: record.name, dayOfMonth: record.dayOfMonth, amount: record.amount,
                cycle: (1...12).contains(record.yearlyMonth) ? .yearly(month: record.yearlyMonth) : .monthly,
                memo: record.memo,
                paidDueDates: Set(record.paidDueDates),
                colorHex: record.colorHex.map { UInt32(truncatingIfNeeded: $0) }
            )
        }
        store.todos = ((try? context.fetch(FetchDescriptor<TodoRecord>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []).map { record in
            TodoItem(id: record.id, title: record.title, dueDate: record.dueDate,
                     isDone: record.isDone, doneAt: record.doneAt, createdAt: record.createdAt)
        }
        if let settings = try? context.fetch(FetchDescriptor<SettingsRecord>()).first {
            store.hiddenCategoryIDs = Set(settings.hiddenCategoryIDs)
        }
    }

    // MARK: 저장

    func save(_ store: ScheduleStore) {
        syncEvents(store.events)
        syncPayments(store.payments)
        syncTodos(store.todos)
        syncCategories(store.categories)
        syncSettings(hiddenCategoryIDs: store.hiddenCategoryIDs)
        do {
            if context.hasChanges { try context.save() }
        } catch {
            print("⚠️ 저장 실패: \(error)")
        }
    }

    private func syncEvents(_ events: [ScheduleEvent]) {
        let records = (try? context.fetch(FetchDescriptor<EventRecord>())) ?? []
        var byID = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for event in events {
            var repeatUntil: Date?
            if case .weekly(let until) = event.repeatRule { repeatUntil = until }
            let skipped = event.skippedDays.sorted()
            if let record = byID.removeValue(forKey: event.id) {
                // 같은 값을 다시 넣으면 SwiftData가 바뀐 것으로 볼 수 있어서 다를 때만 넣는다
                if record.title != event.title { record.title = event.title }
                if record.start != event.start { record.start = event.start }
                if record.categoryID != event.categoryID { record.categoryID = event.categoryID }
                if record.repeatUntil != repeatUntil { record.repeatUntil = repeatUntil }
                if record.endDay != event.endDay { record.endDay = event.endDay }
                if record.skippedDays != skipped { record.skippedDays = skipped }
                if record.externalID != event.externalID { record.externalID = event.externalID }
                if record.alarmMinutes != event.alarm?.minutesBefore { record.alarmMinutes = event.alarm?.minutesBefore }
                if record.alarmSound != event.alarm?.soundID { record.alarmSound = event.alarm?.soundID }
            } else {
                context.insert(EventRecord(
                    id: event.id, title: event.title, start: event.start, categoryID: event.categoryID,
                    repeatUntil: repeatUntil, endDay: event.endDay, skippedDays: skipped, externalID: event.externalID,
                    alarmMinutes: event.alarm?.minutesBefore, alarmSound: event.alarm?.soundID
                ))
            }
        }
        for leftover in byID.values { context.delete(leftover) }   // 앱에서 지운 것
    }

    private func syncPayments(_ payments: [Payment]) {
        let records = (try? context.fetch(FetchDescriptor<PaymentRecord>())) ?? []
        var byID = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for payment in payments {
            var yearlyMonth = 0
            if case .yearly(let month) = payment.cycle { yearlyMonth = month }
            let paid = payment.paidDueDates.sorted()
            let color = payment.colorHex.map { Int($0) }
            if let record = byID.removeValue(forKey: payment.id) {
                if record.name != payment.name { record.name = payment.name }
                if record.dayOfMonth != payment.dayOfMonth { record.dayOfMonth = payment.dayOfMonth }
                if record.amount != payment.amount { record.amount = payment.amount }
                if record.yearlyMonth != yearlyMonth { record.yearlyMonth = yearlyMonth }
                if record.memo != payment.memo { record.memo = payment.memo }
                if record.paidDueDates != paid { record.paidDueDates = paid }
                if record.colorHex != color { record.colorHex = color }
            } else {
                context.insert(PaymentRecord(
                    id: payment.id, name: payment.name, dayOfMonth: payment.dayOfMonth, amount: payment.amount,
                    yearlyMonth: yearlyMonth, memo: payment.memo, paidDueDates: paid, colorHex: color
                ))
            }
        }
        for leftover in byID.values { context.delete(leftover) }   // 앱에서 지운 것
    }

    private func syncTodos(_ todos: [TodoItem]) {
        let records = (try? context.fetch(FetchDescriptor<TodoRecord>())) ?? []
        var byID = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for todo in todos {
            if let record = byID.removeValue(forKey: todo.id) {
                if record.title != todo.title { record.title = todo.title }
                if record.dueDate != todo.dueDate { record.dueDate = todo.dueDate }
                if record.isDone != todo.isDone { record.isDone = todo.isDone }
                if record.doneAt != todo.doneAt { record.doneAt = todo.doneAt }
            } else {
                context.insert(TodoRecord(id: todo.id, title: todo.title, dueDate: todo.dueDate,
                                          isDone: todo.isDone, doneAt: todo.doneAt, createdAt: todo.createdAt))
            }
        }
        for leftover in byID.values { context.delete(leftover) }   // 앱에서 지운 것
    }

    private func syncCategories(_ categories: [EventCategory]) {
        let records = (try? context.fetch(FetchDescriptor<CategoryRecord>())) ?? []
        var byID = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for (order, category) in categories.enumerated() {
            let hex = Int(category.colorHex)
            if let record = byID.removeValue(forKey: category.id) {
                if record.name != category.name { record.name = category.name }
                if record.colorHex != hex { record.colorHex = hex }
                if record.order != order { record.order = order }
            } else {
                context.insert(CategoryRecord(id: category.id, name: category.name, colorHex: hex, order: order))
            }
        }
        for leftover in byID.values { context.delete(leftover) }   // 앱에서 지운 것
    }

    private func syncSettings(hiddenCategoryIDs: Set<String>) {
        let hidden = hiddenCategoryIDs.sorted()
        if let settings = try? context.fetch(FetchDescriptor<SettingsRecord>()).first {
            if settings.hiddenCategoryIDs != hidden { settings.hiddenCategoryIDs = hidden }
        } else {
            context.insert(SettingsRecord(hiddenCategoryIDs: hidden))
        }
    }
}
