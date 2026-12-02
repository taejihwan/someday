import Foundation
@testable import Someday

/// 테스트는 기기 시간대와 상관없이 항상 한국 시간으로 계산한다
let seoul: Calendar = {
    var calendar = Calendar.korean
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return calendar
}()

/// 2026년 12월 2일 (수) 같은 날짜를 짧게
func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    seoul.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

/// 예시 데이터 없이 빈 저장소
func emptyStore(today: Date = date(2026, 12, 2)) -> ScheduleStore {
    ScheduleStore(today: today, calendar: seoul, withSamples: false)
}

/// 2026년 12월 2일(수) 10시부터 12월 23일까지 매주 수요일 수업
func weeklyLecture() -> ScheduleEvent {
    ScheduleEvent(title: "전공 수업", start: date(2026, 12, 2, 10), categoryID: "lecture",
                  repeatRule: .weekly(until: date(2026, 12, 23)))
}
