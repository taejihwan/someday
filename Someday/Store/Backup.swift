import SwiftUI
import UniformTypeIdentifiers

/// 백업 파일 (JSON)
///
/// 앱 안의 모델과 따로 둔 이유: 모델을 고쳐도 예전에 내보낸 백업을 계속 읽을 수 있게.
/// 필드를 추가할 때는 옵셔널로 추가하고(예전 파일엔 없음), 형식이 크게 바뀌면 `version`을 올린다.
struct BackupFile: Codable, Equatable {
    static let currentVersion = 1

    var app = "Someday"
    var version = BackupFile.currentVersion
    var exportedAt: Date
    var categories: [Category]
    var events: [Event]
    var payments: [Payment]
    var todos: [Todo]?
    var hiddenCategoryIDs: [String]?
    /// 설정 (예전 백업에는 없음 → 가져와도 지금 설정 유지)
    var settings: Settings?

    struct Settings: Codable, Equatable {
        /// 일정 기본 알림 몇 분 전, -1이면 끔
        var eventReminderMinutes: Int
        var paymentReminderEnabled: Bool
        var paymentReminderHour: Int
        var weekStartsOnMonday: Bool
        var showLunarDates: Bool
        var autoBackup: Bool
        var exportPayments: Bool
    }

    struct Category: Codable, Equatable {
        var id: String
        var name: String
        /// "#2F6BFF" 형태
        var color: String
    }

    struct Event: Codable, Equatable {
        var id: UUID
        var title: String
        var start: Date
        var categoryID: String
        var repeatUntil: Date?
        var endDay: Date?
        var skippedDays: [Date]?
        var externalID: String?
        /// 알람: 시작 몇 분 전 (없으면 알람 없음)
        var alarmMinutes: Int?
        /// 알람 소리 id (내 소리 파일은 백업에 들어가지 않아서, 다른 기기에서는 기본 소리로)
        var alarmSound: String?
        /// 반복 주기 "daily"/"weekly"/"monthly"/"yearly" (없는데 repeatUntil이 있으면 예전 매주 반복)
        var repeatFrequency: String?
        var repeatInterval: Int?
        var repeatWeekdays: [Int]?
        var repeatLunar: Bool?
        var isAllDay: Bool?
        var endTime: Date?
        var memo: String?
        var location: String?
        var pinnedDDay: Bool?
    }

    struct Payment: Codable, Equatable {
        var id: UUID
        var name: String
        var dayOfMonth: Int
        var amount: Int
        /// 매년 결제면 그 달 (매월이면 없음)
        var yearlyMonth: Int?
        var memo: String?
        var paidDueDates: [Date]?
        /// 그래프 색 "#0E8F9A" (기본 색이면 없음)
        var color: String?
    }

    struct Todo: Codable, Equatable {
        var id: UUID
        var title: String
        var dueDate: Date?
        var isDone: Bool
        var doneAt: Date?
        var createdAt: Date?
    }

    enum BackupError: LocalizedError {
        case notSomeday
        case tooNew(Int)

        var errorDescription: String? {
            switch self {
            case .notSomeday: "Someday 백업 파일이 아니에요."
            case .tooNew(let version): "더 새로운 버전의 앱에서 만든 백업이에요 (형식 \(version)). 앱을 업데이트해 주세요."
            }
        }
    }

    // MARK: 만들기 / 읽기

    init(store: ScheduleStore, now: Date = .now) {
        exportedAt = now
        categories = store.categories.map {
            Category(id: $0.id, name: $0.name, color: String(format: "#%06X", $0.colorHex))
        }
        events = store.events.map { event in
            let stored = event.repeatRule.stored
            return Event(id: event.id, title: event.title, start: event.start, categoryID: event.categoryID,
                         repeatUntil: stored.until, endDay: event.endDay,
                         skippedDays: event.skippedDays.isEmpty ? nil : event.skippedDays.sorted(),
                         externalID: event.externalID,
                         alarmMinutes: event.alarm?.minutesBefore, alarmSound: event.alarm?.soundID,
                         repeatFrequency: stored.frequency,
                         repeatInterval: stored.frequency == nil ? nil : stored.interval,
                         repeatWeekdays: stored.weekdays.isEmpty ? nil : stored.weekdays,
                         repeatLunar: stored.lunar ? true : nil,
                         isAllDay: event.isAllDay ? true : nil,
                         endTime: event.endTime,
                         memo: event.memo.isEmpty ? nil : event.memo,
                         location: event.location.isEmpty ? nil : event.location,
                         pinnedDDay: event.pinnedDDay ? true : nil)
        }
        payments = store.payments.map { payment in
            var yearlyMonth: Int?
            if case .yearly(let month) = payment.cycle { yearlyMonth = month }
            return Payment(id: payment.id, name: payment.name, dayOfMonth: payment.dayOfMonth, amount: payment.amount,
                           yearlyMonth: yearlyMonth, memo: payment.memo.isEmpty ? nil : payment.memo,
                           paidDueDates: payment.paidDueDates.isEmpty ? nil : payment.paidDueDates.sorted(),
                           color: payment.colorHex.map { String(format: "#%06X", $0) })
        }
        todos = store.todos.map {
            Todo(id: $0.id, title: $0.title, dueDate: $0.dueDate, isDone: $0.isDone, doneAt: $0.doneAt, createdAt: $0.createdAt)
        }
        hiddenCategoryIDs = store.hiddenCategoryIDs.sorted()
        let preferences = store.preferences
        settings = Settings(
            eventReminderMinutes: preferences.eventReminderMinutes ?? -1,
            paymentReminderEnabled: preferences.paymentReminderEnabled,
            paymentReminderHour: preferences.paymentReminderHour,
            weekStartsOnMonday: preferences.weekStartsOnMonday,
            showLunarDates: preferences.showLunarDates,
            autoBackup: preferences.autoBackup,
            exportPayments: preferences.exportPayments
        )
    }

    static func decode(_ data: Data) throws -> BackupFile {
        let file = try decoder.decode(BackupFile.self, from: data)
        guard file.app == "Someday" else { throw BackupError.notSomeday }
        guard file.version <= currentVersion else { throw BackupError.tooNew(file.version) }
        return file
    }

    func encoded() throws -> Data {
        try Self.encoder.encode(self)
    }

    /// 백업 내용으로 앱 데이터를 전부 바꾼다
    func apply(to store: ScheduleStore) {
        let categories = categories.map {
            EventCategory(id: $0.id, name: $0.name, colorHex: Self.hex(from: $0.color) ?? EventCategory.palette[0])
        }
        let categoryIDs = Set(categories.map(\.id))
        let fallbackID = categories.first?.id ?? EventCategory.defaults[0].id

        store.replaceAll(
            categories: categories,
            events: events.map { event in
                ScheduleEvent(
                    id: event.id, title: event.title, start: event.start,
                    // 백업에 없는 카테고리를 가리키면 첫 카테고리로
                    categoryID: categoryIDs.contains(event.categoryID) ? event.categoryID : fallbackID,
                    repeatRule: RepeatRule(stored: StoredRepeat(
                        frequency: event.repeatFrequency, interval: event.repeatInterval ?? 1,
                        weekdays: event.repeatWeekdays ?? [], until: event.repeatUntil, lunar: event.repeatLunar ?? false
                    )),
                    endDay: event.endDay,
                    skippedDays: Set(event.skippedDays ?? []),
                    externalID: event.externalID,
                    alarm: event.alarmMinutes.map {
                        EventAlarm(minutesBefore: max(0, $0), soundID: event.alarmSound ?? AlarmSoundLibrary.defaultID)
                    },
                    isAllDay: event.isAllDay ?? false,
                    endTime: event.endTime,
                    memo: event.memo ?? "",
                    location: event.location ?? "",
                    pinnedDDay: event.pinnedDDay ?? false
                )
            },
            payments: payments.map { payment in
                Someday.Payment(
                    id: payment.id, name: payment.name,
                    dayOfMonth: min(max(payment.dayOfMonth, 1), 31), amount: payment.amount,
                    cycle: payment.yearlyMonth.flatMap { (1...12).contains($0) ? PaymentCycle.yearly(month: $0) : nil } ?? .monthly,
                    memo: payment.memo ?? "",
                    paidDueDates: Set(payment.paidDueDates ?? []),
                    colorHex: payment.color.flatMap(Self.hex(from:))
                )
            },
            todos: (todos ?? []).map {
                TodoItem(id: $0.id, title: $0.title, dueDate: $0.dueDate, isDone: $0.isDone,
                         doneAt: $0.doneAt, createdAt: $0.createdAt ?? .now)
            },
            hiddenCategoryIDs: Set(hiddenCategoryIDs ?? []).intersection(categoryIDs.union([EventCategory.payment.id]))
        )

        // iPhone 캘린더로 보내기는 기기마다 권한이 달라서 지금 값을 그대로 둔다
        if let settings {
            var preferences = store.preferences
            preferences.eventReminderMinutes = settings.eventReminderMinutes < 0 ? nil : settings.eventReminderMinutes
            preferences.paymentReminderEnabled = settings.paymentReminderEnabled
            preferences.paymentReminderHour = min(max(settings.paymentReminderHour, 0), 23)
            preferences.weekStartsOnMonday = settings.weekStartsOnMonday
            preferences.showLunarDates = settings.showLunarDates
            preferences.autoBackup = settings.autoBackup
            preferences.exportPayments = settings.exportPayments
            store.apply(preferences)
        }
    }

    /// "백업 내용: 일정 12개, 결제 4개, 할 일 3개, 카테고리 5개"
    var summary: String {
        "일정 \(events.count)개, 결제 \(payments.count)개, 할 일 \(todos?.count ?? 0)개, 카테고리 \(categories.count)개"
    }

    var fileName: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "Someday-백업-\(formatter.string(from: exportedAt))"
    }

    // MARK: JSON

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private static func hex(from text: String) -> UInt32? {
        UInt32(text.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16)
    }
}

/// 내보내기 시트(fileExporter)에 넘기는 JSON 문서
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
