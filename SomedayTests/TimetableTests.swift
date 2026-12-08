import Foundation
import Testing
@testable import Someday

@Suite("시간표·D-day")
struct TimetableTests {
    @Test("한 주 시간표: 종일·여러 날은 빼고, 겹치면 나란히")
    func blocks() {
        let store = emptyStore()
        var lecture = weeklyLecture()                     // 수 10:00
        lecture.endTime = date(2026, 12, 2, 11, 30)
        store.add(lecture)
        store.add(ScheduleEvent(title: "상담", start: date(2026, 12, 2, 11), categoryID: "task"))   // 11:00~12:00, 겹침
        store.add(ScheduleEvent(title: "점심", start: date(2026, 12, 2, 12), categoryID: "personal")) // 겹치지 않음
        store.add(ScheduleEvent(title: "휴가", start: date(2026, 12, 3), categoryID: "personal", isAllDay: true))
        store.add(ScheduleEvent(title: "MT", start: date(2026, 12, 4, 14), categoryID: "meeting", endDay: date(2026, 12, 5)))

        let week = store.week(containing: date(2026, 12, 2))
        #expect(week.first == date(2026, 11, 29))         // 일요일 시작
        let blocks = store.timetableBlocks(week: week)
        #expect(blocks.map(\.title) == ["전공 수업", "상담", "점심"])
        #expect(blocks.map(\.column) == [3, 3, 3])
        #expect(blocks.map(\.startMinute) == [600, 660, 720])
        #expect(blocks.map(\.endMinute) == [690, 720, 780])
        #expect(blocks.map(\.lane) == [0, 1, 0])
        #expect(blocks.map(\.laneCount) == [2, 2, 1])
        #expect(store.allDayEvents(on: date(2026, 12, 3)).map(\.title) == ["휴가"])
        #expect(store.allDayEvents(on: date(2026, 12, 5)).map(\.title) == ["MT"])
    }

    @Test("고정한 D-day: 다음 회차까지, 지난 일정은 D+, 가까운 순")
    func pinned() {
        let store = emptyStore()
        store.add(ScheduleEvent(title: "기말", start: date(2026, 12, 14, 9), categoryID: "exam", pinnedDDay: true))
        store.add(ScheduleEvent(title: "생일", start: date(2026, 3, 5), categoryID: "personal",
                                repeatRule: .repeating(Recurrence(frequency: .yearly)), isAllDay: true, pinnedDDay: true))
        store.add(ScheduleEvent(title: "시작한 날", start: date(2026, 11, 22), categoryID: "personal", pinnedDDay: true))
        store.add(ScheduleEvent(title: "고정 안 함", start: date(2026, 12, 3), categoryID: "task"))

        let entries = store.pinnedDDays(today: date(2026, 12, 2, 15))
        #expect(entries.map(\.event.title) == ["기말", "생일", "시작한 날"])
        #expect(entries.map(\.text) == ["D-12", "D-93", "D+10"])
        #expect(entries[1].date == date(2027, 3, 5))
    }
}
