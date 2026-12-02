import SwiftUI

// MARK: - 카테고리

enum EventCategory: String, CaseIterable, Identifiable {
    case lecture, task, meeting, exam, personal, payment

    var id: String { rawValue }

    var name: String {
        switch self {
        case .lecture: "수업"
        case .task: "과제"
        case .meeting: "약속"
        case .exam: "시험"
        case .personal: "개인"
        case .payment: "결제"
        }
    }

    var color: Color {
        switch self {
        case .lecture: Color(hex: 0x2F6BFF)
        case .task: Color(hex: 0xE8730C)
        case .meeting: Color(hex: 0x14996B)
        case .exam: Color(hex: 0xD2364B)
        case .personal: Color(hex: 0x7C4DDB)
        case .payment: Color(hex: 0x0E8F9A)
        }
    }

    /// 새 일정 화면에서 고를 수 있는 카테고리 (결제는 결제일로 따로 관리)
    static var selectable: [EventCategory] { allCases.filter { $0 != .payment } }
}

// MARK: - 일정

/// 반복 규칙: 그날만, 또는 종료일까지 매주 반복 (종료일 없는 무한 반복은 없음)
enum RepeatRule: Equatable {
    case once
    case weekly(until: Date)
}

struct ScheduleEvent: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var start: Date
    var category: EventCategory
    var repeatRule: RepeatRule = .once

    /// 해당 날짜에 이 일정이 있는지 (반복 일정은 날짜를 저장하지 않고 규칙으로 계산)
    func occurs(on day: Date, calendar: Calendar) -> Bool {
        let first = calendar.startOfDay(for: start)
        let target = calendar.startOfDay(for: day)
        switch repeatRule {
        case .once:
            return first == target
        case .weekly(let until):
            let last = calendar.startOfDay(for: until)
            guard target >= first, target <= last else { return false }
            return calendar.daysBetween(first, target) % 7 == 0
        }
    }

    func repeatText(calendar: Calendar) -> String? {
        guard case .weekly(let until) = repeatRule else { return nil }
        let count = calendar.daysBetween(start, until) / 7 + 1
        return "매주 \(DateText.weekday.string(from: start)) · \(DateText.monthDay.string(from: until))까지 (\(count)회)"
    }
}

// MARK: - 결제

struct Payment: Identifiable, Equatable {
    let id = UUID()
    var name: String
    var dayOfMonth: Int   // 매월 결제일
    var amount: Int

    var amountText: String { "\(amount.formatted())원" }

    /// 그 달의 결제일 (31일 결제인데 30일까지인 달이면 말일로 맞춤)
    func dueDate(inMonthOf date: Date, calendar: Calendar) -> Date {
        calendar.date(inMonthOf: date, clampedDay: dayOfMonth)
    }

    /// 지난 결제일 ~ 다음 결제일 사이에서 오늘이 어디쯤인지
    func status(today: Date, calendar: Calendar) -> PaymentStatus {
        let todayStart = calendar.startOfDay(for: today)
        var next = dueDate(inMonthOf: todayStart, calendar: calendar)
        if next < todayStart {
            let nextMonth = calendar.date(byAdding: .month, value: 1, to: calendar.startOfMonth(for: todayStart))!
            next = dueDate(inMonthOf: nextMonth, calendar: calendar)
        }
        let prevMonth = calendar.date(byAdding: .month, value: -1, to: calendar.startOfMonth(for: next))!
        let previous = dueDate(inMonthOf: prevMonth, calendar: calendar)
        return PaymentStatus(
            next: next,
            previous: previous,
            daysLeft: calendar.daysBetween(todayStart, next),
            totalDays: max(1, calendar.daysBetween(previous, next))
        )
    }
}

struct PaymentStatus {
    let next: Date
    let previous: Date
    let daysLeft: Int
    let totalDays: Int

    var daysPassed: Int { totalDays - daysLeft }
    /// 0.0(방금 결제함) ~ 1.0(오늘 결제)
    var progress: Double { Double(daysPassed) / Double(totalDays) }
    var isSoon: Bool { daysLeft <= 3 }
    var dDayText: String { daysLeft == 0 ? "D-day" : "D-\(daysLeft)" }
    var leftText: String { daysLeft == 0 ? "오늘 결제" : "\(daysLeft)일 남음" }
    var barColor: Color { isSoon ? Color(hex: 0xE8730C) : Color(hex: 0x0E8F9A) }
    var textColor: Color { isSoon ? Color(hex: 0xB35500) : Color(hex: 0x0B6F78) }
}

struct PaymentEntry: Identifiable {
    let payment: Payment
    let status: PaymentStatus
    var id: UUID { payment.id }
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

// MARK: - 화면 표시용

/// 캘린더/목록에 보여 줄 한 줄 (일정과 결제를 같은 모양으로)
struct DayItem: Identifiable {
    let id: String
    let title: String
    let trailing: String      // 시간 또는 금액
    let category: EventCategory
    let repeatText: String?
    let sortKey: Int
}

struct DayGroup: Identifiable {
    let date: Date
    let items: [DayItem]
    var id: Date { date }
}
