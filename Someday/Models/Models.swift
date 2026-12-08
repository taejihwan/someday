import SwiftUI

// MARK: - 카테고리

/// 일정 카테고리. 기본 5개 + 사용자가 만든 것. 결제는 따로 관리하는 고정 카테고리.
struct EventCategory: Identifiable, Hashable {
    let id: String
    var name: String
    var colorHex: UInt32

    /// 기본색 (저장된 값 그대로). 화면에는 아래 파스텔 색을 쓴다.
    var color: Color { Color(hex: colorHex) }
    /// 막대·칸 제목 바탕 (파스텔)
    var fill: Color { .pastelFill(colorHex) }
    /// fill 위 글자
    var ink: Color { .pastelInk(colorHex) }
    /// 점처럼 바탕 위에 바로 놓이는 작은 표시
    var mark: Color { .pastelMark(colorHex) }
    var isPayment: Bool { id == Self.payment.id }

    init(id: String = UUID().uuidString, name: String, colorHex: UInt32) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
    }

    /// 결제일 (사용자가 지우거나 고칠 수 없음)
    static let payment = EventCategory(id: "payment", name: "결제", colorHex: 0x7B6CF6)

    /// 처음 설치했을 때 있는 카테고리
    static let defaults: [EventCategory] = [
        EventCategory(id: "lecture", name: "수업", colorHex: 0x2F6BFF),
        EventCategory(id: "task", name: "과제", colorHex: 0xE8730C),
        EventCategory(id: "meeting", name: "약속", colorHex: 0x14996B),
        EventCategory(id: "exam", name: "시험", colorHex: 0xD2364B),
        EventCategory(id: "personal", name: "개인", colorHex: 0x7C4DDB),
    ]

    /// 카테고리를 만들 때 고를 수 있는 색 (흰 글자가 잘 보이는 진한 색만)
    static let palette: [UInt32] = [
        0x2F6BFF, 0x1B8FD6, 0x0D9488, 0x14996B, 0x5B9A1E,
        0xC28A00, 0xE8730C, 0xD2364B, 0xD43F8D, 0x7C4DDB,
        0x5A5FCF, 0x8A6A4F, 0x5E6B7D,
    ]
}

// MARK: - 일정

/// 반복 규칙: 그날만, 또는 `Recurrence`(매일·매주·매월·매년)
enum RepeatRule: Equatable {
    case once
    case repeating(Recurrence)

    /// 예전 코드·테스트와 같은 "종료일까지 매주" 규칙
    static func weekly(until: Date) -> RepeatRule {
        .repeating(Recurrence(frequency: .weekly, until: until))
    }

    var recurrence: Recurrence? {
        if case .repeating(let recurrence) = self { return recurrence }
        return nil
    }
}

struct ScheduleEvent: Identifiable, Equatable {
    /// 저장소에서 불러올 때 원래 id를 그대로 쓰기 위해 var (평소엔 바꾸지 않음)
    var id = UUID()
    var title: String
    /// 시작 날짜와 시각 (종일 일정은 그날 0시)
    var start: Date
    var categoryID: String
    var repeatRule: RepeatRule = .once
    /// 여러 날 일정의 마지막 날. nil이면 하루 일정.
    /// 여러 날 일정은 반복하지 않는다 (endDay가 있으면 repeatRule은 무시).
    var endDay: Date? = nil
    /// 반복 중 빠진 날 ("이 일정만" 삭제/수정한 날, 그날 0시)
    var skippedDays: Set<Date> = []
    /// iPhone 기본 캘린더에서 가져온 일정이면 그 일정의 식별자 (다시 가져올 때 중복 방지)
    var externalID: String? = nil
    /// 알람 (nil이면 없음). 여러 날 일정은 첫날만, 반복 일정은 회차마다 울린다.
    var alarm: EventAlarm? = nil
    /// 하루 종일 일정 (시각 없음)
    var isAllDay = false
    /// 끝나는 시각 (시·분만 씀, 여러 날 일정이면 마지막 날의 시각). nil이면 시작 시각만
    var endTime: Date? = nil
    var memo = ""
    var location = ""
    /// 사이드바 D-day에 고정
    var pinnedDDay = false

    var isRepeating: Bool { repeatRule != .once && endDay == nil }

    func isMultiDay(calendar: Calendar) -> Bool {
        guard let endDay else { return false }
        return calendar.startOfDay(for: endDay) > calendar.startOfDay(for: start)
    }

    /// 해당 날짜에 이 일정이 있는지 (반복 일정은 날짜를 저장하지 않고 규칙으로 계산)
    func occurs(on day: Date, calendar: Calendar) -> Bool {
        let first = calendar.startOfDay(for: start)
        let target = calendar.startOfDay(for: day)
        if isMultiDay(calendar: calendar), let endDay {
            return target >= first && target <= calendar.startOfDay(for: endDay)
        }
        guard let recurrence = repeatRule.recurrence else { return first == target }
        guard target >= first, !skippedDays.contains(target) else { return false }
        if let until = recurrence.until, target > calendar.startOfDay(for: until) { return false }
        return recurrence.matches(target, first: first, calendar: calendar)
    }

    /// 이 날 일정이 "시작"하는지 (여러 날 일정은 첫날만 true) — 알림은 시작하는 날에만 보낸다
    func starts(on day: Date, calendar: Calendar) -> Bool {
        if isMultiDay(calendar: calendar) {
            return calendar.isDate(day, inSameDayAs: start)
        }
        return occurs(on: day, calendar: calendar)
    }

    /// 그날 회차가 시작하는 시각. 종일 일정은 알림 기준으로 오전 9시
    func occurrenceStart(on day: Date, calendar: Calendar) -> Date? {
        let time = isAllDay ? DateComponents(hour: 9, minute: 0) : calendar.dateComponents([.hour, .minute], from: start)
        return calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: day)
    }

    /// "종일", "10:00", "10:00–11:30"
    var timeText: String {
        if isAllDay { return "종일" }
        let startText = DateText.time.string(from: start)
        guard let endTime else { return startText }
        return startText + "–" + DateText.time.string(from: endTime)
    }

    /// 같은 내용으로 새 id를 가진 일정 (반복 일정을 나눌 때)
    func copyWithNewID() -> ScheduleEvent {
        ScheduleEvent(title: title, start: start, categoryID: categoryID, repeatRule: repeatRule, endDay: endDay,
                      alarm: alarm, isAllDay: isAllDay, endTime: endTime, memo: memo, location: location,
                      pinnedDDay: pinnedDDay)
    }

    /// "매주 월·수 · 12월 23일까지 (8회)", "매년 음력 8월 15일"
    func repeatText(calendar: Calendar) -> String? {
        guard !isMultiDay(calendar: calendar), let recurrence = repeatRule.recurrence else { return nil }
        let base = recurrence.describe(start: start, calendar: calendar)
        guard let until = recurrence.until else { return base }
        return "\(base) · \(DateText.monthDay.string(from: until))까지 (\(occurrenceCount(calendar: calendar))회)"
    }

    /// 종료일이 있는 반복의 전체 횟수 (빠진 날 제외)
    func occurrenceCount(calendar: Calendar) -> Int {
        guard let until = repeatRule.recurrence?.until else { return 1 }
        var day = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: until)
        var count = 0
        var guardCount = 0
        while day <= last && guardCount < 4000 {
            if occurs(on: day, calendar: calendar) { count += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
            guardCount += 1
        }
        return count
    }

    /// 여러 날 일정 설명: "12월 3일 ~ 12월 5일 (3일)"
    func spanText(calendar: Calendar) -> String? {
        guard isMultiDay(calendar: calendar), let endDay else { return nil }
        let days = calendar.daysBetween(start, endDay) + 1
        return "\(DateText.monthDay.string(from: start)) ~ \(DateText.monthDay.string(from: endDay)) (\(days)일)"
    }
}

// MARK: - 설정

/// 사용자 설정 (설정 화면에서 바꾸고 SwiftData에 저장)
struct Preferences: Equatable {
    /// 알람을 켜지 않은 일정의 기본 미리 알림: 시작 몇 분 전 (nil이면 끔)
    var eventReminderMinutes: Int? = 60
    /// 결제일 하루 전 알림
    var paymentReminderEnabled = true
    /// 결제 알림 시각 (0~23시)
    var paymentReminderHour = 9
    /// 주 시작 요일을 월요일로
    var weekStartsOnMonday = false
    /// 달력 칸에 음력 날짜 표시
    var showLunarDates = false
    /// 하루에 한 번 파일 앱(나의 iPhone › Someday › 백업)에 자동 백업
    var autoBackup = true
    /// 아이폰 기본 캘린더의 "Someday" 캘린더에 일정을 함께 써 두기
    var exportToSystemCalendar = false
    /// 기본 캘린더에 결제일도 함께
    var exportPayments = true

    static let reminderChoices: [Int?] = [nil, 0, 10, 30, 60, 1440]
}

// MARK: - 알람

/// 일정 알람: 시작 몇 분 전에 어떤 소리로 울릴지
struct EventAlarm: Equatable {
    /// 시작 몇 분 전 (0이면 정시)
    var minutesBefore: Int
    /// 소리 id (`AlarmSound.id`: "builtin:alarm-chime", "custom:<uuid>", "system")
    var soundID: String

    static let offsetChoices = [0, 5, 10, 30, 60, 1440]

    static func offsetText(_ minutes: Int) -> String {
        switch minutes {
        case 0: "정시"
        case 1440: "하루 전"
        case let m where m >= 60 && m % 60 == 0: "\(m / 60)시간 전"
        default: "\(minutes)분 전"
        }
    }

    var offsetText: String { Self.offsetText(minutesBefore) }
}

/// 기기에 예약할 알람 한 건 (일정 회차 하나)
struct ScheduledAlarm: Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let fireDate: Date
    let soundID: String
}

// MARK: - 결제

/// 결제 주기
enum PaymentCycle: Hashable {
    case monthly
    case yearly(month: Int)   // 매년 month월 dayOfMonth일
}

struct Payment: Identifiable, Equatable {
    /// 저장소에서 불러올 때 원래 id를 그대로 쓰기 위해 var (평소엔 바꾸지 않음)
    var id = UUID()
    var name: String
    var dayOfMonth: Int   // 결제일 (매월 또는 매년 그 달의)
    var amount: Int
    var cycle: PaymentCycle = .monthly
    /// 결제 수단 등 메모
    var memo: String = ""
    /// "결제 완료"로 표시한 회차의 결제일 (그날 0시)
    var paidDueDates: Set<Date> = []
    /// 그래프(링·막대) 색. nil이면 기본 (청록, 3일 이내면 주황)
    var colorHex: UInt32? = nil

    var amountText: String { "\(amount.formatted())원" }

    /// 달력·목록에 보일 때의 카테고리: "결제" 그대로지만 색은 이 결제에 고른 그래프 색
    /// (숨기기 등은 id가 같아서 결제 카테고리 하나로 동작)
    var displayCategory: EventCategory {
        guard let colorHex else { return .payment }
        return EventCategory(id: EventCategory.payment.id, name: EventCategory.payment.name, colorHex: colorHex)
    }

    var isYearly: Bool { cycle != .monthly }

    /// 한 달로 나눈 금액 (매년 결제는 12로 나눔) — 월 합계용
    var monthlyAmount: Int { isYearly ? Int((Double(amount) / 12).rounded()) : amount }
    /// 1년 금액 — 연 합계용
    var yearlyAmount: Int { isYearly ? amount : amount * 12 }

    /// "매월 5일" / "매년 3월 5일"
    var cycleText: String {
        switch cycle {
        case .monthly: "매월 \(dayOfMonth)일"
        case .yearly(let month): "매년 \(month)월 \(dayOfMonth)일"
        }
    }

    private var period: Calendar.Component { isYearly ? .year : .month }

    /// date가 속한 달(매년 결제면 해)의 결제일. 31일 결제인데 30일까지인 달이면 말일로 맞춤.
    func dueDate(inPeriodOf date: Date, calendar: Calendar) -> Date {
        switch cycle {
        case .monthly:
            return calendar.date(inMonthOf: date, clampedDay: dayOfMonth)
        case .yearly(let month):
            let year = calendar.component(.year, from: date)
            let first = calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? date
            return calendar.date(inMonthOf: first, clampedDay: dayOfMonth)
        }
    }

    /// 이날이 결제일인지
    func isDue(on day: Date, calendar: Calendar) -> Bool {
        calendar.isDate(day, inSameDayAs: dueDate(inPeriodOf: day, calendar: calendar))
    }

    func isPaid(dueDate: Date, calendar: Calendar) -> Bool {
        paidDueDates.contains(calendar.startOfDay(for: dueDate))
    }

    /// 지난 결제일 ~ 다음 결제일 사이에서 오늘이 어디쯤인지
    func status(today: Date, calendar: Calendar) -> PaymentStatus {
        let todayStart = calendar.startOfDay(for: today)
        var next = dueDate(inPeriodOf: todayStart, calendar: calendar)
        if next < todayStart, let following = calendar.date(byAdding: period, value: 1, to: todayStart) {
            next = dueDate(inPeriodOf: following, calendar: calendar)
        }
        let before = calendar.date(byAdding: period, value: -1, to: next) ?? next
        let previous = dueDate(inPeriodOf: before, calendar: calendar)
        return PaymentStatus(
            next: next,
            previous: previous,
            daysLeft: calendar.daysBetween(todayStart, next),
            totalDays: max(1, calendar.daysBetween(previous, next)),
            isPaid: isPaid(dueDate: next, calendar: calendar),
            colorHex: colorHex
        )
    }
}

struct PaymentStatus {
    let next: Date
    let previous: Date
    let daysLeft: Int
    let totalDays: Int
    /// 다음 결제를 이미 "결제 완료"로 표시했는지
    var isPaid = false
    /// 사용자가 고른 그래프 색 (없으면 기본)
    var colorHex: UInt32? = nil

    var daysPassed: Int { totalDays - daysLeft }
    /// 0.0(방금 결제함) ~ 1.0(오늘 결제)
    var progress: Double { Double(daysPassed) / Double(totalDays) }
    var isSoon: Bool { daysLeft <= 3 && !isPaid }
    var dDayText: String { isPaid ? "완료" : daysLeft == 0 ? "D-day" : "D-\(daysLeft)" }
    var leftText: String {
        if isPaid { return "결제 완료" }
        return daysLeft == 0 ? "오늘 결제" : "\(daysLeft)일 남음"
    }
    /// 기본 그래프 색 (결제 카테고리 색)
    static let defaultColorHex: UInt32 = 0x7B6CF6
    static let soonColorHex: UInt32 = 0xF08A5D

    var barColor: Color {
        if isPaid { return Color(hex: 0x8E8E93) }
        if let colorHex { return .pastelMark(colorHex) }   // 고른 색은 늘 그 색 (임박은 글자색으로 알림)
        return .pastelMark(isSoon ? Self.soonColorHex : Self.defaultColorHex)
    }
    var textColor: Color {
        if isPaid { return .secondary }
        if isSoon { return .warningText }
        if let colorHex { return .pastelInk(colorHex) }
        return .brand
    }
}

struct PaymentEntry: Identifiable {
    let payment: Payment
    let status: PaymentStatus
    var id: UUID { payment.id }
}

// MARK: - 할 일

/// 체크리스트 항목. 마감일은 선택 (날짜만 쓰고 시간은 0시).
struct TodoItem: Identifiable, Equatable {
    var id = UUID()
    var title: String
    var dueDate: Date? = nil
    var isDone = false
    var doneAt: Date? = nil
    var createdAt = Date()

    /// 마감까지 남은 날 → "D-day", "D-3", 지났으면 "D+2"
    static func dDayText(_ days: Int) -> String {
        days == 0 ? "D-day" : days > 0 ? "D-\(days)" : "D+\(-days)"
    }
}

// MARK: - D-day

/// 사이드바에 고정한 일정의 D-day
struct DDayEntry: Identifiable {
    let event: ScheduleEvent
    /// 다음 회차(반복) 또는 그 일정 날짜
    let date: Date
    /// 오늘부터 며칠 남았는지 (지났으면 음수)
    let days: Int
    var id: UUID { event.id }
    var text: String { TodoItem.dDayText(days) }
}

// MARK: - 알림

/// 기기에 예약할 미리 알림 한 건
struct Reminder: Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let fireDate: Date

    /// 일정 시작 몇 분 전에 알릴지
    static let eventLeadMinutes = 60
    /// 결제일 며칠 전에 알릴지
    static let paymentLeadDays = 1
    /// 결제 알림을 보낼 시각 (결제일 하루 전 오전 9시)
    static let paymentHour = 9
}

// MARK: - 수정 범위

/// 반복 일정을 고치거나 지울 때 어디까지 적용할지
enum EditScope {
    case thisOnly          // 이 날 하나만
    case thisAndFollowing  // 이 날부터 뒤로 모두
}

// MARK: - 화면 표시용

/// 캘린더/목록에 보여 줄 한 줄 (일정과 결제를 같은 모양으로)
struct DayItem: Identifiable {
    let id: String
    let title: String
    let trailing: String      // 시간 또는 금액
    let category: EventCategory
    let repeatText: String?
    var spanText: String? = nil
    /// 여러 날 일정의 둘째 날 이후
    var isContinuation = false
    /// 일정이면 원래 일정 id (결제는 nil)
    var eventID: UUID? = nil
    /// 이날 알람이 울리는 일정인지 (여러 날 일정은 첫날만)
    var hasAlarm = false
    /// 장소 (있으면 목록에 표시)
    var location: String? = nil
    let sortKey: Int

    var isMultiDay: Bool { spanText != nil }
}

/// 달력 한 주 줄에 그릴 여러 날 일정 막대
struct WeekSpan: Identifiable {
    let id: String
    let title: String
    let category: EventCategory
    let startColumn: Int      // 0(일) ~ 6(토)
    let endColumn: Int
    let lane: Int             // 위에서부터 몇 번째 줄
    let continuesBefore: Bool // 지난주(또는 지난달)에서 이어짐
    let continuesAfter: Bool  // 다음 주(또는 다음 달)로 이어짐
}

struct DayGroup: Identifiable {
    let date: Date
    let items: [DayItem]
    var id: Date { date }
}
