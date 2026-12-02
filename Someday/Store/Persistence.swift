import Foundation
import SwiftData

// MARK: - 저장 스키마 (SwiftData)
//
// 앱 안에서는 값 타입(ScheduleEvent, Payment, EventCategory)과 ScheduleStore를 그대로 쓰고,
// 디스크에 저장할 때만 아래 Record 클래스로 바꿔 담는다.
// 저장 형식을 바꿀 때는 V1을 고치지 말고 SomedaySchemaV2를 만들어 MigrationPlan에 단계를 추가한다.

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

enum SomedayMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SomedaySchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

typealias EventRecord = SomedaySchemaV1.EventRecord
typealias PaymentRecord = SomedaySchemaV1.PaymentRecord
typealias CategoryRecord = SomedaySchemaV1.CategoryRecord
typealias SettingsRecord = SomedaySchemaV1.SettingsRecord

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

    init(inMemory: Bool = false) {
        let schema = Schema(versionedSchema: SomedaySchemaV1.self)
        func make(_ memory: Bool) throws -> ModelContainer {
            try ModelContainer(
                for: schema,
                migrationPlan: SomedayMigrationPlan.self,
                configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: memory)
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
                skippedDays: Set(record.skippedDays)
            )
        }
        store.payments = ((try? context.fetch(FetchDescriptor<PaymentRecord>())) ?? []).map { record in
            Payment(id: record.id, name: record.name, dayOfMonth: record.dayOfMonth, amount: record.amount)
        }
        if let settings = try? context.fetch(FetchDescriptor<SettingsRecord>()).first {
            store.hiddenCategoryIDs = Set(settings.hiddenCategoryIDs)
        }
    }

    // MARK: 저장

    func save(_ store: ScheduleStore) {
        syncEvents(store.events)
        syncPayments(store.payments)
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
            } else {
                context.insert(EventRecord(
                    id: event.id, title: event.title, start: event.start, categoryID: event.categoryID,
                    repeatUntil: repeatUntil, endDay: event.endDay, skippedDays: skipped
                ))
            }
        }
        for leftover in byID.values { context.delete(leftover) }   // 앱에서 지운 것
    }

    private func syncPayments(_ payments: [Payment]) {
        let records = (try? context.fetch(FetchDescriptor<PaymentRecord>())) ?? []
        var byID = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for payment in payments {
            if let record = byID.removeValue(forKey: payment.id) {
                if record.name != payment.name { record.name = payment.name }
                if record.dayOfMonth != payment.dayOfMonth { record.dayOfMonth = payment.dayOfMonth }
                if record.amount != payment.amount { record.amount = payment.amount }
            } else {
                context.insert(PaymentRecord(id: payment.id, name: payment.name, dayOfMonth: payment.dayOfMonth, amount: payment.amount))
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
