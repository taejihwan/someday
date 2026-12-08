import Foundation
import Testing
@testable import Someday

@Suite("학기 시간표 등록")
struct SemesterTests {
    private func plan(skipsHolidays: Bool = true) -> SemesterPlan {
        SemesterPlan(
            start: date(2027, 3, 2), end: date(2027, 6, 19), categoryID: "lecture", skipsHolidays: skipsHolidays,
            courses: [
                .init(title: " 자료구조 ", location: "공학관 302", weekdays: [4, 5], startMinute: 600, endMinute: 675),  // 수·목 10:00~11:15
                .init(title: "", weekdays: [2]),                                     // 이름 없음 → 빠짐
                .init(title: "요일 없음", weekdays: []),                              // 요일 없음 → 빠짐
                .init(title: "시간 잘못", weekdays: [2], startMinute: 600, endMinute: 600),
            ]
        )
    }

    @Test("수업마다 매주 반복, 첫 수업 날부터 학기 끝까지, 끝 시각·장소")
    func events() {
        let events = plan().events(calendar: seoul)
        #expect(events.count == 1)
        let course = events[0]
        #expect(course.title == "자료구조")
        #expect(course.location == "공학관 302")
        #expect(course.start == date(2027, 3, 3, 10))             // 3/2(화) 다음 첫 수요일
        #expect(course.endTime == date(2027, 3, 3, 11, 15))
        #expect(course.repeatRule == .repeating(Recurrence(frequency: .weekly, weekdays: [4, 5], until: date(2027, 6, 19))))
        #expect(course.occurs(on: date(2027, 3, 4), calendar: seoul))
        #expect(course.occurs(on: date(2027, 6, 17), calendar: seoul))
        #expect(!course.occurs(on: date(2027, 6, 23), calendar: seoul))
    }

    @Test("공휴일 건너뛰기: 어린이날(수)·부처님오신날(목)은 빠짐")
    func holidays() {
        let course = plan().events(calendar: seoul)[0]
        #expect(course.skippedDays == [date(2027, 5, 5), date(2027, 5, 13)])
        #expect(!course.occurs(on: date(2027, 5, 5), calendar: seoul))
        #expect(course.occurs(on: date(2027, 5, 12), calendar: seoul))

        let summary = plan().summary(calendar: seoul)
        #expect(summary.classes == 30)
        #expect(summary.skipped == 2)

        let noSkip = plan(skipsHolidays: false)
        #expect(noSkip.events(calendar: seoul)[0].skippedDays.isEmpty)
        #expect(noSkip.summary(calendar: seoul).classes == 32)
    }

    @Test("store에 한 번에 추가")
    func addToStore() {
        let store = emptyStore()
        #expect(store.addSemester(plan()) == 1)
        #expect(store.events.map(\.title) == ["자료구조"])
        #expect(store.timetableBlocks(week: store.week(containing: date(2027, 3, 10))).map(\.column) == [3, 4])
    }

    @Test("기본 학기: 지금 학기, 끝났으면 다음 학기")
    func defaultTerm() {
        func term(_ today: Date) -> [Date] {
            let t = SemesterPlan.defaultTerm(today: today, calendar: seoul)
            return [t.start, t.end]
        }
        #expect(term(date(2026, 12, 8)) == [date(2026, 9, 1), date(2026, 12, 18)])
        #expect(term(date(2026, 12, 20)) == [date(2027, 3, 2), date(2027, 6, 19)])
        #expect(term(date(2026, 7, 10)) == [date(2026, 9, 1), date(2026, 12, 18)])
        #expect(term(date(2026, 2, 1)) == [date(2026, 3, 2), date(2026, 6, 19)])
    }
}
