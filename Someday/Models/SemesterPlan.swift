import Foundation

/// 학기 시간표 한 번에 등록: 학기 기간 + 수업 목록 → 매주 반복 일정들
///
/// - 수업마다 "매주 (요일들), 학기 마지막 날까지" 반복 일정 하나를 만든다
/// - 공휴일 건너뛰기를 켜면 그 학기 안의 공휴일 회차를 `skippedDays`에 넣는다 (저장 형식은 그대로)
struct SemesterPlan: Equatable {
    struct Course: Identifiable, Equatable {
        var id = UUID()
        var title = ""
        var location = ""
        /// 1 = 일요일 … 7 = 토요일
        var weekdays: Set<Int> = []
        /// 자정부터 몇 분 (9시 = 540)
        var startMinute = 9 * 60
        var endMinute = 10 * 60 + 15

        var isValid: Bool {
            !title.trimmingCharacters(in: .whitespaces).isEmpty && !weekdays.isEmpty && endMinute > startMinute
        }
    }

    var start: Date
    var end: Date
    var categoryID: String
    var skipsHolidays = true
    var courses: [Course] = [Course()]

    var validCourses: [Course] { courses.filter(\.isValid) }

    /// 오늘 기준 기본 학기: 1~6월은 1학기(3/2~6/19), 7~12월은 2학기(9/1~12/18). 이미 끝났으면 다음 학기.
    static func defaultTerm(today: Date, calendar: Calendar) -> (start: Date, end: Date) {
        let day = calendar.startOfDay(for: today)
        let year = calendar.component(.year, from: day)
        func make(_ y: Int, _ m: Int, _ d: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d)) ?? day
        }
        let terms = [
            (make(year, 3, 2), make(year, 6, 19)),
            (make(year, 9, 1), make(year, 12, 18)),
            (make(year + 1, 3, 2), make(year + 1, 6, 19)),
        ]
        return terms.first { $0.1 >= day } ?? terms[2]
    }

    /// 만들 반복 일정들 (제목이나 요일이 빈 수업, 학기 안에 한 번도 없는 수업은 뺀다)
    func events(calendar: Calendar) -> [ScheduleEvent] {
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        guard first <= last else { return [] }

        return validCourses.compactMap { course in
            // 학기 안에서 그 요일들 중 첫날
            let days = Self.days(from: first, to: last, calendar: calendar)
                .filter { course.weekdays.contains(calendar.component(.weekday, from: $0)) }
            guard let firstDay = days.first,
                  let startTime = calendar.date(bySettingHour: course.startMinute / 60, minute: course.startMinute % 60, second: 0, of: firstDay),
                  let endTime = calendar.date(bySettingHour: course.endMinute / 60, minute: course.endMinute % 60, second: 0, of: firstDay)
            else { return nil }

            let skipped = skipsHolidays ? Set(days.filter { KoreanHolidays.isHoliday($0, calendar: calendar) }) : []
            return ScheduleEvent(
                title: course.title.trimmingCharacters(in: .whitespaces),
                start: startTime,
                categoryID: categoryID,
                repeatRule: .repeating(Recurrence(frequency: .weekly, weekdays: course.weekdays, until: last)),
                skippedDays: skipped,
                endTime: endTime,
                location: course.location.trimmingCharacters(in: .whitespaces)
            )
        }
    }

    /// 미리 보기: 학기 동안 수업 횟수와 공휴일로 빠지는 횟수
    func summary(calendar: Calendar) -> (classes: Int, skipped: Int) {
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        guard first <= last else { return (0, 0) }
        let days = Self.days(from: first, to: last, calendar: calendar)
        var classes = 0
        var skipped = 0
        for course in validCourses {
            for day in days where course.weekdays.contains(calendar.component(.weekday, from: day)) {
                if skipsHolidays && KoreanHolidays.isHoliday(day, calendar: calendar) {
                    skipped += 1
                } else {
                    classes += 1
                }
            }
        }
        return (classes, skipped)
    }

    private static func days(from first: Date, to last: Date, calendar: Calendar) -> [Date] {
        var result: [Date] = []
        var day = first
        // 아무리 길어도 1년까지만
        while day <= last && result.count < 370 {
            result.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }
}

extension ScheduleStore {
    /// 학기 시간표의 수업들을 한 번에 추가한다. 추가한 일정 수를 돌려준다.
    @discardableResult
    func addSemester(_ plan: SemesterPlan) -> Int {
        let created = plan.events(calendar: calendar)
        events += created
        return created.count
    }
}
