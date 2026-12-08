import Foundation

/// 반복 주기
enum RepeatFrequency: String, CaseIterable, Identifiable {
    case daily, weekly, monthly, yearly

    var id: String { rawValue }

    var name: String {
        switch self {
        case .daily: "매일"
        case .weekly: "매주"
        case .monthly: "매월"
        case .yearly: "매년"
        }
    }

    /// "2주마다"의 단위
    var unit: String {
        switch self {
        case .daily: "일"
        case .weekly: "주"
        case .monthly: "개월"
        case .yearly: "년"
        }
    }
}

/// 반복 규칙 (날짜마다 복사해 저장하지 않고 이 규칙으로 계산한다)
/// - 매일 / 매주(요일 여러 개) / 매월(시작일과 같은 날) / 매년(같은 월·일, 또는 음력 같은 월·일)
/// - `interval`: 2면 격일·격주·두 달마다·2년마다
/// - `until`: 마지막 날. 매일·매주는 꼭 있어야 하고, 매월·매년(생일 등)은 없어도 된다.
/// - 그 달에 없는 날짜(31일, 2월 29일, 음력 30일)는 건너뛴다.
struct Recurrence: Equatable {
    var frequency: RepeatFrequency
    var interval: Int = 1
    /// 매주 반복할 요일 (1 = 일요일 … 7 = 토요일). 비어 있으면 시작일의 요일
    var weekdays: Set<Int> = []
    var until: Date? = nil
    /// 매년 반복을 음력 날짜로 (음력 생일 등)
    var lunar: Bool = false

    /// 종료일 없이 계속 반복해도 되는 주기
    var allowsNoEnd: Bool { frequency == .monthly || frequency == .yearly }

    /// target(그날 0시)이 규칙에 맞는지. 시작 전·종료 후·빠진 날 검사는 부르는 쪽에서 한다.
    func matches(_ target: Date, first: Date, calendar: Calendar) -> Bool {
        let step = max(1, interval)
        switch frequency {
        case .daily:
            return calendar.daysBetween(first, target) % step == 0

        case .weekly:
            let days = weekdays.isEmpty ? [calendar.component(.weekday, from: first)] : weekdays
            guard days.contains(calendar.component(.weekday, from: target)) else { return false }
            guard let firstWeek = calendar.dateInterval(of: .weekOfYear, for: first)?.start,
                  let targetWeek = calendar.dateInterval(of: .weekOfYear, for: target)?.start
            else { return false }
            return (calendar.daysBetween(firstWeek, targetWeek) / 7) % step == 0

        case .monthly:
            let a = calendar.dateComponents([.year, .month, .day], from: first)
            let b = calendar.dateComponents([.year, .month, .day], from: target)
            guard a.day == b.day else { return false }
            let months = ((b.year ?? 0) - (a.year ?? 0)) * 12 + ((b.month ?? 0) - (a.month ?? 0))
            return months % step == 0

        case .yearly:
            if lunar {
                guard let a = LunarDate(first, calendar: calendar), let b = LunarDate(target, calendar: calendar),
                      !b.isLeapMonth, a.month == b.month, a.day == b.day
                else { return false }
                return (b.cycleYear - a.cycleYear) % step == 0
            }
            let a = calendar.dateComponents([.year, .month, .day], from: first)
            let b = calendar.dateComponents([.year, .month, .day], from: target)
            guard a.month == b.month, a.day == b.day else { return false }
            return ((b.year ?? 0) - (a.year ?? 0)) % step == 0
        }
    }

    /// "매주 월·수", "격주 화", "매월 15일", "매년 음력 8월 15일"
    func describe(start: Date, calendar: Calendar) -> String {
        let step = max(1, interval)
        let prefix: String
        if step == 1 {
            prefix = frequency.name
        } else if step == 2 && frequency == .weekly {
            prefix = "격주"
        } else {
            prefix = "\(step)\(frequency.unit)마다"
        }
        let components = calendar.dateComponents([.month, .day], from: start)
        switch frequency {
        case .daily:
            return prefix
        case .weekly:
            let days = weekdays.isEmpty ? [calendar.component(.weekday, from: start)] : weekdays
            let ordered = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }.filter(days.contains)
            return "\(prefix) " + ordered.map { Self.weekdayNames[$0 - 1] }.joined(separator: "·")
        case .monthly:
            return "\(prefix) \(components.day ?? 1)일"
        case .yearly:
            if lunar, let lunarDate = LunarDate(start, calendar: calendar) {
                return "\(prefix) 음력 \(lunarDate.month)월 \(lunarDate.day)일"
            }
            return "\(prefix) \(components.month ?? 1)월 \(components.day ?? 1)일"
        }
    }

    static let weekdayNames = ["일", "월", "화", "수", "목", "금", "토"]
}

/// 음력 날짜 (한국 시간 기준 중국 음력 달력으로 계산 — 한국 음력과 드물게 하루 차이 날 수 있음)
struct LunarDate: Equatable {
    /// 60갑자 주기까지 합친 해 번호 (해가 바뀌었는지 비교용)
    let cycleYear: Int
    let month: Int
    let day: Int
    let isLeapMonth: Bool

    private static let lunarCalendar: Calendar = {
        var calendar = Calendar(identifier: .chinese)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return calendar
    }()

    private static let seoulGregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return calendar
    }()

    /// day의 양력 날짜(calendar 기준)를 한국 시간 정오로 옮겨 음력을 구한다 (날짜 경계 문제 방지)
    init?(_ day: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        guard let noon = Self.seoulGregorian.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day, hour: 12))
        else { return nil }
        let lunar = Self.lunarCalendar.dateComponents([.era, .year, .month, .day], from: noon)
        guard let month = lunar.month, let dayOfMonth = lunar.day else { return nil }
        cycleYear = (lunar.era ?? 0) * 60 + (lunar.year ?? 0)
        self.month = month
        self.day = dayOfMonth
        isLeapMonth = lunar.isLeapMonth ?? false
    }

    /// "음력 10월 19일" (윤달이면 "음력 윤4월 3일")
    var text: String { "음력 \(isLeapMonth ? "윤" : "")\(month)월 \(day)일" }
    /// 달력 칸에 넣는 짧은 글자 "10.19"
    var shortText: String { "\(month).\(day)" }
}

// MARK: - 저장·백업용 값

/// 반복 규칙을 저장 칸으로 나눈 값 (SwiftData Record, 백업 JSON이 같이 쓴다)
struct StoredRepeat: Equatable {
    /// nil이면 반복 없음
    var frequency: String?
    var interval: Int = 1
    var weekdays: [Int] = []
    var until: Date?
    var lunar = false
}

extension RepeatRule {
    var stored: StoredRepeat {
        guard let recurrence else { return StoredRepeat() }
        return StoredRepeat(frequency: recurrence.frequency.rawValue, interval: recurrence.interval,
                            weekdays: recurrence.weekdays.sorted(), until: recurrence.until, lunar: recurrence.lunar)
    }

    /// 저장된 값에서 되살린다. 주기가 없는데 종료일만 있으면 예전 "종료일까지 매주" 규칙
    init(stored: StoredRepeat) {
        if let frequency = stored.frequency.flatMap(RepeatFrequency.init(rawValue:)) {
            self = .repeating(Recurrence(
                frequency: frequency,
                interval: max(1, stored.interval),
                weekdays: Set(stored.weekdays.filter { (1...7).contains($0) }),
                until: stored.until,
                lunar: frequency == .yearly && stored.lunar
            ))
        } else if let until = stored.until {
            self = .weekly(until: until)
        } else {
            self = .once
        }
    }
}
